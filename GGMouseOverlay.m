#import "GGMouseOverlay.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <mach/mach_time.h>

extern void IOHIDEventSystemClientScheduleWithRunLoop(void *client, CFRunLoopRef rl, CFStringRef mode);
extern void *IOHIDEventSystemClientCreate(CFAllocatorRef alloc);
typedef void *IOHIDEventRef;

extern IOHIDEventRef IOHIDEventCreateDigitizerFingerEvent(
    CFAllocatorRef alloc, uint64_t timeStamp,
    uint32_t index, uint32_t identity, uint32_t eventMask,
    double x, double y, double z,
    double tipPressure, double twist,
    bool range, bool touch, uint32_t options);

extern void IOHIDEventSetIntegerValue(IOHIDEventRef event, uint32_t field, CFIndex value);
extern void IOHIDEventSetDoubleValue(IOHIDEventRef event, uint32_t field, double value);
extern void IOHIDEventSystemClientDispatchEvent(void *client, IOHIDEventRef event);

#define kIOHIDEventFieldIsBuiltIn                     0x00001
#define kIOHIDEventFieldDigitizerX                    0x80000
#define kIOHIDEventFieldDigitizerY                    0x80001
#define kIOHIDEventFieldDigitizerIsDisplayCoordinates 0x80005
#define kIOHIDDigitizerEventRange                     0x01
#define kIOHIDDigitizerEventTouch                     0x02

static inline CGFloat clampf(CGFloat v, CGFloat lo, CGFloat hi) {
    return v < lo ? lo : (v > hi ? hi : v);
}

// ============================================================================
// Window xuyên qua: trả về view nếu điểm chạm nằm trong cursor hoặc nút ảo
// ============================================================================
@interface GGMouseWindow : UIWindow
@property (nonatomic, weak) UIView *interactiveView;
@property (nonatomic, copy) BOOL (^extraHitTest)(CGPoint point, UIWindow *win);
@end

@implementation GGMouseWindow

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (self.extraHitTest && self.extraHitTest(point, self)) {
        return [super hitTest:point withEvent:event];
    }
    if (self.interactiveView) {
        CGRect r = [self.interactiveView convertRect:self.interactiveView.bounds toView:self];
        r = CGRectInset(r, -30, -30);
        if (CGRectContainsPoint(r, point)) {
            return [super hitTest:point withEvent:event];
        }
    }
    return nil; // xuyên xuống app dưới
}

@end

// ============================================================================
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

    NSMutableArray<UIButton *> *_keyButtons;
    UIView *_keyboardPanel;
    BOOL _keyboardVisible;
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
        _keyButtons = [NSMutableArray array];
        _keyboardVisible = [d boolForKey:@"ggm_kb"];
    }
    return self;
}

- (BOOL)visible { return _window != nil && !_window.hidden; }

// ============================================================================
// Tạo window
// ============================================================================
- (GGMouseWindow *)activeWindow {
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

// ============================================================================
// Hiển thị / ẩn
// ============================================================================
- (void)show {
    if (self.visible) return;
    _window = [self activeWindow];
    if (!_window) return;

    UIView *root = _window.rootViewController.view;
    root.frame = _window.bounds;

    // Cursor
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

    // Extra hit-test: cho phép chạm vào các nút ảo và bàn phím
    __weak typeof(self) weakSelf = self;
    _window.extraHitTest = ^BOOL(CGPoint point, UIWindow *win) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return NO;
        for (UIButton *b in strongSelf->_keyButtons) {
            if (!b.hidden && CGRectContainsPoint(b.frame, point)) return YES;
        }
        if (strongSelf->_keyboardPanel && !strongSelf->_keyboardPanel.hidden) {
            if (CGRectContainsPoint(strongSelf->_keyboardPanel.frame, point)) return YES;
        }
        return NO;
    };

    // Gesture toàn màn hình cho cursor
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

    // Nút ảo + bàn phím
    [self buildKeyButtons];
    [self buildKeyboard];
    [self applyKeyboardVisibility];

    _window.hidden = NO;
}

- (void)hide {
    _window.extraHitTest = nil;
    _window.interactiveView = nil;
    [_keyButtons makeObjectsPerformSelector:@selector(removeFromSuperview)];
    [_keyButtons removeAllObjects];
    [_keyboardPanel removeFromSuperview];
    _keyboardPanel = nil;
    _window.hidden = YES;
    _window = nil;
    _cursorView = nil;
}

- (void)toggle {
    if (self.visible) [self hide]; else [self show];
}

// ============================================================================
// Cursor
// ============================================================================
- (void)updateCursorPosition {
    _cursorX = clampf(_cursorX, 0, UIScreen.mainScreen.bounds.size.width);
    _cursorY = clampf(_cursorY, 0, UIScreen.mainScreen.bounds.size.height);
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
    // Nếu tap rơi vào nút ảo / bàn phím thì bỏ qua (chúng tự xử lý)
    CGPoint p = [g locationInView:_window];
    if (_window.extraHitTest && _window.extraHitTest(p, _window)) return;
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

// ============================================================================
// Nút ảo (keymapper)
// ============================================================================
- (NSArray<NSDictionary *> *)keyDefinitions {
    return @[
        @{@"t": @"F1",    @"x": @0.90, @"y": @0.09},
        @{@"t": @"F2",    @"x": @0.82, @"y": @0.09},
        @{@"t": @"F3",    @"x": @0.74, @"y": @0.09},
        @{@"t": @"F4",    @"x": @0.66, @"y": @0.09},
        @{@"t": @"Tab",   @"x": @0.06, @"y": @0.19},
        @{@"t": @"Q",     @"x": @0.14, @"y": @0.14},
        @{@"t": @"V",     @"x": @0.54, @"y": @0.27},
        @{@"t": @"E",     @"x": @0.60, @"y": @0.19},
        @{@"t": @"G",     @"x": @0.55, @"y": @0.40},
        @{@"t": @"Z",     @"x": @0.78, @"y": @0.40},
        @{@"t": @"5",     @"x": @0.17, @"y": @0.37},
        @{@"t": @"T",     @"x": @0.34, @"y": @0.21},
        @{@"t": @"Mouse", @"x": @0.82, @"y": @0.30}
    ];
}

- (void)buildKeyButtons {
    UIView *root = _window.rootViewController.view;
    CGSize screen = UIScreen.mainScreen.bounds.size;
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];

    for (NSDictionary *def in [self keyDefinitions]) {
        NSString *title = def[@"t"];
        NSString *kx = [NSString stringWithFormat:@"ggm_btn_%@_x", title];
        NSString *ky = [NSString stringWithFormat:@"ggm_btn_%@_y", title];

        CGFloat bx = [d objectForKey:kx] ? [d floatForKey:kx] : [def[@"x"] floatValue];
        CGFloat by = [d objectForKey:ky] ? [d floatForKey:ky] : [def[@"y"] floatValue];

        UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
        b.frame = CGRectMake(bx * screen.width - 22, by * screen.height - 22, 44, 44);
        b.layer.cornerRadius = 22;
        b.layer.borderWidth = 1.5;
        b.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.85].CGColor;
        b.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.35];
        b.titleLabel.font = [UIFont boldSystemFontOfSize:11];
        b.titleLabel.adjustsFontSizeToFitWidth = YES;
        [b setTitle:title forState:UIControlStateNormal];
        [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [b addTarget:self action:@selector(keyButtonTapped:) forControlEvents:UIControlEventTouchUpInside];

        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(keyButtonPanned:)];
        [b addGestureRecognizer:pan];

        [root addSubview:b];
        [_keyButtons addObject:b];
    }
}

- (void)keyButtonTapped:(UIButton *)b {
    NSString *title = [b titleForState:UIControlStateNormal];
    if ([title isEqualToString:@"Mouse"]) {
        return;
    }
    [self injectTapAtX:b.center.x y:b.center.y duration:0.05];
}

- (void)keyButtonPanned:(UIPanGestureRecognizer *)g {
    UIView *b = g.view;
    CGPoint t = [g translationInView:_window];
    b.center = CGPointMake(b.center.x + t.x, b.center.y + t.y);
    [g setTranslation:CGPointZero inView:_window];

    if (g.state == UIGestureRecognizerStateEnded) {
        NSString *title = [(UIButton *)b titleForState:UIControlStateNormal];
        NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
        [d setFloat:b.center.x / UIScreen.mainScreen.bounds.size.width  forKey:[NSString stringWithFormat:@"ggm_btn_%@_x", title]];
        [d setFloat:b.center.y / UIScreen.mainScreen.bounds.size.height forKey:[NSString stringWithFormat:@"ggm_btn_%@_y", title]];
        [d synchronize];
    }
}

// ============================================================================
// Bàn phím ảo phía dưới
// ============================================================================
- (NSArray<NSArray<NSString *> *> *)keyboardRows {
    return @[
        @[@"ESC", @"F1", @"F2", @"F3", @"F4", @"F5"],
        @[@"1", @"2", @"3", @"4", @"5"],
        @[@"Q", @"W", @"E", @"R", @"T"],
        @[@"A", @"S", @"D", @"F", @"G"],
        @[@"Z", @"X", @"C", @"V", @"B"],
        @[@"TAB", @"SHIFT", @"SPACE", @"ENTER"]
    ];
}

- (void)buildKeyboard {
    UIView *root = _window.rootViewController.view;
    CGSize screen = UIScreen.mainScreen.bounds.size;

    CGFloat kbH = 190.0;
    CGFloat startY = screen.height - kbH - 20.0;
    _keyboardPanel = [[UIView alloc] initWithFrame:CGRectMake(10, startY, screen.width - 20, kbH)];
    _keyboardPanel.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.25];
    _keyboardPanel.layer.cornerRadius = 10;
    _keyboardPanel.layer.borderWidth = 1;
    _keyboardPanel.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.5].CGColor;

    CGFloat y = 8.0;
    for (NSArray<NSString *> *row in [self keyboardRows]) {
        CGFloat x = 8.0;
        CGFloat gap = 4.0;
        CGFloat kw = (_keyboardPanel.bounds.size.width - 16.0 - gap * (row.count - 1)) / (CGFloat)row.count;
        for (NSString *k in row) {
            UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
            b.frame = CGRectMake(x, y, kw, 26.0);
            b.layer.borderWidth = 1.0;
            b.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.75].CGColor;
            b.layer.cornerRadius = 4.0;
            b.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.35];
            b.titleLabel.font = [UIFont systemFontOfSize:9.0];
            [b setTitle:k forState:UIControlStateNormal];
            [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
            [b addTarget:self action:@selector(keyboardKeyTapped:) forControlEvents:UIControlEventTouchUpInside];
            [_keyboardPanel addSubview:b];
            x += kw + gap;
        }
        y += 30.0;
    }

    [root addSubview:_keyboardPanel];
}

- (void)keyboardKeyTapped:(UIButton *)b {
    // Không inject vào vị trí nút bàn phím; bàn phím dùng cho hiển thị / map sau này
}

- (void)applyKeyboardVisibility {
    _keyboardPanel.hidden = !_keyboardVisible;
}

// ============================================================================
// IOHID injection
// ============================================================================
- (void)injectTapAtX:(CGFloat)x y:(CGFloat)y duration:(NSTimeInterval)dur {
    CGSize sz = UIScreen.mainScreen.bounds.size;
    double nx = (double)x / sz.width;
    double ny = (double)y / sz.height;

    uint64_t now = mach_absolute_time();
    IOHIDEventRef down = IOHIDEventCreateDigitizerFingerEvent(
        kCFAllocatorDefault, now,
        1, 2,
        kIOHIDDigitizerEventRange | kIOHIDDigitizerEventTouch,
        nx, ny, 0.0,
        1.0, 0.0,
        true, true, 0);
    IOHIDEventSetIntegerValue(down, kIOHIDEventFieldIsBuiltIn, 1);
    IOHIDEventSetIntegerValue(down, kIOHIDEventFieldDigitizerIsDisplayCoordinates, 1);
    [self dispatchHID:down];

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(dur * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        uint64_t t2 = mach_absolute_time();
        IOHIDEventRef up = IOHIDEventCreateDigitizerFingerEvent(
            kCFAllocatorDefault, t2,
            1, 2,
            kIOHIDDigitizerEventRange | kIOHIDDigitizerEventTouch,
            nx, ny, 0.0,
            0.0, 0.0,
            false, false, 0);
        IOHIDEventSetIntegerValue(up, kIOHIDEventFieldIsBuiltIn, 1);
        IOHIDEventSetIntegerValue(up, kIOHIDEventFieldDigitizerIsDisplayCoordinates, 1);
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
