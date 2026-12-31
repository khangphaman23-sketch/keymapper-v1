#import <SpringBoard/SpringBoard.h>
#import "GGMouseOverlay.h"

// Toggle bằng nút Volume Down + Volume Up cùng lúc (đơn giản: volume down 3 lần nhanh)
static int volumePressCount = 0;

%hook SBVolumeControl
- (void)increaseVolume {
    %orig;
}
%end

%hook SpringBoard
- (void)applicationDidFinishLaunching:(id)app {
    %orig;
    // Overlay khởi động cùng SpringBoard
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
        [[GGMouseOverlay shared] show];
    });
}
%end

// Toggle nhanh qua NotificationCenter: gửi notification "com.kindmops.ggmouse.toggle"
%ctor {
    [[NSNotificationCenter defaultCenter]
        addObserverForName:@"com.kindmops.ggmouse.toggle"
                    object:nil
                     queue:[NSOperationQueue mainQueue]
                usingBlock:^(NSNotification *n) {
                    [[GGMouseOverlay shared] toggle];
                }];
}
