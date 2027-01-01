#import "GGMouseOverlay.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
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
    return nil;
}
@end

@interface GGMouseKeyButton : UIButton
@property (nonatomic, copy) NSString *keyName;
@property (nonatomic, copy) NSString *actionType;
@end
@implementation GGMouseKeyButton
@end

@interface GGMouseOverlay () {
    GGMouseWindow *_window;
    UIView *_cursorView;
    UIPanGestureRecognizer *_pan;
    UITapGestureRecognizer *_tap;
    UITapGestureRecognizer *_twoTap;
    UIPanGestureRecognizer *_twoPan;

    CGFloat _cursorX, _cursorY;
    CGFloat _speed, _size, _opacity;

    NSMutableArray<GGMouseKeyButton *> *_keyButtons;
    UIView *_keyboardPanel;
    BOOL _keyboardVisible;

    UIView *_toolPanel;
    UIView *_componentPanel;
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

#pragma mark - Window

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

#pragma mark - Hiện / Ẩn

- (void)show {
    if (self.visible) return;
    _window = [self activeWindow];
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

    __weak typeof(self) weakSelf = self;
    _window.extraHitTest = ^BOOL(CGPoint point, UIWindow *win) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return NO;
        for (GGMouseKeyButton *b in strongSelf->_keyButtons) {
            if (!b.hidden && CGRectContainsPoint(b.frame, point)) return YES;
        }
        if (strongSelf->_keyboardPanel && !strongSelf->_keyboardPanel.hidden &&
            CGRectContainsPoint(strongSelf->_keyboardPanel.frame, point)) return YES;
        if (strongSelf->_toolPanel && !strongSelf->_toolPanel.hidden &&
            CGRectContainsPoint(strongSelf->_toolPanel.frame, point)) return YES;
        if (strongSelf->_componentPanel && !strongSelf->_componentPanel.hidden &&
            CGRectContainsPoint(strongSelf->_componentPanel.frame, point)) return YES;
        return NO;
    };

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

    [self buildKeyButtons];
    [self buildKeyboard];
    [self buildToolPanel];
    [self applyKeyboardVisibility];

    _window.hidden = NO;
}

- (void)hide {
    _window.extraHitTest = nil;
    _window.interactiveView = nil;
    [_keyButtons makeObjectsPerformSelector:@selector(removeFromSuperview)];
    [_keyButtons removeAllObjects];
    [_keyboardPanel removeFromSuperview]; _keyboardPanel = nil;
    [_toolPanel removeFromSuperview]; _toolPanel = nil;
    [_componentPanel removeFromSuperview]; _componentPanel = nil;
    _window.hidden = YES;
    _window = nil;
    _cursorView = nil;
}

- (void)toggle {
    if (self.visible) [self hide]; else [self show];
}

#pragma mark - Cursor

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

#pragma mark - Physical keyboard / mouse

- (NSDictionary<NSNumber *, NSString *> *)hidKeyMap {
    return @{
        @0x04: @"Q",
        @0x05: @"W",
        @0x06: @"E",
        @0x07: @"R",
        @0x08: @"T",
        @0x2B: @"Tab",
        @0x2C: @"Space",
        @0x3A: @"F1",
        @0x3B: @"F2",
        @0x3C: @"F3",
        @0x3D: @"F4",
        @0x1D: @"Z",
        @0x22: @"G",
        @0x25: @"V",
        @0x35: @"5",
        @0x0E: @"Mouse"
    };
}

- (void)handlePhysicalKeyCode:(uint32_t)usage {
    NSString *name = [self hidKeyMap][@(usage)];
    if (!name) return;
    for (GGMouseKeyButton *b in _keyButtons) {
        if ([b.keyName isEqualToString:name]) {
            [self keyButtonTapped:b];
            return;
        }
    }
}

- (void)handlePhysicalMouseDeltaX:(double)dx deltaY:(double)dy {
    _cursorX += dx * 4.0;
    _cursorY += dy * 4.0;
    [self updateCursorPosition];
}

- (void)handlePhysicalMouseButton:(uint32_t)button down:(BOOL)down {
    if (!down) return;
    if (button == 0) {
        [self injectTapAtX:_cursorX y:_cursorY duration:0.05];
    } else if (button == 1) {
        [self injectTapAtX:_cursorX y:_cursorY duration:0.20];
    }
}

#pragma mark - Key definitions

- (NSArray<NSDictionary *> *)keyDefinitions {
    return @[
        @{@"t": @"F1", @"type": @"touch",    @"x": @0.94, @"y": @0.12},
        @{@"t": @"F2", @"type": @"touch",    @"x": @0.86, @"y": @0.12},
        @{@"t": @"F3", @"type": @"touch",    @"x": @0.78, @"y": @0.12},
        @{@"t": @"F4", @"type": @"touch",    @"x": @0.70, @"y": @0.12},

        @{@"t": @"Q",  @"type": @"swipe",    @"x": @0.14, @"y": @0.18},
        @{@"t": @"Tab",@"type": @"touch",    @"x": @0.08, @"y": @0.32},
        @{@"t": @"E",  @"type": @"touch",    @"x": @0.65, @"y": @0.24},
        @{@"t": @"T",  @"type": @"touch",    @"x": @0.32, @"y": @0.22},
        @{@"t": @"V",  @"type": @"touch",    @"x": @0.55, @"y": @0.33},
        @{@"t": @"B",  @"type": @"joystick", @"x": @0.49, @"y": @0.43},
        @{@"t": @"G",  @"type": @"touch",    @"x": @0.58, @"y": @0.54},
        @{@"t": @"Z",  @"type": @"touch",    @"x": @0.80, @"y": @0.58},
        @{@"t": @"R",  @"type": @"touch",    @"x": @0.91, @"y": @0.73},
        @{@"t": @"5",  @"type": @"macro",    @"x": @0.28, @"y": @0.68},

        @{@"t": @"M1", @"type": @"touch",    @"x": @0.80, @"y": @0.32},
        @{@"t": @"M2", @"type": @"touch",    @"x": @0.88, @"y": @0.38},
        @{@"t": @"M3", @"type": @"scroll",   @"x": @0.92, @"y": @0.45},

        @{@"t": @"Run",    @"type": @"joystick", @"x": @0.65, @"y": @0.45},
        @{@"t": @"Crouch", @"type": @"fps",      @"x": @0.74, @"y": @0.45},
        @{@"t": @"Side",   @"type": @"freelook", @"x": @0.86, @"y": @0.55},
        @{@"t": @"Mouse",  @"type": @"pick",     @"x": @0.88, @"y": @0.70}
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

        GGMouseKeyButton *b = [GGMouseKeyButton buttonWithType:UIButtonTypeCustom];
        b.keyName = title;
        b.actionType = def[@"type"] ?: @"touch";
        b.frame = CGRectMake(bx * screen.width - 19, by * screen.height - 19, 38, 38);
        b.layer.cornerRadius = 19;
        b.layer.borderWidth = 1.5;
        b.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.85].CGColor;
        b.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.25];
        b.titleLabel.font = [UIFont boldSystemFontOfSize:10];
        b.titleLabel.adjustsFontSizeToFitWidth = YES;
        [b setTitle:title forState:UIControlStateNormal];
        [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [b addTarget:self action:@selector(keyButtonTapped:) forControlEvents:UIControlEventTouchUpInside];

        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(keyButtonPanned:)];
        [b addGestureRecognizer:pan];

        UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(keyButtonLongPressed:)];
        lp.minimumPressDuration = 0.8;
        [b addGestureRecognizer:lp];

        [root addSubview:b];
        [_keyButtons addObject:b];
    }
}

#pragma mark - Action

- (void)keyButtonTapped:(GGMouseKeyButton *)b {
    NSString *type = b.actionType;
    CGPoint p = b.center;

    if ([type isEqualToString:@"macro"]) {
        [self runMacroAtPoint:p];
    } else if ([type isEqualToString:@"swipe"]) {
        [self injectSwipeFrom:CGPointMake(p.x - 40, p.y) to:CGPointMake(p.x + 40, p.y) duration:0.15];
    } else if ([type isEqualToString:@"scroll"]) {
        [self injectScrollAtX:p.x y:p.y dy:40];
    } else if ([type isEqualToString:@"pick"]) {
        [self injectTapAtX:_cursorX y:_cursorY duration:0.05];
    } else {
        [self injectTapAtX:p.x y:p.y duration:0.05];
    }
}

- (void)keyButtonLongPressed:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    GGMouseKeyButton *b = (GGMouseKeyButton *)g.view;
    [self showRenameDialogForButton:b];
}

- (void)showRenameDialogForButton:(GGMouseKeyButton *)b {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Đổi phím"
                                                              message:[NSString stringWithFormat:@"Hiện tại: %@ (%@)", b.keyName, b.actionType]
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *t) {
        t.text = b.keyName;
        t.placeholder = @"Tên phím (F1, A, M1...)";
    }];
    [a addAction:[UIAlertAction actionWithTitle:@"Đổi tên" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
        NSString *n = a.textFields.firstObject.text;
        if (n.length) {
            b.keyName = n;
            [b setTitle:n forState:UIControlStateNormal];
        }
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Chọn chức năng..." style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
        [self showFunctionDialogForButton:b];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
    [_window.rootViewController presentViewController:a animated:YES completion:nil];
}

- (void)showFunctionDialogForButton:(GGMouseKeyButton *)b {
    NSArray *types = @[@"touch", @"swipe", @"scroll", @"joystick", @"fps", @"freelook", @"pick", @"macro"];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Chức năng" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSString *t in types) {
        [sheet addAction:[UIAlertAction actionWithTitle:t style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
            b.actionType = t;
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = b;
    sheet.popoverPresentationController.sourceRect = b.bounds;
    [_window.rootViewController presentViewController:sheet animated:YES completion:nil];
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

#pragma mark - Macro / swipe / scroll

- (void)runMacroAtPoint:(CGPoint)p {
    for (int i = 0; i < 3; i++) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 0.12 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [self injectTapAtX:p.x y:p.y duration:0.04];
        });
    }
}

- (void)injectSwipeFrom:(CGPoint)a to:(CGPoint)b duration:(NSTimeInterval)dur {
    CGSize sz = UIScreen.mainScreen.bounds.size;
    double nx1 = a.x / sz.width, ny1 = a.y / sz.height;
    double nx2 = b.x / sz.width, ny2 = b.y / sz.height;

    IOHIDEventRef down = IOHIDEventCreateDigitizerFingerEvent(
        kCFAllocatorDefault, mach_absolute_time(), 1, 2,
        kIOHIDDigitizerEventRange | kIOHIDDigitizerEventTouch,
        nx1, ny1, 0.0, 1.0, 0.0, true, true, 0);
    IOHIDEventSetIntegerValue(down, kIOHIDEventFieldIsBuiltIn, 1);
    IOHIDEventSetIntegerValue(down, kIOHIDEventFieldDigitizerIsDisplayCoordinates, 1);
    [self dispatchHID:down];

    NSInteger steps = 8;
    for (int i = 1; i <= steps; i++) {
        double t = (double)i / steps;
        double nx = nx1 + (nx2 - nx1) * t;
        double ny = ny1 + (ny2 - ny1) * t;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(dur * t * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            IOHIDEventRef mv = IOHIDEventCreateDigitizerFingerEvent(
                kCFAllocatorDefault, mach_absolute_time(), 1, 2,
                kIOHIDDigitizerEventRange,
                nx, ny, 0.0, 1.0, 0.0, true, true, 0);
            IOHIDEventSetIntegerValue(mv, kIOHIDEventFieldIsBuiltIn, 1);
            IOHIDEventSetIntegerValue(mv, kIOHIDEventFieldDigitizerIsDisplayCoordinates, 1);
            [self dispatchHID:mv];
        });
    }

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(dur * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        IOHIDEventRef up = IOHIDEventCreateDigitizerFingerEvent(
            kCFAllocatorDefault, mach_absolute_time(), 1, 2,
            kIOHIDDigitizerEventRange | kIOHIDDigitizerEventTouch,
            nx2, ny2, 0.0, 0.0, 0.0, false, false, 0);
        IOHIDEventSetIntegerValue(up, kIOHIDEventFieldIsBuiltIn, 1);
        IOHIDEventSetIntegerValue(up, kIOHIDEventFieldDigitizerIsDisplayCoordinates, 1);
        [self dispatchHID:up];
    });
}

- (void)injectScrollAtX:(CGFloat)x y:(CGFloat)y dy:(CGFloat)dy {
    [self injectSwipeFrom:CGPointMake(x, y) to:CGPointMake(x, y + dy) duration:0.12];
}

#pragma mark - Keyboard panel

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

- (void)keyboardKeyTapped:(UIButton *)b {}

- (void)applyKeyboardVisibility {
    _keyboardPanel.hidden = !_keyboardVisible;
}

#pragma mark - Tool / component panel

- (void)buildToolPanel {
    _componentPanel = [[UIView alloc] initWithFrame:CGRectMake(60, 120, UIScreen.mainScreen.bounds.size.width - 120, 260)];
    _componentPanel.backgroundColor = [UIColor colorWithWhite:0.05 alpha:0.9];
    _componentPanel.layer.cornerRadius = 12;
    _componentPanel.layer.borderWidth = 1;
    _componentPanel.layer.borderColor = [UIColor colorWithRed:0.3 green:0.4 blue:0.9 alpha:1].CGColor;
    _componentPanel.hidden = YES;

    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(0, 10, _componentPanel.bounds.size.width, 30)];
    title.text = @"Add component";
    title.textColor = [UIColor whiteColor];
    title.textAlignment = NSTextAlignmentCenter;
    title.font = [UIFont boldSystemFontOfSize:18];
    [_componentPanel addSubview:title];

    NSArray *names = @[@"Touch", @"Swipe", @"Mouse Scroll", @"Macro",
                       @"Joystick", @"FPS View", @"Free Look", @"Mouse Pick"];
    CGFloat btnW = 70, btnH = 70, gap = 12;
    CGFloat startX = 20, startY = 50;
    for (NSUInteger i = 0; i < names.count; i++) {
        NSUInteger col = i % 4;
        NSUInteger row = i / 4;
        UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
        b.frame = CGRectMake(startX + col * (btnW + gap), startY + row * (btnH + gap + 20), btnW, btnH);
        b.layer.borderWidth = 1;
        b.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.7].CGColor;
        b.layer.cornerRadius = 8;
        b.backgroundColor = [UIColor colorWithWhite:0.15 alpha:0.8];
        [b setTitle:names[i] forState:UIControlStateNormal];
        [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont systemFontOfSize:10];
        b.tag = i;
        [b addTarget:self action:@selector(componentPicked:) forControlEvents:UIControlEventTouchUpInside];
        [_componentPanel addSubview:b];
    }

    [_window.rootViewController.view addSubview:_componentPanel];

    _toolPanel = [[UIView alloc] initWithFrame:CGRectMake(0, 100, 90, 300)];
    _toolPanel.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.7];
    _toolPanel.hidden = YES;

    NSArray *tools = @[@"Edit keymap", @"Keymap Configs", @"Keyboard Typing", @"Settings"];
    for (NSUInteger i = 0; i < tools.count; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
        b.frame = CGRectMake(8, 20 + i * 66, 74, 56);
        b.layer.cornerRadius = 10;
        b.layer.borderWidth = 1;
        b.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.7].CGColor;
        b.backgroundColor = [UIColor colorWithWhite:0.15 alpha:0.8];
        [b setTitle:tools[i] forState:UIControlStateNormal];
        [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont systemFontOfSize:9];
        [b addTarget:self action:@selector(toolTapped:) forControlEvents:UIControlEventTouchUpInside];
        [_toolPanel addSubview:b];
    }
    [_window.rootViewController.view addSubview:_toolPanel];
}

- (void)toolTapped:(UIButton *)b {
    NSString *title = [b titleForState:UIControlStateNormal];
    if ([title isEqualToString:@"Edit keymap"]) {
        _componentPanel.hidden = !_componentPanel.hidden;
    } else {
        UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:@"Chưa có tùy chọn" preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [_window.rootViewController presentViewController:a animated:YES completion:nil];
    }
}

- (void)componentPicked:(UIButton *)b {
    NSString *title = [b titleForState:UIControlStateNormal];
    _componentPanel.hidden = YES;

    NSArray *names = @[@"Touch", @"Swipe", @"Mouse Scroll", @"Macro",
                       @"Joystick", @"FPS View", @"Free Look", @"Mouse Pick"];
    NSArray *types = @[@"touch", @"swipe", @"scroll", @"macro",
                       @"joystick", @"fps", @"freelook", @"pick"];

    NSString *type = @"touch";
    NSUInteger idx = [names indexOfObject:title];
    if (idx != NSNotFound && idx < types.count) {
        type = types[idx];
    }

    GGMouseKeyButton *nb = [GGMouseKeyButton buttonWithType:UIButtonTypeCustom];
    nb.keyName = title;
    nb.actionType = type;
    nb.frame = CGRectMake(UIScreen.mainScreen.bounds.size.width/2 - 24,
                          UIScreen.mainScreen.bounds.size.height/2 - 24, 48, 48);
    nb.layer.cornerRadius = 24;
    nb.layer.borderWidth = 1.5;
    nb.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.85].CGColor;
    nb.backgroundColor = [UIColor colorWithWhite:0 alpha:0.3];
    [nb setTitle:title forState:UIControlStateNormal];
    [nb setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    nb.titleLabel.font = [UIFont systemFontOfSize:9];
    [nb addTarget:self action:@selector(keyButtonTapped:) forControlEvents:UIControlEventTouchUpInside];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(keyButtonPanned:)];
    [nb addGestureRecognizer:pan];

    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(keyButtonLongPressed:)];
    lp.minimumPressDuration = 0.8;
    [nb addGestureRecognizer:lp];

    [_window.rootViewController.view addSubview:nb];
    [_keyButtons addObject:nb];
}

#pragma mark - IOHID injection

- (void)injectTapAtX:(CGFloat)x y:(CGFloat)y duration:(NSTimeInterval)dur {
    CGSize sz = UIScreen.mainScreen.bounds.size;
    double nx = (double)x / sz.width;
    double ny = (double)y / sz.height;

    IOHIDEventRef down = IOHIDEventCreateDigitizerFingerEvent(
        kCFAllocatorDefault, mach_absolute_time(), 1, 2,
        kIOHIDDigitizerEventRange | kIOHIDDigitizerEventTouch,
        nx, ny, 0.0, 1.0, 0.0, true, true, 0);
    IOHIDEventSetIntegerValue(down, kIOHIDEventFieldIsBuiltIn, 1);
    IOHIDEventSetIntegerValue(down, kIOHIDEventFieldDigitizerIsDisplayCoordinates, 1);
    [self dispatchHID:down];

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(dur * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        IOHIDEventRef up = IOHIDEventCreateDigitizerFingerEvent(
            kCFAllocatorDefault, mach_absolute_time(), 1, 2,
            kIOHIDDigitizerEventRange | kIOHIDDigitizerEventTouch,
            nx, ny, 0.0, 0.0, 0.0, false, false, 0);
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
