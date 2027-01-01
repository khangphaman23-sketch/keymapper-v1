#import <UIKit/UIKit.h>
#import "GGMouseOverlay.h"
#import "GGMouseHID.h"

%ctor {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1.5 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
        [[GGMouseOverlay shared] show];
        [[GGMouseHID shared] startMonitoring];
    });

    [[NSNotificationCenter defaultCenter]
        addObserverForName:@"com.kindmops.ggmouse.toggle"
                    object:nil
                     queue:[NSOperationQueue mainQueue]
                usingBlock:^(NSNotification *n) {
        [[GGMouseOverlay shared] toggle];
    }];
}
