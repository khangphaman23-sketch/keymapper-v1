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

    CGFloat cardW = 150, cardH = 230, gap = 20;
    CGFloat margin = 20;
    NSInteger cols = MAX(1, (NSInteger)((W - margin * 2 + gap) / (cardW + gap)));
    CGFloat startY = 20;

    for (NSUInteger i = 0; i < self.games.count; i++) {
        NSDictionary *g = self.games[i];
        NSInteger col = i % cols;
        NSInteger row = i / cols;

        CGFloat x = margin + col * (cardW + gap);
        CGFloat y = startY + row * (cardH + gap);

        UIView *card = [[UIView alloc] initWithFrame:CGRectMake(x, y, cardW, cardH)];
        card.backgroundColor = [UIColor colorWithRed:0.30 green:0.33 blue:0.80 alpha:1.0];
        card.layer.cornerRadius = 6;
        card.layer.borderWidth = 1;
        card.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.6].CGColor;

        UIImage *icon = [self iconForBundle:g[@"bundle"]];
        UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake((cardW - 96) / 2, 18, 96, 96)];
        iv.layer.cornerRadius = 18;
        iv.clipsToBounds = YES;
        iv.contentMode = UIViewContentModeScaleAspectFit;
        iv.image = icon;
        if (!icon) iv.backgroundColor = [UIColor colorWithWhite:1 alpha:0.15];
        [card addSubview:iv];

        UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(8, 124, cardW - 16, 26)];
        name.text = g[@"name"];
        name.textColor = [UIColor whiteColor];
        name.textAlignment = NSTextAlignmentCenter;
        name.font = [UIFont boldSystemFontOfSize:13];
        name.backgroundColor = [UIColor colorWithWhite:0 alpha:0.25];
        name.layer.cornerRadius = 4;
        name.clipsToBounds = YES;
        [card addSubview:name];

        UIButton *start = [UIButton buttonWithType:UIButtonTypeSystem];
        start.frame = CGRectMake((cardW - 110) / 2, 162, 110, 32);
        [start setTitle:@"Start Game" forState:UIControlStateNormal];
        start.backgroundColor = [UIColor colorWithRed:0.20 green:0.25 blue:0.65 alpha:1.0];
        [start setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        start.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
        start.layer.cornerRadius = 4;
        start.tag = i;
        [start addTarget:self action:@selector(startGame:) forControlEvents:UIControlEventTouchUpInside];
        [card addSubview:start];

        UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(cardLongPressed:)];
        lp.minimumPressDuration = 0.8;
        [card addGestureRecognizer:lp];
        card.tag = 1000 + i;

        [self.contentView addSubview:card];
    }
}
