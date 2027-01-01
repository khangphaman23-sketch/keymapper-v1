#import <SpringBoard/SpringBoard.h>
#import "GGMouseOverlay.h"

static NSString *const kGGActiveBundleKey = @"ggm_active_bundle";

%hook SpringBoard
- (void)applicationDidFinishLaunching:(id)app {
    %orig;
    // Không tự bật overlay khi khởi động
}
%end

%ctor {
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserverForName:@"com.kindmops.ggmouse.toggle"
                    object:nil queue:[NSOperationQueue mainQueue]
                usingBlock:^(NSNotification *n) {
        [[GGMouseOverlay shared] toggle];
    }];

    // Bật overlay khi app game vào foreground
    [nc addObserverForName:UIApplicationDidBecomeActiveNotification
                    object:nil queue:[NSOperationQueue mainQueue]
                usingBlock:^(NSNotification *n) {
        NSString *active = [[NSUserDefaults standardUserDefaults] stringForKey:kGGActiveBundleKey];
        NSString *front  = NSBundle.mainBundle.bundleIdentifier;
        if (active.length && [front isEqualToString:active]) {
            [[GGMouseOverlay shared] show];
        } else {
            [[GGMouseOverlay shared] hide];
        }
    }];
}
