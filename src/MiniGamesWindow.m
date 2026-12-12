#import "MiniGamesWindow.h"
#import "WinterAudioEngine.h"
#import <stdlib.h>

@interface MiniGamesWindowController () <NSWindowDelegate>
@end

@implementation MiniGamesWindowController {
    NSPanel *_panel;
    NSSegmentedControl *_gameSwitch;
    NSView *_tttContainer;
    NSView *_memContainer;

    // Tic-Tac-Toe state
    NSSegmentedControl *_tttModeControl; // 0 = Easy Cat, 1 = Smart Cat, 2 = 2 Players
    NSTextField *_tttStatusLabel;
    NSTextField *_tttScoreLabel;
    NSMutableArray<NSButton *> *_tttButtons;
    int _board[9]; // 0 = empty, 1 = Player (❄️), 2 = Cat / P2 (🐾)
    BOOL _tttTurnP1;
    BOOL _tttGameOver;
    BOOL _tttAIThinking;
    NSInteger _tttSessionWins;
    NSInteger _tttSessionDraws;
    NSInteger _tttSessionLosses;

    // Winter Memory state (4x3 = 12 cards, 6 pairs)
    NSTextField *_memStatusLabel;
    NSMutableArray<NSButton *> *_memButtons;
    NSArray<NSString *> *_memSymbols;
    int _memDeck[12];
    BOOL _memMatched[12];
    BOOL _memRevealed[12];
    NSInteger _memFirstIdx;
    NSInteger _memMoves;
    NSInteger _memPairsFound;
    BOOL _memLocked;
}

+ (instancetype)shared {
    static MiniGamesWindowController *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[MiniGamesWindowController alloc] init];
    });
    return inst;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _memSymbols = @[ @"❄️", @"🎄", @"⛄️", @"🐱", @"🐟", @"💡" ];
        _memFirstIdx = -1;
    }
    return self;
}

- (void)ensurePanel {
    if (_panel) return;

    NSRect frame = NSMakeRect(0, 0, 292, 366);
    _panel = [[NSPanel alloc] initWithContentRect:frame
                                        styleMask:(NSWindowStyleMaskTitled |
                                                   NSWindowStyleMaskClosable |
                                                   NSWindowStyleMaskFullSizeContentView |
                                                   NSWindowStyleMaskNonactivatingPanel)
                                          backing:NSBackingStoreBuffered
                                            defer:NO];
    _panel.title = @"Solstice Games";
    _panel.titlebarAppearsTransparent = YES;
    _panel.titleVisibility = NSWindowTitleHidden;
    _panel.movableByWindowBackground = YES;
    _panel.floatingPanel = YES;
    _panel.level = NSFloatingWindowLevel;
    _panel.hidesOnDeactivate = NO;
    _panel.releasedWhenClosed = NO;
    _panel.backgroundColor = [NSColor clearColor];
    _panel.opaque = NO;
    _panel.collectionBehavior = (NSWindowCollectionBehaviorCanJoinAllSpaces |
                                 NSWindowCollectionBehaviorFullScreenAuxiliary);
    _panel.delegate = self;

    // Frosted winter glass background
    NSVisualEffectView *bg = [[NSVisualEffectView alloc] initWithFrame:frame];
    bg.material = NSVisualEffectMaterialHUDWindow;
    bg.blendingMode = NSVisualEffectBlendingModeBehindWindow;
    bg.state = NSVisualEffectStateActive;
    bg.wantsLayer = YES;
    bg.layer.cornerRadius = 14.0;
    bg.layer.masksToBounds = YES;
    _panel.contentView = bg;

    // Header title
    NSTextField *title = [NSTextField labelWithString:@"🎮 Winter Mini-Games"];
    title.font = [NSFont boldSystemFontOfSize:13];
    title.textColor = [NSColor whiteColor];
    title.alignment = NSTextAlignmentCenter;
    title.frame = NSMakeRect(40, 336, 212, 20);
    [bg addSubview:title];

    // Switch between Tic-Tac-Toe and Memory
    _gameSwitch = [NSSegmentedControl segmentedControlWithLabels:@[@"❄️ Tic-Tac-Toe", @"🃏 Winter Memory"]
                                                    trackingMode:NSSegmentSwitchTrackingSelectOne
                                                          target:self
                                                          action:@selector(gameSwitchChanged:)];
    _gameSwitch.controlSize = NSControlSizeSmall;
    _gameSwitch.segmentDistribution = NSSegmentDistributionFillEqually;
    _gameSwitch.selectedSegment = 0;
    _gameSwitch.frame = NSMakeRect(16, 304, 260, 22);
    [bg addSubview:_gameSwitch];

    [self buildTicTacToeViewInParent:bg];
    [self buildMemoryViewInParent:bg];

    // Position comfortably near top-right of primary screen
    NSScreen *scr = [NSScreen mainScreen] ?: [NSScreen screens].firstObject;
    if (scr) {
        NSRect vf = scr.visibleFrame;
        CGFloat x = NSMaxX(vf) - frame.size.width - 28.0;
        CGFloat y = NSMaxY(vf) - frame.size.height - 44.0;
        [_panel setFrameOrigin:NSMakePoint(x, y)];
    }

    [self resetTicTacToe];
    [self resetMemory];
}

- (void)showGame:(MiniGameKind)kind {
    [self ensurePanel];
    _gameSwitch.selectedSegment = (NSInteger)kind;
    [self applySelectedGameTab];
    [_panel makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
}

- (void)closePanel {
    if (_panel && _panel.isVisible) {
        [_panel orderOut:nil];
    }
}

- (void)gameSwitchChanged:(id)sender {
    [self applySelectedGameTab];
}

- (void)applySelectedGameTab {
    BOOL isTTT = (_gameSwitch.selectedSegment == 0);
    _tttContainer.hidden = !isTTT;
    _memContainer.hidden = isTTT;
}

#pragma mark - Tic-Tac-Toe (❄️ vs 🐾)

- (void)buildTicTacToeViewInParent:(NSView *)parent {
    _tttContainer = [[NSView alloc] initWithFrame:NSMakeRect(16, 12, 260, 286)];
    [parent addSubview:_tttContainer];

    _tttModeControl = [NSSegmentedControl segmentedControlWithLabels:@[@"Easy Cat", @"Smart Cat", @"2 Players"]
                                                        trackingMode:NSSegmentSwitchTrackingSelectOne
                                                              target:self
                                                              action:@selector(tttModeChanged:)];
    _tttModeControl.controlSize = NSControlSizeSmall;
    _tttModeControl.segmentDistribution = NSSegmentDistributionFillEqually;
    _tttModeControl.selectedSegment = 1; // Smart Cat default
    _tttModeControl.frame = NSMakeRect(0, 260, 260, 22);
    [_tttContainer addSubview:_tttModeControl];

    _tttStatusLabel = [NSTextField labelWithString:@"Your turn (❄️)"];
    _tttStatusLabel.font = [NSFont systemFontOfSize:12 weight:NSFontWeightSemibold];
    _tttStatusLabel.textColor = [NSColor colorWithCalibratedRed:0.84 green:0.94 blue:1.0 alpha:1.0];
    _tttStatusLabel.alignment = NSTextAlignmentCenter;
    _tttStatusLabel.frame = NSMakeRect(0, 236, 260, 18);
    [_tttContainer addSubview:_tttStatusLabel];

    // 3x3 Frosted Grid
    _tttButtons = [NSMutableArray arrayWithCapacity:9];
    CGFloat cell = 60.0;
    CGFloat gap = 8.0;
    CGFloat gridW = cell * 3.0 + gap * 2.0;
    CGFloat startX = (260.0 - gridW) * 0.5;
    CGFloat topY = 228.0 - cell;

    for (int idx = 0; idx < 9; idx++) {
        int r = idx / 3;
        int c = idx % 3;
        CGFloat x = startX + c * (cell + gap);
        CGFloat y = topY - r * (cell + gap);
        NSButton *btn = [[NSButton alloc] initWithFrame:NSMakeRect(x, y, cell, cell)];
        btn.title = @"";
        btn.tag = idx;
        btn.bordered = NO;
        btn.wantsLayer = YES;
        btn.layer.cornerRadius = 11.0;
        btn.layer.backgroundColor = [NSColor colorWithCalibratedWhite:1.0 alpha:0.12].CGColor;
        btn.layer.borderColor = [NSColor colorWithCalibratedRed:0.70 green:0.86 blue:1.0 alpha:0.28].CGColor;
        btn.layer.borderWidth = 1.0;
        btn.font = [NSFont systemFontOfSize:28];
        btn.target = self;
        btn.action = @selector(tttCellClicked:);
        [_tttContainer addSubview:btn];
        [_tttButtons addObject:btn];
    }

    _tttScoreLabel = [NSTextField labelWithString:@"❄️ 0  •  Draw 0  •  🐾 0"];
    _tttScoreLabel.font = [NSFont monospacedDigitSystemFontOfSize:11 weight:NSFontWeightMedium];
    _tttScoreLabel.textColor = [NSColor secondaryLabelColor];
    _tttScoreLabel.alignment = NSTextAlignmentCenter;
    _tttScoreLabel.frame = NSMakeRect(0, 32, 260, 16);
    [_tttContainer addSubview:_tttScoreLabel];

    NSButton *newBtn = [NSButton buttonWithTitle:@"↻ New Round" target:self action:@selector(resetTicTacToe)];
    newBtn.bezelStyle = NSBezelStyleRounded;
    newBtn.frame = NSMakeRect(66, 2, 128, 26);
    [_tttContainer addSubview:newBtn];
}

- (void)tttModeChanged:(id)sender {
    [self resetTicTacToe];
}

- (void)resetTicTacToe {
    for (int i = 0; i < 9; i++) {
        _board[i] = 0;
        NSButton *b = _tttButtons[(NSUInteger)i];
        b.title = @"";
        b.layer.backgroundColor = [NSColor colorWithCalibratedWhite:1.0 alpha:0.12].CGColor;
        b.layer.borderColor = [NSColor colorWithCalibratedRed:0.70 green:0.86 blue:1.0 alpha:0.28].CGColor;
    }
    _tttTurnP1 = YES;
    _tttGameOver = NO;
    _tttAIThinking = NO;
    BOOL twoP = (_tttModeControl.selectedSegment == 2);
    _tttStatusLabel.stringValue = twoP ? @"Player 1's turn (❄️)" : @"Your turn (❄️)";
    [self updateTTTScoreLabel];
}

- (void)updateTTTScoreLabel {
    NSInteger totalWins = [[NSUserDefaults standardUserDefaults] integerForKey:@"solstice_ttt_wins"];
    _tttScoreLabel.stringValue = [NSString stringWithFormat:@"❄️ %ld  •  Draw %ld  •  🐾 %ld   (Total W: %ld)",
                                  (long)_tttSessionWins, (long)_tttSessionDraws, (long)_tttSessionLosses, (long)totalWins];
}

static const int kWinLines[8][3] = {
    {0,1,2}, {3,4,5}, {6,7,8},
    {0,3,6}, {1,4,7}, {2,5,8},
    {0,4,8}, {2,4,6}
};

- (int)checkWinnerOnBoard:(const int *)b winLineOut:(int *)lineOut {
    for (int i = 0; i < 8; i++) {
        int a = kWinLines[i][0], c = kWinLines[i][1], d = kWinLines[i][2];
        if (b[a] != 0 && b[a] == b[c] && b[c] == b[d]) {
            if (lineOut) *lineOut = i;
            return b[a];
        }
    }
    return 0;
}

- (BOOL)isBoardFull:(const int *)b {
    for (int i = 0; i < 9; i++) {
        if (b[i] == 0) return NO;
    }
    return YES;
}

- (int)minimaxBoard:(int *)b isMax:(BOOL)isMax depth:(int)depth {
    int w = [self checkWinnerOnBoard:b winLineOut:NULL];
    if (w == 2) return 10 - depth;
    if (w == 1) return depth - 10;
    if ([self isBoardFull:b]) return 0;

    int best = isMax ? -100 : 100;
    for (int i = 0; i < 9; i++) {
        if (b[i] == 0) {
            b[i] = isMax ? 2 : 1;
            int score = [self minimaxBoard:b isMax:!isMax depth:depth + 1];
            b[i] = 0;
            if (isMax) { if (score > best) best = score; }
            else       { if (score < best) best = score; }
        }
    }
    return best;
}

- (int)chooseAIMoveSmart:(BOOL)smart {
    int empty[9], n = 0;
    for (int i = 0; i < 9; i++) {
        if (_board[i] == 0) empty[n++] = i;
    }
    if (n == 0) return -1;
    if (!smart && (arc4random_uniform(100) < 55)) {
        return empty[arc4random_uniform((uint32_t)n)];
    }
    // Slight randomness among equally optimal moves so games feel varied!
    int bestScore = -1000;
    int bestMoves[9], bestCount = 0;
    for (int k = 0; k < n; k++) {
        int idx = empty[k];
        _board[idx] = 2;
        int sc = [self minimaxBoard:_board isMax:NO depth:0];
        _board[idx] = 0;
        if (sc > bestScore) {
            bestScore = sc;
            bestMoves[0] = idx;
            bestCount = 1;
        } else if (sc == bestScore) {
            bestMoves[bestCount++] = idx;
        }
    }
    return bestMoves[arc4random_uniform((uint32_t)bestCount)];
}

- (void)tttCellClicked:(NSButton *)sender {
    if (_tttGameOver || _tttAIThinking) return;
    int idx = (int)sender.tag;
    if (idx < 0 || idx >= 9 || _board[idx] != 0) return;

    int player = _tttTurnP1 ? 1 : 2;
    [self placeTTTMark:player atIndex:idx];
    if ([self evaluateTTTEnd]) return;

    BOOL twoP = (_tttModeControl.selectedSegment == 2);
    if (twoP) {
        _tttTurnP1 = !_tttTurnP1;
        _tttStatusLabel.stringValue = _tttTurnP1 ? @"Player 1's turn (❄️)" : @"Player 2's turn (🐾)";
    } else {
        _tttTurnP1 = NO;
        _tttAIThinking = YES;
        _tttStatusLabel.stringValue = @"Bengal Cat is thinking… 🐾";
        BOOL smart = (_tttModeControl.selectedSegment == 1);
        __weak typeof(self) weakSelf = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.38 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            MiniGamesWindowController *s = weakSelf;
            if (!s || s->_tttGameOver) return;
            int aiMove = [s chooseAIMoveSmart:smart];
            s->_tttAIThinking = NO;
            if (aiMove >= 0) {
                [s placeTTTMark:2 atIndex:aiMove];
                if (![s evaluateTTTEnd]) {
                    s->_tttTurnP1 = YES;
                    s->_tttStatusLabel.stringValue = @"Your turn (❄️)";
                }
            }
        });
    }
}

- (void)placeTTTMark:(int)player atIndex:(int)idx {
    _board[idx] = player;
    NSButton *b = _tttButtons[(NSUInteger)idx];
    b.title = (player == 1) ? @"❄️" : @"🐾";
    b.layer.backgroundColor = (player == 1)
        ? [NSColor colorWithCalibratedRed:0.30 green:0.68 blue:1.0 alpha:0.22].CGColor
        : [NSColor colorWithCalibratedRed:1.0 green:0.68 blue:0.32 alpha:0.22].CGColor;
}

- (BOOL)evaluateTTTEnd {
    int winLine = -1;
    int winner = [self checkWinnerOnBoard:_board winLineOut:&winLine];
    BOOL twoP = (_tttModeControl.selectedSegment == 2);
    if (winner != 0) {
        _tttGameOver = YES;
        if (winLine >= 0) {
            for (int k = 0; k < 3; k++) {
                NSButton *b = _tttButtons[(NSUInteger)kWinLines[winLine][k]];
                b.layer.backgroundColor = [NSColor colorWithCalibratedRed:0.25 green:0.86 blue:0.52 alpha:0.42].CGColor;
                b.layer.borderColor = [NSColor colorWithCalibratedRed:0.45 green:1.0 blue:0.68 alpha:0.90].CGColor;
            }
        }
        if (winner == 1) {
            _tttSessionWins++;
            if (!twoP) {
                NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
                [d setInteger:([d integerForKey:@"solstice_ttt_wins"] + 1) forKey:@"solstice_ttt_wins"];
                if (self.onScoresUpdated) self.onScoresUpdated();
                if (self.onCatReaction) self.onCatReaction(@"Nice move! ❄️", YES);
            }
            _tttStatusLabel.stringValue = twoP ? @"🎉 Player 1 (❄️) Wins!" : @"🎉 You Win! (❄️)";
        } else {
            _tttSessionLosses++;
            if (!twoP) {
                [[WinterAudioEngine shared] playCatPurr];
                if (self.onCatReaction) self.onCatReaction(@"Purr~ I win! 🐾", YES);
            }
            _tttStatusLabel.stringValue = twoP ? @"🎉 Player 2 (🐾) Wins!" : @"🐾 Bengal Cat Wins!";
        }
        [self updateTTTScoreLabel];
        return YES;
    }
    if ([self isBoardFull:_board]) {
        _tttGameOver = YES;
        _tttSessionDraws++;
        _tttStatusLabel.stringValue = @"❄️ It's a Draw!";
        if (!twoP && self.onCatReaction) self.onCatReaction(@"Good game! 🐾", NO);
        [self updateTTTScoreLabel];
        return YES;
    }
    return NO;
}

#pragma mark - Winter Memory (4x3 = 6 Winter Pairs)

- (void)buildMemoryViewInParent:(NSView *)parent {
    _memContainer = [[NSView alloc] initWithFrame:NSMakeRect(16, 12, 260, 286)];
    _memContainer.hidden = YES;
    [parent addSubview:_memContainer];

    _memStatusLabel = [NSTextField labelWithString:@"Moves: 0  •  Pairs: 0/6"];
    _memStatusLabel.font = [NSFont monospacedDigitSystemFontOfSize:12 weight:NSFontWeightSemibold];
    _memStatusLabel.textColor = [NSColor colorWithCalibratedRed:0.84 green:0.94 blue:1.0 alpha:1.0];
    _memStatusLabel.alignment = NSTextAlignmentCenter;
    _memStatusLabel.frame = NSMakeRect(0, 260, 260, 20);
    [_memContainer addSubview:_memStatusLabel];

    _memButtons = [NSMutableArray arrayWithCapacity:12];
    CGFloat cw = 56.0, ch = 62.0, gap = 8.0;
    CGFloat gridW = cw * 4.0 + gap * 3.0;
    CGFloat startX = (260.0 - gridW) * 0.5;
    CGFloat topY = 248.0 - ch;

    for (int idx = 0; idx < 12; idx++) {
        int r = idx / 4;
        int c = idx % 4;
        CGFloat x = startX + c * (cw + gap);
        CGFloat y = topY - r * (ch + gap);
        NSButton *btn = [[NSButton alloc] initWithFrame:NSMakeRect(x, y, cw, ch)];
        btn.title = @"✦";
        btn.tag = idx;
        btn.bordered = NO;
        btn.wantsLayer = YES;
        btn.layer.cornerRadius = 10.0;
        btn.layer.backgroundColor = [NSColor colorWithCalibratedRed:0.20 green:0.32 blue:0.46 alpha:0.48].CGColor;
        btn.layer.borderColor = [NSColor colorWithCalibratedRed:0.70 green:0.86 blue:1.0 alpha:0.32].CGColor;
        btn.layer.borderWidth = 1.0;
        btn.font = [NSFont systemFontOfSize:24];
        btn.target = self;
        btn.action = @selector(memCardClicked:);
        [_memContainer addSubview:btn];
        [_memButtons addObject:btn];
    }

    NSButton *newBtn = [NSButton buttonWithTitle:@"↻ New Shuffle" target:self action:@selector(resetMemory)];
    newBtn.bezelStyle = NSBezelStyleRounded;
    newBtn.frame = NSMakeRect(66, 2, 128, 26);
    [_memContainer addSubview:newBtn];
}

- (void)resetMemory {
    for (int i = 0; i < 12; i++) {
        _memDeck[i] = i / 2;
        _memMatched[i] = NO;
        _memRevealed[i] = NO;
    }
    // Fisher-Yates shuffle
    for (int i = 11; i > 0; i--) {
        int j = (int)arc4random_uniform((uint32_t)(i + 1));
        int tmp = _memDeck[i];
        _memDeck[i] = _memDeck[j];
        _memDeck[j] = tmp;
    }
    _memFirstIdx = -1;
    _memMoves = 0;
    _memPairsFound = 0;
    _memLocked = NO;
    [self refreshMemoryUI];
}

- (void)refreshMemoryUI {
    for (int i = 0; i < 12; i++) {
        NSButton *b = _memButtons[(NSUInteger)i];
        if (_memMatched[i]) {
            b.title = _memSymbols[(NSUInteger)_memDeck[i]];
            b.layer.backgroundColor = [NSColor colorWithCalibratedRed:0.22 green:0.78 blue:0.48 alpha:0.34].CGColor;
            b.layer.borderColor = [NSColor colorWithCalibratedRed:0.45 green:0.96 blue:0.68 alpha:0.75].CGColor;
        } else if (_memRevealed[i]) {
            b.title = _memSymbols[(NSUInteger)_memDeck[i]];
            b.layer.backgroundColor = [NSColor colorWithCalibratedWhite:1.0 alpha:0.24].CGColor;
            b.layer.borderColor = [NSColor colorWithCalibratedWhite:1.0 alpha:0.65].CGColor;
        } else {
            b.title = @"✦";
            b.layer.backgroundColor = [NSColor colorWithCalibratedRed:0.20 green:0.32 blue:0.46 alpha:0.48].CGColor;
            b.layer.borderColor = [NSColor colorWithCalibratedRed:0.70 green:0.86 blue:1.0 alpha:0.32].CGColor;
        }
    }
    NSInteger best = [[NSUserDefaults standardUserDefaults] integerForKey:@"solstice_memory_best_moves"];
    if (_memPairsFound == 6) {
        _memStatusLabel.stringValue = [NSString stringWithFormat:@"🎉 Cleared in %ld moves!%@",
                                       (long)_memMoves,
                                       best > 0 ? [NSString stringWithFormat:@" (Best: %ld)", (long)best] : @""];
    } else {
        _memStatusLabel.stringValue = [NSString stringWithFormat:@"Moves: %ld  •  Pairs: %ld/6%@",
                                       (long)_memMoves, (long)_memPairsFound,
                                       best > 0 ? [NSString stringWithFormat:@"  •  Best: %ld", (long)best] : @""];
    }
}

- (void)memCardClicked:(NSButton *)sender {
    if (_memLocked) return;
    NSInteger idx = sender.tag;
    if (idx < 0 || idx >= 12 || _memMatched[idx] || _memRevealed[idx]) return;

    _memRevealed[idx] = YES;
    if (_memFirstIdx < 0) {
        _memFirstIdx = idx;
        [self refreshMemoryUI];
        return;
    }

    NSInteger first = _memFirstIdx;
    _memFirstIdx = -1;
    _memMoves++;

    if (_memDeck[first] == _memDeck[idx]) {
        _memMatched[first] = YES;
        _memMatched[idx] = YES;
        _memPairsFound++;
        if (_memPairsFound == 6) {
            NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
            NSInteger prevBest = [d integerForKey:@"solstice_memory_best_moves"];
            if (prevBest <= 0 || _memMoves < prevBest) {
                [d setInteger:_memMoves forKey:@"solstice_memory_best_moves"];
            }
            if (self.onScoresUpdated) self.onScoresUpdated();
            if (self.onCatReaction) self.onCatReaction(@"Purr~ Genius! 🃏", YES);
            [[WinterAudioEngine shared] playCatPurr];
        }
        [self refreshMemoryUI];
    } else {
        _memLocked = YES;
        [self refreshMemoryUI];
        __weak typeof(self) weakSelf = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.68 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            MiniGamesWindowController *s = weakSelf;
            if (!s) return;
            s->_memRevealed[first] = NO;
            s->_memRevealed[idx] = NO;
            s->_memLocked = NO;
            [s refreshMemoryUI];
        });
    }
}

@end
