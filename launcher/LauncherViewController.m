#import "LauncherViewController.h"
#import <objc/runtime.h>

@interface LauncherViewController ()
@property (nonatomic, strong) NSMutableArray<NSDictionary *> *games;
@property (nonatomic, strong) UIView *topBar;
@property (nonatomic, strong) UIView *contentView;
@property (nonatomic, strong) UIView *tabBar;
@end

@implementation LauncherViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.80 green:0.82 blue:0.92 alpha:1.0];
    self.games = [NSMutableArray array];
    [self loadSavedGames];
    [self buildTopBar];
    [self buildTabBar];
    [self buildContent];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self reloadGames];
}

#pragma mark - Lưu game

- (NSString *)gamesPath {
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    return [docs stringByAppendingPathComponent:@"games.plist"];
}

- (void)loadSavedGames {
    NSArray *saved = [NSArray arrayWithContentsOfFile:[self gamesPath]];
    if (saved.count) {
        self.games = [saved mutableCopy];
    }
}

- (void)saveGames {
    [self.games writeToFile:[self gamesPath] atomically:YES];
}

#pragma mark - UI TopBar

- (void)buildTopBar {
    self.topBar = [[UIView alloc] init];
    self.topBar.translatesAutoresizingMaskIntoConstraints = NO;
    self.topBar.backgroundColor = [UIColor colorWithRed:0.75 green:0.78 blue:0.90 alpha:1.0];
    [self.view addSubview:self.topBar];

    UILabel *title = [[UILabel alloc] init];
    title.text = @"Games";
    title.font = [UIFont boldSystemFontOfSize:22];
    title.textColor = [UIColor blackColor];
    title.translatesAutoresizingMaskIntoConstraints = NO;
    [self.topBar addSubview:title];

    UIButton *add = [UIButton buttonWithType:UIButtonTypeSystem];
    [add setTitle:@"+ Add Game" forState:UIControlStateNormal];
    add.backgroundColor = [UIColor colorWithRed:0.30 green:0.35 blue:0.85 alpha:1.0];
    [add setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    add.layer.cornerRadius = 4;
    add.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    add.translatesAutoresizingMaskIntoConstraints = NO;
    [add addTarget:self action:@selector(addGameTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.topBar addSubview:add];

    UILabel *status1 = [self statusLabel:@"Disconnected"];
    UILabel *status2 = [self statusLabel:@"Disconnected"];
    [self.topBar addSubview:status1];
    [self.topBar addSubview:status2];

    [NSLayoutConstraint activateConstraints:@[
        [self.topBar.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.topBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.topBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.topBar.heightAnchor constraintEqualToConstant:96],

        [title.leadingAnchor constraintEqualToAnchor:self.topBar.leadingAnchor constant:16],
        [title.topAnchor constraintEqualToAnchor:self.topBar.topAnchor constant:10],

        [add.leadingAnchor constraintEqualToAnchor:self.topBar.leadingAnchor constant:16],
        [add.bottomAnchor constraintEqualToAnchor:self.topBar.bottomAnchor constant:-10],
        [add.widthAnchor constraintEqualToConstant:110],
        [add.heightAnchor constraintEqualToConstant:30],

        [status2.trailingAnchor constraintEqualToAnchor:self.topBar.trailingAnchor constant:-12],
        [status2.bottomAnchor constraintEqualToAnchor:self.topBar.bottomAnchor constant:-12],
        [status1.trailingAnchor constraintEqualToAnchor:status2.leadingAnchor constant:-8],
        [status1.centerYAnchor constraintEqualToAnchor:status2.centerYAnchor]
    ]];
}

- (UILabel *)statusLabel:(NSString *)text {
    UILabel *l = [[UILabel alloc] init];
    l.text = text;
    l.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
    l.textColor = [UIColor whiteColor];
    l.backgroundColor = [UIColor colorWithRed:0.25 green:0.30 blue:0.75 alpha:1.0];
    l.layer.cornerRadius = 4;
    l.clipsToBounds = YES;
    l.textAlignment = NSTextAlignmentCenter;
    l.translatesAutoresizingMaskIntoConstraints = NO;
    [l.widthAnchor constraintEqualToConstant:100].active = YES;
    [l.heightAnchor constraintEqualToConstant:24].active = YES;
    return l;
}

#pragma mark - UI TabBar

- (void)buildTabBar {
    self.tabBar = [[UIView alloc] init];
    self.tabBar.translatesAutoresizingMaskIntoConstraints = NO;
    self.tabBar.backgroundColor = [UIColor colorWithRed:0.28 green:0.32 blue:0.72 alpha:1.0];
    [self.view addSubview:self.tabBar];

    NSArray *tabs = @[@"Start Game", @"Account", @"Lottery", @"Settings"];
    UIStackView *stack = [[UIStackView alloc] init];
    stack.axis = UILayoutConstraintAxisHorizontal;
    stack.distribution = UIStackViewDistributionFillEqually;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.tabBar addSubview:stack];

    for (int i = 0; i < tabs.count; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        [b setTitle:tabs[i] forState:UIControlStateNormal];
        [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
        if (i == 0) b.backgroundColor = [UIColor colorWithRed:0.20 green:0.28 blue:0.78 alpha:1.0];
        b.tag = i;
        [b addTarget:self action:@selector(tabTapped:) forControlEvents:UIControlEventTouchUpInside];
        [stack addArrangedSubview:b];
    }

    [NSLayoutConstraint activateConstraints:@[
        [self.tabBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tabBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tabBar.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.tabBar.heightAnchor constraintEqualToConstant:76],

        [stack.leadingAnchor constraintEqualToAnchor:self.tabBar.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:self.tabBar.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:self.tabBar.topAnchor constant:6],
        [stack.bottomAnchor constraintEqualToAnchor:self.tabBar.bottomAnchor constant:-20]
    ]];
}

#pragma mark - Content

- (void)buildContent {
    self.contentView = [[UIView alloc] init];
    self.contentView.translatesAutoresizingMaskIntoConstraints = NO;
    self.contentView.backgroundColor = [UIColor clearColor];
    [self.view addSubview:self.contentView];

    [NSLayoutConstraint activateConstraints:@[
        [self.contentView.topAnchor constraintEqualToAnchor:self.topBar.bottomAnchor],
        [self.contentView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.contentView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.contentView.bottomAnchor constraintEqualToAnchor:self.tabBar.topAnchor]
    ]];
}

- (void)reloadGames {
    for (UIView *v in self.contentView.subviews) [v removeFromSuperview];

    CGFloat W = self.contentView.bounds.size.width;
    CGFloat H = self.contentView.bounds.size.height;
    if (W <= 0 || H <= 0) return;

    if (self.games.count == 0) {
        UILabel *empty = [[UILabel alloc] initWithFrame:CGRectMake(20, H / 2 - 20, W - 40, 40)];
        empty.text = @"Chưa có game. Nhấn + Add Game để chọn.";
        empty.textAlignment = NSTextAlignmentCenter;
        empty.textColor = [UIColor darkGrayColor];
        empty.font = [UIFont systemFontOfSize:14];
        [self.contentView addSubview:empty];
        return;
    }

    CGFloat cardW = 150, cardH = 210, gap = 20;
    CGFloat margin = 20;
    NSInteger cols = MAX(1, (NSInteger)((W - margin * 2 + gap) / (cardW + gap)));
    CGFloat startY = 20;

    for (NSUInteger i = 0; i < self.games.count; i++) {
        NSDictionary *g = self.games[i];
        NSInteger col = i % cols;
        NSInteger row = i / cols;

        CGFloat x = margin + col * (cardW + gap);
        CGFloat y = startY + row * (cardH + gap + 44);

        UIView *card = [[UIView alloc] initWithFrame:CGRectMake(x, y, cardW, cardH)];
        card.backgroundColor = [UIColor colorWithRed:0.30 green:0.33 blue:0.80 alpha:1.0];
        card.layer.cornerRadius = 6;
        card.layer.borderWidth = 1;
        card.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.6].CGColor;

        // Icon app nếu có
        UIImage *icon = [self iconForBundle:g[@"bundle"]];
        UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake((cardW - 96) / 2, 20, 96, 96)];
        iv.layer.cornerRadius = 18;
        iv.clipsToBounds = YES;
        iv.contentMode = UIViewContentModeScaleAspectFit;
        iv.image = icon;
        if (!icon) {
            iv.backgroundColor = [UIColor colorWithWhite:1 alpha:0.15];
        }
        [card addSubview:iv];

        // Tên game
        UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(8, cardH - 50, cardW - 16, 30)];
        name.text = g[@"name"];
        name.textColor = [UIColor whiteColor];
        name.textAlignment = NSTextAlignmentCenter;
        name.font = [UIFont boldSystemFontOfSize:14];
        name.backgroundColor = [UIColor colorWithWhite:0 alpha:0.25];
        name.layer.cornerRadius = 4;
        name.clipsToBounds = YES;
        [card addSubview:name];

        // Giữ lâu để xoá game
        UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(cardLongPressed:)];
        lp.minimumPressDuration = 0.8;
        [card addGestureRecognizer:lp];
        card.tag = 1000 + i;

        // Nút Start
        UIButton *start = [UIButton buttonWithType:UIButtonTypeSystem];
        start.frame = CGRectMake(x + (cardW - 110) / 2, y + cardH + 10, 110, 32);
        [start setTitle:@"Start Game" forState:UIControlStateNormal];
        start.backgroundColor = [UIColor colorWithRed:0.28 green:0.33 blue:0.85 alpha:1.0];
        [start setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        start.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
        start.layer.cornerRadius = 4;
        start.tag = i;
        [start addTarget:self action:@selector(startGame:) forControlEvents:UIControlEventTouchUpInside];

        [self.contentView addSubview:card];
        [self.contentView addSubview:start];
    }
}

- (UIImage *)iconForBundle:(NSString *)bundle {
    if (!bundle.length) return nil;
    Class wsClass = NSClassFromString(@"LSApplicationWorkspace");
    id ws = [wsClass performSelector:@selector(defaultWorkspace)];
    SEL sel = NSSelectorFromString(@"applicationForBundleIdentifier:");
    if (![ws respondsToSelector:sel]) return nil;
    id app = ((id (*)(id, SEL, NSString *))objc_msgSend)(ws, sel, bundle);
    if (!app) return nil;
    SEL iconSel = NSSelectorFromString(@"iconForVariant:");
    SEL iconSel2 = NSSelectorFromString(@"iconForVariant:checkMask:");
    SEL iconSel3 = NSSelectorFromString(@"iconDataForVariant:");
    if ([app respondsToSelector:iconSel]) {
        return ((UIImage *(*)(id, SEL, int))objc_msgSend)(app, iconSel, 0);
    }
    if ([app respondsToSelector:iconSel2]) {
        return ((UIImage *(*)(id, SEL, int, unsigned int))objc_msgSend)(app, iconSel2, 0, 0);
    }
    if ([app respondsToSelector:iconSel3]) {
        NSData *data = ((NSData *(*)(id, SEL, int))objc_msgSend)(app, iconSel3, 0);
        if (data) return [UIImage imageWithData:data];
    }
    return nil;
}

#pragma mark - Chọn game từ app đã cài

- (NSArray<NSDictionary *> *)installedApps {
    NSMutableArray *result = [NSMutableArray array];
    Class wsClass = NSClassFromString(@"LSApplicationWorkspace");
    if (!wsClass) return result;
    id ws = [wsClass performSelector:@selector(defaultWorkspace)];
    SEL sel = NSSelectorFromString(@"allInstalledApplications");
    if (![ws respondsToSelector:sel]) return result;

    NSArray *apps = ((NSArray *(*)(id, SEL))objc_msgSend)(ws, sel);
    for (id app in apps) {
        NSString *bundle = nil;
        NSString *name = nil;
        if ([app respondsToSelector:@selector(bundleIdentifier)]) {
            bundle = [app performSelector:@selector(bundleIdentifier)];
        }
        if ([app respondsToSelector:@selector(localizedName)]) {
            name = [app performSelector:@selector(localizedName)];
        }
        if (!name.length) {
            if ([app respondsToSelector:@selector(itemName)]) {
                name = [app performSelector:@selector(itemName)];
            }
        }
        if (!bundle.length || !name.length) continue;
        // Bỏ qua một số app nội bộ của hệ thống
        if ([bundle hasPrefix:@"com.apple."]) continue;
        if ([bundle isEqualToString:[[NSBundle mainBundle] bundleIdentifier]]) continue;

        [result addObject:@{@"name": name, @"bundle": bundle}];
    }

    return [result sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [a[@"name"] localizedCaseInsensitiveCompare:b[@"name"]];
    }];
}

- (void)addGameTapped {
    NSArray *apps = [self installedApps];
    if (apps.count == 0) {
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Không tìm thấy app"
                                                                  message:@"Không lấy được danh sách app cài sẵn (cần chạy trên máy jailbreak)."
                                                           preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:a animated:YES completion:nil];
        return;
    }

    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Chọn game"
                                                                   message:nil
                                                            preferredStyle:UIAlertControllerStyleActionSheet];

    for (NSDictionary *g in apps) {
        [sheet addAction:[UIAlertAction actionWithTitle:g[@"name"]
                                                  style:UIAlertActionStyleDefault
                                                handler:^(UIAlertAction *a) {
            for (NSDictionary *existing in self.games) {
                if ([existing[@"bundle"] isEqualToString:g[@"bundle"]]) {
                    // Đã có rồi thì bỏ qua
                    return;
                }
            }
            [self.games addObject:g];
            [self saveGames];
            [self reloadGames];
        }]];
    }

    [sheet addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];

    // Hỗ trợ iPad
    sheet.popoverPresentationController.sourceView = self.topBar;
    sheet.popoverPresentationController.sourceRect = self.topBar.bounds;

    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)cardLongPressed:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    NSInteger index = g.view.tag - 1000;
    if (index < 0 || index >= (NSInteger)self.games.count) return;
    NSDictionary *game = self.games[index];

    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Xoá game"
                                                              message:[NSString stringWithFormat:@"Xoá %@ khỏi danh sách?", game[@"name"]]
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Xoá" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) {
        [self.games removeObjectAtIndex:index];
        [self saveGames];
        [self reloadGames];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

#pragma mark - Start game

- (void)startGame:(UIButton *)sender {
    NSInteger idx = sender.tag;
    if (idx < 0 || idx >= (NSInteger)self.games.count) return;
    NSDictionary *g = self.games[idx];
    NSString *bundle = g[@"bundle"];

    if (!bundle.length) {
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Thiếu Bundle ID"
                                                                  message:@"Game này không có bundle id."
                                                           preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:a animated:YES completion:nil];
        return;
    }

    // Ghi lại bundle game đang chạy để tweak biết lúc nào bật overlay
    [[NSUserDefaults standardUserDefaults] setObject:bundle forKey:@"ggm_active_bundle"];
    [[NSUserDefaults standardUserDefaults] synchronize];

    // Mở game qua LSApplicationWorkspace
    Class wsClass = NSClassFromString(@"LSApplicationWorkspace");
    if (wsClass) {
        id ws = [wsClass performSelector:@selector(defaultWorkspace)];
        SEL openSel = NSSelectorFromString(@"openApplicationWithBundleID:");
        if ([ws respondsToSelector:openSel]) {
            [ws performSelector:openSel withObject:bundle];
            return;
        }
    }

    // Fallback: nếu game có URL scheme
    NSURL *url = [NSURL URLWithString:[NSString stringWithFormat:@"%@://", bundle]];
    if ([[UIApplication sharedApplication] canOpenURL:url]) {
        [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
    } else {
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Không mở được game"
                                                                  message:@"LSApplicationWorkspace không khả dụng."
                                                           preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:a animated:YES completion:nil];
    }
}

#pragma mark - Tab bar

- (void)tabTapped:(UIButton *)b {
    for (UIView *v in b.superview.subviews) {
        if ([v isKindOfClass:[UIButton class]]) {
            ((UIButton *)v).backgroundColor = [UIColor clearColor];
        }
    }
    b.backgroundColor = [UIColor colorWithRed:0.20 green:0.28 blue:0.78 alpha:1.0];

    if (b.tag == 3) {
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Settings"
                                                                  message:@"Chưa có tùy chọn"
                                                           preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:a animated:YES completion:nil];
    }
}

@end
