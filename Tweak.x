#import <UIKit/UIKit.h>

@interface OverlayWindow : UIWindow
@end

@implementation OverlayWindow
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hitView = [super hitTest:point withEvent:event];
    return (hitView == self) ? nil : hitView;
}
@end

static OverlayWindow *overlayWin = nil;

%hook SpringBoard

- (void)applicationDidFinishLaunching:(id)application {
    %orig;

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        CGRect bounds = [UIScreen mainScreen].bounds;
        overlayWin = [[OverlayWindow alloc] initWithFrame:bounds];
        overlayWin.windowLevel = UIWindowLevelAlert + 100;
        overlayWin.backgroundColor = [UIColor clearColor];
        overlayWin.hidden = NO;

        UIButton *configBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        configBtn.frame = CGRectMake(20, 100, 44, 44);
        configBtn.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.7];
        [configBtn setTitle:@"KM" forState:UIControlStateNormal];
        [configBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        configBtn.layer.cornerRadius = 22;
        [overlayWin addSubview:configBtn];
    });
}

%end
