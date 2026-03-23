#import <ApplicationServices/ApplicationServices.h>
#import <AppKit/AppKit.h>
#import <Carbon/Carbon.h>

// ─── Logging ───
void logMsg(const char *fmt, ...) {
    FILE *f = fopen("/tmp/arcsplitview.log", "a");
    if (f) {
        va_list args;
        va_start(args, fmt);
        vfprintf(f, fmt, args);
        va_end(args);
        fprintf(f, "\n");
        fclose(f);
    }
}

// ─── Input helpers ───
void sendKeystroke(CGKeyCode keyCode, CGEventFlags flags) {
    CGEventRef down = CGEventCreateKeyboardEvent(NULL, keyCode, true);
    CGEventRef up = CGEventCreateKeyboardEvent(NULL, keyCode, false);
    if (flags) { CGEventSetFlags(down, flags); CGEventSetFlags(up, flags); }
    CGEventPost(kCGHIDEventTap, down);
    usleep(50000);
    CGEventPost(kCGHIDEventTap, up);
    CFRelease(down);
    CFRelease(up);
}

void pasteText(const char *text) {
    NSPasteboard *pb = [NSPasteboard generalPasteboard];
    [pb clearContents];
    [pb setString:[NSString stringWithUTF8String:text] forType:NSPasteboardTypeString];
    usleep(100000);
    sendKeystroke(kVK_ANSI_V, kCGEventFlagMaskCommand);
}

// ─── Resize via mouse drag ───
// First moves cursor to exact position, waits, then drags.
// Uses kCGEventMouseMoved to position cursor before clicking.
void resizeDrag(CGFloat fromX, CGFloat fromY, CGFloat toX, CGFloat toY) {
    CGPoint from = CGPointMake(fromX, fromY);
    CGPoint to = CGPointMake(toX, toY);

    // Step 1: Move cursor to divider position (no click)
    CGEventRef move = CGEventCreateMouseEvent(NULL, kCGEventMouseMoved, from, kCGMouseButtonLeft);
    CGEventPost(kCGHIDEventTap, move);
    CFRelease(move);
    usleep(200000); // Wait for cursor to settle over divider

    // Step 2: Mouse down on divider
    CGEventRef mouseDown = CGEventCreateMouseEvent(NULL, kCGEventLeftMouseDown, from, kCGMouseButtonLeft);
    CGEventSetIntegerValueField(mouseDown, kCGMouseEventClickState, 1);
    CGEventPost(kCGHIDEventTap, mouseDown);
    CFRelease(mouseDown);
    usleep(200000); // Hold — let Arc register the grab

    // Step 3: Drag in small increments
    int steps = 30;
    for (int i = 1; i <= steps; i++) {
        CGFloat x = fromX + (toX - fromX) * i / steps;
        CGFloat y = fromY + (toY - fromY) * i / steps;
        CGEventRef drag = CGEventCreateMouseEvent(NULL, kCGEventLeftMouseDragged, CGPointMake(x, y), kCGMouseButtonLeft);
        CGEventSetIntegerValueField(drag, kCGMouseEventClickState, 1);
        CGEventPost(kCGHIDEventTap, drag);
        CFRelease(drag);
        usleep(20000);
    }

    // Step 4: Release
    usleep(50000);
    CGEventRef mouseUp = CGEventCreateMouseEvent(NULL, kCGEventLeftMouseUp, to, kCGMouseButtonLeft);
    CGEventPost(kCGHIDEventTap, mouseUp);
    CFRelease(mouseUp);
}

// ─── Find and resize split panels to 70/30 ───
void resizeSplitView(pid_t arcPid) {
    AXUIElementRef appRef = AXUIElementCreateApplication(arcPid);
    CFArrayRef windows = NULL;
    AXUIElementCopyAttributeValue(appRef, kAXWindowsAttribute, (CFTypeRef *)&windows);

    if (!windows || CFArrayGetCount(windows) == 0) {
        if (windows) CFRelease(windows);
        CFRelease(appRef);
        return;
    }

    AXUIElementRef windowRef = (AXUIElementRef)CFArrayGetValueAtIndex(windows, 0);
    CFArrayRef children = NULL;
    AXUIElementCopyAttributeValue(windowRef, kAXChildrenAttribute, (CFTypeRef *)&children);
    if (!children) { CFRelease(windows); CFRelease(appRef); return; }

    // Find two AXSplitGroup panels
    CGPoint pos[2]; CGSize size[2]; int n = 0;
    for (CFIndex i = 0; i < CFArrayGetCount(children) && n < 2; i++) {
        AXUIElementRef child = (AXUIElementRef)CFArrayGetValueAtIndex(children, i);
        CFStringRef role = NULL;
        AXUIElementCopyAttributeValue(child, kAXRoleAttribute, (CFTypeRef *)&role);
        if (role && CFStringCompare(role, CFSTR("AXSplitGroup"), 0) == 0) {
            AXValueRef pv = NULL, sv = NULL;
            AXUIElementCopyAttributeValue(child, kAXPositionAttribute, (CFTypeRef *)&pv);
            AXUIElementCopyAttributeValue(child, kAXSizeAttribute, (CFTypeRef *)&sv);
            if (pv && sv) {
                AXValueGetValue(pv, kAXValueCGPointType, &pos[n]);
                AXValueGetValue(sv, kAXValueCGSizeType, &size[n]);
                n++;
            }
            if (pv) CFRelease(pv);
            if (sv) CFRelease(sv);
        }
        if (role) CFRelease(role);
    }

    CFRelease(children);
    CFRelease(windows);
    CFRelease(appRef);

    if (n != 2) { logMsg("Resize: found %d panels (need 2)", n); return; }

    // Determine left/right
    int L = 0, R = 1;
    if (pos[1].x < pos[0].x) { L = 1; R = 0; }

    CGFloat gap = pos[R].x - (pos[L].x + size[L].width);
    CGFloat totalW = size[L].width + gap + size[R].width;
    CGFloat divX = pos[L].x + size[L].width + gap / 2.0;
    CGFloat divY = pos[L].y + size[L].height / 2.0;
    CGFloat targetX = pos[L].x + totalW * 0.7 + gap / 2.0;

    logMsg("Resize: divider=(%.0f,%.0f) target=%.0f total=%.0f", divX, divY, targetX, totalW);
    resizeDrag(divX, divY, targetX, divY);
    logMsg("Resize done");
}

// ─── Main ───
int main(int argc, char *argv[]) {
    @autoreleasepool {
        logMsg("=== ArcSplitView ===");

        // Save clipboard
        NSPasteboard *pb = [NSPasteboard generalPasteboard];
        NSString *saved = [pb stringForType:NSPasteboardTypeString];

        // Find Arc
        NSArray *apps = [NSRunningApplication runningApplicationsWithBundleIdentifier:@"company.thebrowser.Browser"];
        if (apps.count == 0) { logMsg("Arc not running"); return 1; }

        pid_t arcPid = [apps[0] processIdentifier];
        [apps[0] activateWithOptions:0];
        usleep(150000);

        // Open Command Bar → "Add Right Split" → Enter
        sendKeystroke(kVK_ANSI_T, kCGEventFlagMaskCommand);
        usleep(250000);
        pasteText("Add Right Split");
        usleep(250000);
        sendKeystroke(kVK_Return, 0);
        usleep(400000);

        // Navigate to Sider in the new split tab
        pasteText("chrome-extension://difoiogjjojoaoomphldepapgpbgkhkb/sidepanel.html");
        usleep(400000);
        system("/usr/bin/osascript -e 'tell application \"System Events\" to keystroke return'");

        // Wait for load, then resize to 70/30
        usleep(1200000);
        resizeSplitView(arcPid);

        // Restore clipboard
        usleep(200000);
        [pb clearContents];
        if (saved) [pb setString:saved forType:NSPasteboardTypeString];
        logMsg("Done");
    }
    return 0;
}
