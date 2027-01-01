- (GGMouseWindow *)activeWindow {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        UIWindowScene *ws = (UIWindowScene *)scene;
        if (ws.activationState == UISceneActivationStateBackground) continue;

        GGMouseWindow *w = [[GGMouseWindow alloc] initWithWindowScene:ws];
        w.windowLevel = UIWindowLevelAlert + 1000.0;
        w.backgroundColor = [UIColor clearColor];
        w.userInteractionEnabled = YES;
        w.rootViewController = [UIViewController new];
        w.rootViewController.view.backgroundColor = [UIColor clearColor];
        w.rootViewController.view.userInteractionEnabled = YES;
        return w;
    }
    return nil;
}
