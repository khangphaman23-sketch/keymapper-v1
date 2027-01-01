#import <UIKit/UIKit.h>
#import "GGMouseOverlay.h"
#import "GGMouseHID.h"

static void gg_try_show(int tries) {
    if (tries > 15) return; // 15 lần * 1s = 15s
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1.0 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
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
