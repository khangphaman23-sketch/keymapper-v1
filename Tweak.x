#import <UIKit/UIKit.h>
#import "GGMouseOverlay.h"
#import "GGMouseHID.h"

static void gg_try_show(int tries) {
    if (tries > 20) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1.0 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
        // Chỉ bật overlay nếu đang ở app không phải SpringBoard/Launcher
        NSString *bid = [[NSBundle mainBundle] bundleIdentifier];
        if ([bid hasPrefix:@"com.apple.springboard"] ||
            [bid isEqualToString:@"com.kindmops.ggmouse.launcher"]) {
            return;
        }
        [[GGMouseOverlay shared] show];
        if (![[GGMouseOverlay shared] visible]) {
            gg_try_show(tries + 1);
        } else {
            [[GGMouseHID shared] startMonitoring];
        }
    });
}

%ctor {
    gg_try_show(0);

    [[NSNotificationCenter defaultCenter]
        addObserverForName:@"com.kindmops.ggmouse.toggle"
                    object:nil
                     queue:[NSOperationQueue mainQueue]
                usingBlock:^(NSNotification *n) {
        [[GGMouseOverlay shared] toggle];
    }];
}
