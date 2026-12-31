#import "GGMouseOverlay.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <mach/mach_time.h>

extern void IOHIDEventSystemClientScheduleWithRunLoop(void *client, CFRunLoopRef rl, CFStringRef mode);
extern void *IOHIDEventSystemClientCreate(CFAllocatorRef alloc);
typedef void *IOHIDEventRef;
extern IOHIDEventRef IOHIDEventCreateDigitizerEvent(CFAllocatorRef alloc, uint64_t time, uint32_t type, uint32_t idx, uint32_t identity, uint32_t eventMask, uint32_t buttonMask, double x, double y, double z, double tipPressure, double barrelPressure, bool range, bool touch, uint32_t options);
extern void IOHIDEventSetIntegerValue(IOHIDEventRef event, uint32_t field, CFIndex value);
extern void IOHIDEventSetDoubleValue(IOHIDEventRef event, uint32_t field, double value);
extern void IOHIDEventSystemClientDispatchEvent(void *client, IOHIDEventRef event);

#define kIOHIDEventFieldDigitizerEventMask 0x80002
#define kIOHIDEventFieldDigitizerX         0x80000
#define kIOHIDEventFieldDigitizerY         0x80001
#define kIOHIDDigitizerEventMask_Finger    0x01

static inline CGFloat clamp(CGFloat v, CGFloat lo, CGFloat hi) {
    return v < lo ? lo : (v > hi ? hi : v);
}

// Cửa sổ xuyên qua: chỉ nhận touch trong vùng cursor, ngoài vùng trả nil cho app dưới
@interface GGMouseWindow : UIWindow
@property (nonatomic, weak) UIView *interactiveView;
@end

@implementation GGMouseWindow
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (self.interactiveView) {
        CGRect r = [self.interactiveView convertRect:self.interactiveView.bounds toView:self];
        // Mở rộng vùng chạm quanh cursor để dễ kéo
        r = CGRectInset(r, -40, -40);
        if (CGRectContainsPoint(r, point)) {
            return [super hitTest:point withEvent:event];
        }
    }
    return nil; // xuyên qua xuống app dưới
}
@end

@interface GGMouseOverlay () {
    GGMouseWindow *_window;
    UIView *_cursorView;
    UIPanGestureRecognizer *_pan;
    UITapGestureRecognizer *_tap;
    UITapGestureRecognizer *_twoTap;
    UIPanGestureRecognizer *_twoPan;
    CGFloat _cursorX, _cursorY;
    CGFloat _speed;
    CGFloat _size;
    CGFloat _opacity;
}
@end

@implementation GGMouseOverlay

+ (instancetype)shared {
    static GGMouseOverlay *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [GGMouseOverlay new]; });
    return s;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
        _speed   = [d objectForKey:@"ggm_speed"]   ? [d floatForKey:@"ggm_speed"]   : 1.0;
        _size    = [d objectForKey:@"ggm_size"]    ? [d floatForKey:@"ggm_size"]    : 28.0;
        _opacity = [d objectForKey:@"ggm_opacity"] ? [d floatForKey:@"ggm_opacity"] : 0.85;
        _cursorX = UIScreen.mainScreen.bounds.size.width  / 2;
        _cursorY = UIScreen.mainScreen.bounds.size.height / 2;
    }
    return self;
}

- (BOOL)visible { return _window != nil && !_window.hidden; }

- (UIWindow *)activeWindow {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        UIWindowScene *ws = (UIWindowScene *)scene;
        if (ws.activationState != UISceneActivationStateForegroundActive) continue;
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

- (void)show {
    if (self.visible) return;
    _window = (GGMouseWindow *)[self activeWindow];
    if (!_window) return;

    UIView *root = _window.rootViewController.view;
    root.frame = _window.bounds;

    _cursorView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, _size, _size)];
    _cursorView.backgroundColor = [UIColor clearColor];
    _cursorView.layer.cornerRadius = _size / 2.0;
    _cursorView.layer.masksToBounds = YES;
    _cursorView.layer.borderWidth = 2.0;
    _cursorView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:_opacity].CGColor;
    _cursorView.layer.backgroundColor = [UIColor colorWithWhite:0.0 alpha:_opacity * 0.4].CGColor;
    _cursorView.userInteractionEnabled = NO;
    [root addSubview:_cursorView];
    _window.interactiveView = _cursorView;
    [self updateCursorPosition];

    // Đăng ký gesture trên chính window để bắt cử chỉ toàn màn hình
    _pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
    [_window addGestureRecognizer:_pan];

    _tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)];
    [_window addGestureRecognizer:_tap];

    _twoTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTwoTap:)];
    _twoTap.numberOfTouchesRequired = 2;
    [_window addGestureRecognizer:_twoTap];

    _twoPan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleTwoPan:)];
    _twoPan.minimumNumberOfTouches = 2;
    _twoPan.maximumNumberOfTouches = 2;
    [_window addGestureRecognizer:_twoPan];

    _window.hidden = NO;
}

- (void)hide {
    _window.interactiveView = nil;
    _window.hidden = YES;
    _window = nil;
    _cursorView = nil;
}

- (void)toggle {
    if (self.visible) [self hide]; else [self show];
}

- (void)updateCursorPosition {
    _cursorX = clamp(_cursorX, 0, UIScreen.mainScreen.bounds.size.width);
    _cursorY = clamp(_cursorY, 0, UIScreen.mainScreen.bounds.size.height);
    _cursorView.center = CGPointMake(_cursorX, _cursorY);
}

- (void)handlePan:(UIPanGestureRecognizer *)g {
    CGPoint t = [g translationInView:_window];
    _cursorX += t.x * _speed;
    _cursorY += t.y * _speed;
    [g setTranslation:CGPointZero inView:_window];
    [self updateCursorPosition];
}

- (void)handleTap:(UITapGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateEnded) return;
    [self injectTapAtX:_cursorX y:_cursorY duration:0.05];
}

- (void)handleTwoTap:(UITapGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateEnded) return;
    [self injectTapAtX:_cursorX y:_cursorY duration:0.20];
}

- (void)handleTwoPan:(UIPanGestureRecognizer *)g {
    CGPoint t = [g translationInView:_window];
    _cursorY -= t.y * _speed;
    [g setTranslation:CGPointZero inView:_window];
    [self updateCursorPosition];
}

- (void)injectTapAtX:(CGFloat)x y:(CGFloat)y duration:(NSTimeInterval)dur {
    CGSize sz = UIScreen.mainScreen.bounds.size;
    double nx = (double)x / sz.width;
    double ny = (double)y / sz.height;

    uint64_t now = mach_absolute_time();
    IOHIDEventRef down = IOHIDEventCreateDigitizerEvent(
        kCFAllocatorDefault, now,
        kIOHIDDigitizerEventMask_Finger, 0, 0, 0, kIOHIDDigitizerEventMask_Finger,
        nx, ny, 0, 1.0, 0, false, true, 0);
    IOHIDEventSetIntegerValue(down, kIOHIDEventFieldDigitizerEventMask, kIOHIDDigitizerEventMask_Finger);
    IOHIDEventSetDoubleValue(down, kIOHIDEventFieldDigitizerX, nx);
    IOHIDEventSetDoubleValue(down, kIOHIDEventFieldDigitizerY, ny);
    [self dispatchHID:down];

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(dur * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        uint64_t t2 = mach_absolute_time();
        IOHIDEventRef up = IOHIDEventCreateDigitizerEvent(
            kCFAllocatorDefault, t2,
            kIOHIDDigitizerEventMask_Finger, 0, 0, 0, kIOHIDDigitizerEventMask_Finger,
            nx, ny, 0, 0.0, 0, false, false, 0);
        IOHIDEventSetIntegerValue(up, kIOHIDEventFieldDigitizerEventMask, kIOHIDDigitizerEventMask_Finger);
        IOHIDEventSetDoubleValue(up, kIOHIDEventFieldDigitizerX, nx);
        IOHIDEventSetDoubleValue(up, kIOHIDEventFieldDigitizerY, ny);
        [self dispatchHID:up];
    });
}

- (void)dispatchHID:(IOHIDEventRef)ev {
    static void *client = NULL;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        client = IOHIDEventSystemClientCreate(kCFAllocatorDefault);
        if (client) {
            IOHIDEventSystemClientScheduleWithRunLoop(client, CFRunLoopGetMain(), kCFRunLoopDefaultMode);
        }
    });
    if (client && ev) {
        IOHIDEventSystemClientDispatchEvent(client, ev);
    }
}

@end