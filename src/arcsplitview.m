#import <ApplicationServices/ApplicationServices.h>
#import <AppKit/AppKit.h>
#import <Carbon/Carbon.h>

void dragMouse(CGFloat fromX, CGFloat fromY, CGFloat toX, CGFloat toY) {
    CGPoint from = CGPointMake(fromX, fromY);
    CGPoint to = CGPointMake(toX, toY);

    CGEventRef mouseDown = CGEventCreateMouseEvent(NULL, kCGEventLeftMouseDown, from, kCGMouseButtonLeft);
    CGEventPost(kCGHIDEventTap, mouseDown);
    CFRelease(mouseDown);
    usleep(100000);

    int steps = 20;
    for (int i = 1; i <= steps; i++) {
        CGFloat x = fromX + (toX - fromX) * i / steps;
        CGFloat y = fromY + (toY - fromY) * i / steps;
        CGEventRef drag = CGEventCreateMouseEvent(NULL, kCGEventLeftMouseDragged, CGPointMake(x, y), kCGMouseButtonLeft);
        CGEventPost(kCGHIDEventTap, drag);
        CFRelease(drag);
        usleep(15000);
    }

    CGEventRef mouseUp = CGEventCreateMouseEvent(NULL, kCGEventLeftMouseUp, to, kCGMouseButtonLeft);
    CGEventPost(kCGHIDEventTap, mouseUp);
    CFRelease(mouseUp);
}

void sendKeystroke(CGKeyCode keyCode, CGEventFlags flags) {
    CGEventRef keyDown = CGEventCreateKeyboardEvent(NULL, keyCode, true);
    CGEventRef keyUp = CGEventCreateKeyboardEvent(NULL, keyCode, false);
    if (flags) {
        CGEventSetFlags(keyDown, flags);
        CGEventSetFlags(keyUp, flags);
    }
    CGEventPost(kCGHIDEventTap, keyDown);
    usleep(80000);
    CGEventPost(kCGHIDEventTap, keyUp);
    CFRelease(keyDown);
    CFRelease(keyUp);
}

void pasteText(const char *text) {
    NSPasteboard *pb = [NSPasteboard generalPasteboard];
    [pb clearContents];
    [pb setString:[NSString stringWithUTF8String:text] forType:NSPasteboardTypeString];
    usleep(200000);
    sendKeystroke(kVK_ANSI_V, kCGEventFlagMaskCommand);
}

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

void resizeSplitView(pid_t arcPid) {
    AXUIElementRef appRef = AXUIElementCreateApplication(arcPid);
    CFArrayRef windows = NULL;

    AXUIElementCopyAttributeValue(appRef, kAXWindowsAttribute, (CFTypeRef *)&windows);
    if (windows && CFArrayGetCount(windows) > 0) {
        AXUIElementRef windowRef = (AXUIElementRef)CFArrayGetValueAtIndex(windows, 0);

        CFArrayRef children = NULL;
        AXUIElementCopyAttributeValue(windowRef, kAXChildrenAttribute, (CFTypeRef *)&children);

        if (children) {
            // Find ALL AXSplitGroup elements - in Split View there are TWO
            CGPoint leftPos = {0,0}, rightPos = {0,0};
            CGSize leftSize = {0,0}, rightSize = {0,0};
            int splitGroupCount = 0;

            for (CFIndex i = 0; i < CFArrayGetCount(children); i++) {
                AXUIElementRef child = (AXUIElementRef)CFArrayGetValueAtIndex(children, i);
                CFStringRef role = NULL;
                AXUIElementCopyAttributeValue(child, kAXRoleAttribute, (CFTypeRef *)&role);

                if (role && CFStringCompare(role, CFSTR("AXSplitGroup"), 0) == 0) {
                    AXValueRef posValue = NULL, sizeValue = NULL;
                    CGPoint pos; CGSize size;
                    AXUIElementCopyAttributeValue(child, kAXPositionAttribute, (CFTypeRef *)&posValue);
                    AXUIElementCopyAttributeValue(child, kAXSizeAttribute, (CFTypeRef *)&sizeValue);
                    if (posValue && sizeValue) {
                        AXValueGetValue(posValue, kAXValueCGPointType, &pos);
                        AXValueGetValue(sizeValue, kAXValueCGSizeType, &size);
                        logMsg("SplitGroup[%d] pos=(%.0f,%.0f) size=(%.0fx%.0f)", splitGroupCount, pos.x, pos.y, size.width, size.height);

                        if (splitGroupCount == 0) {
                            // First one found — could be left or right
                            leftPos = pos; leftSize = size;
                        } else {
                            // Second one — determine which is left/right
                            if (pos.x < leftPos.x) {
                                rightPos = leftPos; rightSize = leftSize;
                                leftPos = pos; leftSize = size;
                            } else {
                                rightPos = pos; rightSize = size;
                            }
                        }
                        splitGroupCount++;
                    }
                    if (posValue) CFRelease(posValue);
                    if (sizeValue) CFRelease(sizeValue);
                }
                if (role) CFRelease(role);
            }

            if (splitGroupCount == 2) {
                // Divider is between left panel right edge and right panel left edge
                CGFloat leftEdge = leftPos.x;
                CGFloat dividerX = leftPos.x + leftSize.width + (rightPos.x - (leftPos.x + leftSize.width)) / 2.0;
                CGFloat totalWidth = (rightPos.x + rightSize.width) - leftPos.x;
                CGFloat targetX = leftEdge + totalWidth * 0.7;
                CGFloat dividerY = leftPos.y + leftSize.height * 0.5;

                logMsg("Left panel: x=%.0f w=%.0f, Right panel: x=%.0f w=%.0f", leftPos.x, leftSize.width, rightPos.x, rightSize.width);
                logMsg("Total content width=%.0f, dividerX=%.0f, targetX=%.0f", totalWidth, dividerX, targetX);
                logMsg("Dragging from (%.0f,%.0f) to (%.0f,%.0f)", dividerX, dividerY, targetX, dividerY);

                dragMouse(dividerX, dividerY, targetX, dividerY);
                logMsg("Drag done");
            } else if (splitGroupCount == 1) {
                logMsg("Only 1 SplitGroup found — Split View may not be active yet");
            } else {
                logMsg("No SplitGroup found");
            }

            CFRelease(children);
        }
    }
    if (windows) CFRelease(windows);
    CFRelease(appRef);
}

int main(int argc, char *argv[]) {
    @autoreleasepool {
        // Activate Arc
        NSArray *apps = [NSRunningApplication runningApplicationsWithBundleIdentifier:@"company.thebrowser.Browser"];
        if (apps.count == 0) return 1;

        pid_t arcPid = [apps[0] processIdentifier];
        [apps[0] activateWithOptions:0];
        usleep(200000);

        // Cmd+T → Command Bar
        sendKeystroke(kVK_ANSI_T, kCGEventFlagMaskCommand);
        usleep(400000);

        // Paste "Add Right Split"
        pasteText("Add Right Split");
        usleep(500000);

        // Enter → Split View
        sendKeystroke(kVK_Return, 0);
        usleep(700000);

        // Paste Sider URL
        pasteText("chrome-extension://difoiogjjojoaoomphldepapgpbgkhkb/sidepanel.html");
        usleep(1000000);

        // Enter via osascript
        system("/usr/bin/osascript -e 'tell application \"System Events\" to keystroke return'");

        // Wait for page to load, then resize to 70/30
        usleep(1500000);
        resizeSplitView(arcPid);
    }
    return 0;
}
