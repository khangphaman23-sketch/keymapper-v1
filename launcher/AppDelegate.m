#import "AppDelegate.h"
#import "LauncherViewController.h"

@implementation AppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [LauncherViewController new];
    [self.window makeKeyAndVisible];
    return YES;
}

@end
