#import "LauncherViewController.h"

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
    self.games = [@[
        @{@"name": @"Free Fire", @"bundle": @"com.garena.game.kgvn"}
    ] mutableCopy];
    [self loadSavedGames];
    [self buildTopBar];
    [self buildTabBar];
    [self buildContent];
}

#pragma mark - Lưu game đã thêm

- (NSString *)gamesPath {
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    return [docs stringByAppendingPathComponent:@"games.plist"];
}

- (void)loadSavedGames {
    NSArray *saved = [NSArray arrayWithContentsOfFile:[self gamesPath]];
    if (saved.count) self.games = [saved mutableCopy];
}

- (void)saveGames {
    [self.games writeToFile:[self gamesPath] atomically:YES];
}

#pragma mark - UI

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
    add.translatesAutoresizingMaskIntoConstraints = NO;
    [add addTarget:self action:@selector(addGameTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.topBar addSubview:add];

    // Trạng thái tĩnh
    UILabel *status1 = [self statusLabel:@"Disconnected"];
    UILabel *status2 = [self statusLabel:@"Disconnected"];
    [self.topBar addSubview:status1];
    [self.topBar addSubview:status2];

    [NSLayoutConstraint activateConstraints:@[
        [self.topBar.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.topBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.topBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.topBar.heightAnchor constraintEqualToConstant:64],

        [title.leadingAnchor constraintEqualToAnchor:self.topBar.leadingAnchor constant:16],
        [title.centerYAnchor constraintEqualToAnchor:self.topBar.centerYAnchor],

        [add.leadingAnchor constraintEqualToAnchor:self.topBar.leadingAnchor constant:16],
        [add.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:8],
        [add.widthAnchor constraintEqualToConstant:110],
        [add.heightAnchor constraintEqualToConstant:30],

        [status2.trailingAnchor constraintEqualToAnchor:self.topBar.trailingAnchor constant:-12],
        [status2.centerYAnchor constraintEqualToAnchor:self.topBar.centerYAnchor],
        [status1.trailingAnchor constraintEqualToAnchor:status2.leadingAnchor constant:-8],
        [status1.centerYAnchor constraintEqualToAnchor:self.topBar.centerYAnchor]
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
        [self.tabBar.heightAnchor constraintEqualToConstant:56],

        [stack.leadingAnchor constraintEqualToAnchor:self.tabBar.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:self.tabBar.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:self.tabBar.topAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:self.tabBar.bottomAnchor]
    ]];
}

- (void)buildContent {
    self.contentView = [[UIView alloc] init];
    self.contentView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.contentView];

    [NSLayoutConstraint activateConstraints:@[
        [self.contentView.topAnchor constraintEqualToAnchor:self.topBar.bottomAnchor],
        [self.contentView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.contentView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.contentView.bottomAnchor constraintEqualToAnchor:self.tabBar.topAnchor]
    ]];

    [self reloadGames];
}

#pragma mark - Danh sách game

- (void)reloadGames {
    for (UIView *v in self.contentView.subviews) [v removeFromSuperview];

    CGFloat cardW = 150, cardH = 200, gap = 20;
    CGFloat totalW = self.games.count * cardW + (self.games.count - 1) * gap;
    CGFloat startX = (self.contentView.bounds.size.width - totalW) / 2.0;
    if (startX < 20) startX = 20;

    for (NSUInteger i = 0; i < self.games.count; i++) {
        NSDictionary *g = self.games[i];
        UIView *card = [[UIView alloc] initWithFrame:CGRectMake(startX + i * (cardW + gap), 40, cardW, cardH)];
        card.backgroundColor = [UIColor colorWithRed:0.30 green:0.33 blue:0.80 alpha:1.0];
        card.layer.cornerRadius = 6;
        card.layer.borderWidth = 1;
        card.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.6].CGColor;

        UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(8, cardH - 50, cardW - 16, 30)];
        name.text = g[@"name"];
        name.textColor = [UIColor whiteColor];
        name.textAlignment = NSTextAlignmentCenter;
        name.font = [UIFont boldSystemFontOfSize:14];
        name.backgroundColor = [UIColor colorWithWhite:0 alpha:0.25];
        [card addSubview:name];

        UIButton *start = [UIButton buttonWithType:UIButtonTypeSystem];
        start.frame = CGRectMake(startX + i * (cardW + gap) + 25, 40 + cardH + 12, 100, 32);
        [start setTitle:@"Start Game" forState:UIControlStateNormal];
        start.backgroundColor = [UIColor colorWithRed:0.28 green:0.33 blue:0.85 alpha:1.0];
        [start setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        start.layer.cornerRadius = 4;
        start.tag = i;
        [start addTarget:self action:@selector(startGame:) forControlEvents:UIControlEventTouchUpInside];

        [self.contentView addSubview:card];
        [self.contentView addSubview:start];
    }
}

#pragma mark - Hành động

- (void)addGameTapped {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Add Game"
                                                              message:nil
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *t) { t.placeholder = @"Game name"; }];
    [a addTextFieldWithConfigurationHandler:^(UITextField *t) { t.placeholder = @"Bundle ID (optional)"; }];
    [a addAction:[UIAlertAction actionWithTitle:@"Add" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
        NSString *n = a.textFields[0].text;
        NSString *b = a.textFields[1].text;
        if (n.length) {
            [self.games addObject:@{@"name": n, @"bundle": b ?: @""}];
            [self saveGames];
            [self reloadGames];
        }
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)startGame:(UIButton *)sender {
    NSDictionary *g = self.games[sender.tag];
    NSString *bundle = g[@"bundle"];
    if (!bundle.length) {
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"No bundle ID"
                                                                  message:@"Set a bundle ID in Add Game."
                                                           preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:a animated:YES completion:nil];
        return;
    }
    // Mở game qua LSApplicationWorkspace
    Class wsClass = NSClassFromString(@"LSApplicationWorkspace");
    id ws = [wsClass performSelector:@selector(defaultWorkspace)];
    [ws performSelector:@selector(openApplicationWithBundleID:) withObject:bundle];
}

- (void)tabTapped:(UIButton *)b {
    // Demo: chỉ highlight tab, chưa có màn hình con
    for (UIView *v in b.superview.subviews) {
        if ([v isKindOfClass:[UIButton class]]) {
            ((UIButton *)v).backgroundColor = [UIColor clearColor];
        }
    }
    b.backgroundColor = [UIColor colorWithRed:0.20 green:0.28 blue:0.78 alpha:1.0];
    if (b.tag == 3) {
        // Settings: mở tạm alert
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Settings"
                                                                  message:@"Chưa có tùy chọn"
                                                           preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:a animated:YES completion:nil];
    }
}

@end
