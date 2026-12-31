#import <SpringBoard/SpringBoard.h>
#import "GGMouseOverlay.h"

%hook SBVolumeControl
- (void)increaseVolume {
    %orig;
}
%end

%hook SpringBoard
- (void)applicationDidFinishLaunching:(id)app {
    %orig;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
        [[GGMouseOverlay shared] show];
    });
}
%end

%ctor {
    [[NSNotificationCenter defaultCenter]
        addObserverForName:@"com.kindmops.ggmouse.toggle"
                    object:nil
                     queue:[NSOperationQueue mainQueue]
                usingBlock:^(NSNotification *n) {
                    [[GGMouseOverlay shared] toggle];
                }];
}
