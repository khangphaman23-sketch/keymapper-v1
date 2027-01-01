#import <SpringBoard/SpringBoard.h>
#import "GGMouseOverlay.h"

static BOOL gOverlayEnabled = YES;

%hook SBApplicationController
- (void)applicationDidBecomeActive:(id)app {
    %orig;
    if (!gOverlayEnabled) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 0.3 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
        [[GGMouseOverlay shared] show];
    });
}
%end

%hook SpringBoard
- (void)applicationDidFinishLaunching:(id)app {
    %orig;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2.0 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
        if (gOverlayEnabled) [[GGMouseOverlay shared] show];
    });
}
%end

%ctor {
    [[NSNotificationCenter defaultCenter]
        addObserverForName:@"com.kindmops.ggmouse.toggle"
                    object:nil
                     queue:[NSOperationQueue mainQueue]
                usingBlock:^(NSNotification *n) {
        gOverlayEnabled = !gOverlayEnabled;
        if (gOverlayEnabled) [[GGMouseOverlay shared] show];
        else [[GGMouseOverlay shared] hide];
    }];
}
