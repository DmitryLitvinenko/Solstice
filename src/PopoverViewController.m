#import "PopoverViewController.h"
#import "WinterAudioEngine.h"
#import <ServiceManagement/ServiceManagement.h>

@implementation PopoverViewController {
    NSSwitch *_enabledSwitch;
    NSSegmentedControl *_tabControl;
    NSView *_tabContainer;
    NSArray<NSView *> *_tabViews;

    // Main tab
    NSSegmentedControl *_presetControl;
    NSSegmentedControl *_audioModeControl;
    NSButton *_sfxCheck;
    NSSlider *_volumeSlider;
    NSTextField *_volumeValue;
    NSButton *_mainSnowCheck;
    NSButton *_mainCatCheck;
    NSButton *_mainTreeCheck;
    NSButton *_mainLightsCheck;
    GarlandPreset _lastActiveGarlandPreset;

    // Snow tab
    NSButton *_snowEnableCheck;
    NSSlider *_intensitySlider;
    NSTextField *_intensityValue;
    NSSlider *_sizeSlider;
    NSTextField *_sizeValue;
    NSSlider *_windSlider;
    NSTextField *_windValue;
    NSSlider *_driftSlider;
    NSTextField *_driftValue;
    NSButton *_winCheck;
    NSButton *_bottomCheck;
    NSButton *_cursorCheck;
    NSButton *_frostCheck;
    NSButton *_pauseFSCheck;
    NSButton *_pauseLPCheck;

    // Lights tab
    NSSegmentedControl *_garlandPresetControl;
    NSPopUpButton *_garlandPatternPopup;
    NSPopUpButton *_garlandPalettePopup;
    NSColorWell *_garlandColorWell;
    NSSlider *_speedSlider;
    NSTextField *_speedValue;
    NSSlider *_brightnessSlider;
    NSTextField *_brightnessValue;
    NSSlider *_bulbSizeSlider;
    NSTextField *_bulbSizeValue;
    NSSlider *_sagSlider;
    NSTextField *_sagValue;

    // Cat tab
    NSButton *_catEnableCheck;
    NSPopUpButton *_catHatPopup;
    NSPopUpButton *_catScarfPopup;
    NSSegmentedControl *_catBehaviorControl;
    NSButton *_laserToggleBtn;

    // Games tab
    NSTextField *_gamesScoresLabel;

    // Hidden Experimental / Labs panel
    NSView *_labsView;
    NSButton *_squidwardCheck;
    NSButton *_labsBtn;
    BOOL _showingLabs;
    NSInteger _lastTabIndex;

    // Footer
    NSButton *_loginCheck;
}

static const CGFloat kContentWidth = 296.0;

- (void)loadView {
    NSView *root = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 324, 464)];
    self.view = root;
    _lastTabIndex = 0;

    NSStackView *outer = [[NSStackView alloc] init];
    outer.orientation = NSUserInterfaceLayoutOrientationVertical;
    outer.alignment = NSLayoutAttributeLeading;
    outer.spacing = 10;
    outer.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:outer];

    [NSLayoutConstraint activateConstraints:@[
        [outer.topAnchor constraintEqualToAnchor:root.topAnchor constant:14],
        [outer.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:14],
        [outer.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-14],
        [outer.bottomAnchor constraintEqualToAnchor:root.bottomAnchor constant:-14]
    ]];

    // Header
    NSStackView *header = [[NSStackView alloc] init];
    header.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    header.alignment = NSLayoutAttributeCenterY;

    NSTextField *title = [NSTextField labelWithString:@"✨ Solstice"];
    title.font = [NSFont boldSystemFontOfSize:14];

    NSString *ver = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"1.1.1";
    NSTextField *verLbl = [NSTextField labelWithString:[NSString stringWithFormat:@"v%@", ver]];
    verLbl.font = [NSFont monospacedDigitSystemFontOfSize:10.5 weight:NSFontWeightMedium];
    verLbl.textColor = [NSColor tertiaryLabelColor];

    _enabledSwitch = [[NSSwitch alloc] init];
    _enabledSwitch.target = self;
    _enabledSwitch.action = @selector(settingsChanged:);
    _enabledSwitch.toolTip = @"Toggle all Solstice overlays and sound (Tip: Right-click ❄️ in menu bar)";

    NSView *hSpacer = [[NSView alloc] init];
    [hSpacer setContentHuggingPriority:1 forOrientation:NSLayoutConstraintOrientationHorizontal];

    [header addArrangedSubview:title];
    [header addArrangedSubview:verLbl];
    [header addArrangedSubview:hSpacer];
    [header addArrangedSubview:_enabledSwitch];
    [outer addArrangedSubview:header];
    [header.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;

    // Clean 5-Tab Segmented Bar
    _tabControl = [NSSegmentedControl segmentedControlWithLabels:@[@"Main", @"Snow", @"Lights", @"Cat", @"Games"]
                                                    trackingMode:NSSegmentSwitchTrackingSelectOne
                                                          target:self
                                                          action:@selector(tabChanged:)];
    _tabControl.controlSize = NSControlSizeSmall;
    _tabControl.segmentDistribution = NSSegmentDistributionFillEqually;
    _tabControl.selectedSegment = 0;
    [outer addArrangedSubview:_tabControl];
    [_tabControl.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;

    // Tab Container
    _tabContainer = [[NSView alloc] init];
    _tabContainer.translatesAutoresizingMaskIntoConstraints = NO;
    [outer addArrangedSubview:_tabContainer];
    [_tabContainer.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;
    [_tabContainer.heightAnchor constraintEqualToConstant:336].active = YES;

    _tabViews = @[
        [self buildMainTab],
        [self buildSnowTab],
        [self buildLightsTab],
        [self buildCatTab],
        [self buildGamesTab]
    ];

    for (NSView *tv in _tabViews) {
        tv.translatesAutoresizingMaskIntoConstraints = NO;
        [_tabContainer addSubview:tv];
        [NSLayoutConstraint activateConstraints:@[
            [tv.topAnchor constraintEqualToAnchor:_tabContainer.topAnchor],
            [tv.leadingAnchor constraintEqualToAnchor:_tabContainer.leadingAnchor],
            [tv.trailingAnchor constraintEqualToAnchor:_tabContainer.trailingAnchor]
        ]];
    }

    // Hidden Labs / Experimental view inside the same container
    _labsView = [self buildLabsView];
    _labsView.translatesAutoresizingMaskIntoConstraints = NO;
    _labsView.hidden = YES;
    [_tabContainer addSubview:_labsView];
    [NSLayoutConstraint activateConstraints:@[
        [_labsView.topAnchor constraintEqualToAnchor:_tabContainer.topAnchor],
        [_labsView.leadingAnchor constraintEqualToAnchor:_tabContainer.leadingAnchor],
        [_labsView.trailingAnchor constraintEqualToAnchor:_tabContainer.trailingAnchor]
    ]];

    [outer addArrangedSubview:[self makeDivider]];

    // Footer: Launch at Login + Labs + Quit
    NSStackView *footer = [[NSStackView alloc] init];
    footer.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    footer.alignment = NSLayoutAttributeCenterY;
    footer.spacing = 10;

    _loginCheck = [NSButton checkboxWithTitle:@"Launch at Login" target:self action:@selector(loginToggled:)];
    _loginCheck.controlSize = NSControlSizeSmall;
    if (@available(macOS 13.0, *)) {
        _loginCheck.state = ([SMAppService mainAppService].status == SMAppServiceStatusEnabled)
            ? NSControlStateValueOn : NSControlStateValueOff;
    }

    NSView *fSpacer = [[NSView alloc] init];
    [fSpacer setContentHuggingPriority:1 forOrientation:NSLayoutConstraintOrientationHorizontal];

    _labsBtn = [NSButton buttonWithTitle:@"🧪 Labs" target:self action:@selector(labsToggled:)];
    _labsBtn.bordered = NO;
    _labsBtn.font = [NSFont systemFontOfSize:11];
    _labsBtn.contentTintColor = [NSColor secondaryLabelColor];

    NSButton *quitBtn = [NSButton buttonWithTitle:@"Quit" target:self action:@selector(quitClicked:)];
    quitBtn.bordered = NO;
    quitBtn.font = [NSFont systemFontOfSize:11.5];
    quitBtn.contentTintColor = [NSColor secondaryLabelColor];

    [footer addArrangedSubview:_loginCheck];
    [footer addArrangedSubview:fSpacer];
    [footer addArrangedSubview:_labsBtn];
    [footer addArrangedSubview:quitBtn];
    [outer addArrangedSubview:footer];
    [footer.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;

    [self showTabIndex:0];
    [self syncFromSettings];
    [self refreshGameScores];
}

- (void)viewWillAppear {
    [super viewWillAppear];
    [self syncFromSettings];
    [self refreshGameScores];
}

#pragma mark - Tab Builders

- (NSStackView *)makeTabStack {
    NSStackView *s = [[NSStackView alloc] init];
    s.orientation = NSUserInterfaceLayoutOrientationVertical;
    s.alignment = NSLayoutAttributeLeading;
    s.spacing = 9;
    return s;
}

- (NSView *)buildMainTab {
    NSStackView *s = [self makeTabStack];
    s.spacing = 7;

    [s addArrangedSubview:[self makeSectionLabel:@"Theme Preset"]];
    _presetControl = [NSSegmentedControl segmentedControlWithLabels:@[@"Focus", @"Cozy", @"Aurora", @"Blizzard"]
                                                       trackingMode:NSSegmentSwitchTrackingSelectOne
                                                             target:self
                                                             action:@selector(presetClicked:)];
    _presetControl.segmentDistribution = NSSegmentDistributionFillEqually;
    _presetControl.selectedSegment = -1;
    [s addArrangedSubview:_presetControl];
    [_presetControl.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;

    [s addArrangedSubview:[self makeDivider]];

    NSStackView *audioHeader = [[NSStackView alloc] init];
    audioHeader.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    audioHeader.alignment = NSLayoutAttributeCenterY;
    NSTextField *audioLbl = [self makeSectionLabel:@"Ambient Music"];
    NSView *audioSpacer = [[NSView alloc] init];
    [audioSpacer setContentHuggingPriority:1 forOrientation:NSLayoutConstraintOrientationHorizontal];
    _sfxCheck = [NSButton checkboxWithTitle:@"🔊 Action SFX" target:self action:@selector(audioChanged:)];
    _sfxCheck.controlSize = NSControlSizeSmall;
    _sfxCheck.font = [NSFont systemFontOfSize:11];
    _sfxCheck.toolTip = @"Toggle action sound effects (cat purr/meow, sleigh bells, tornado, mini-game chimes) independently of ambient music";
    [audioHeader addArrangedSubview:audioLbl];
    [audioHeader addArrangedSubview:audioSpacer];
    [audioHeader addArrangedSubview:_sfxCheck];
    [audioHeader.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;
    [s addArrangedSubview:audioHeader];

    _audioModeControl = [NSSegmentedControl segmentedControlWithLabels:@[@"Off", @"🔥 Hearth", @"🌌 Cosmic", @"🎵 Chimes"]
                                                          trackingMode:NSSegmentSwitchTrackingSelectOne
                                                                target:self
                                                                action:@selector(audioChanged:)];
    _audioModeControl.controlSize = NSControlSizeSmall;
    _audioModeControl.segmentDistribution = NSSegmentDistributionFillEqually;
    [s addArrangedSubview:_audioModeControl];
    [_audioModeControl.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;

    [s addArrangedSubview:[self makeSliderRow:@"Volume" min:0.0 max:1.0 slider:&_volumeSlider valueLabel:&_volumeValue]];
    _volumeSlider.action = @selector(audioChanged:);

    [s addArrangedSubview:[self makeDivider]];
    [s addArrangedSubview:[self makeSectionLabel:@"Quick Actions"]];

    NSButton *plowMainBtn = [NSButton buttonWithTitle:@"🚂 Snow Express" target:self action:@selector(plowClicked:)];
    plowMainBtn.bezelStyle = NSBezelStyleRounded;
    plowMainBtn.toolTip = @"Send Santa's sleigh over the Dock & the Winter Snowplow Express along the bottom";
    NSButton *tornadoBtn = [NSButton buttonWithTitle:@"🌪️ Tornado" target:self action:@selector(tornadoClicked:)];
    tornadoBtn.bezelStyle = NSBezelStyleRounded;
    tornadoBtn.toolTip = @"Unleash a winter whirlwind that swirls falling snow";
    [s addArrangedSubview:[self makePairRow:plowMainBtn right:tornadoBtn]];

    NSButton *snowfallBtn = [NSButton buttonWithTitle:@"🌨️ Snowfall" target:self action:@selector(explosionClicked:)];
    snowfallBtn.bezelStyle = NSBezelStyleRounded;
    snowfallBtn.toolTip = @"Trigger a sudden heavy snowfall that blankets all windows & bottom";
    NSButton *resetBtn = [NSButton buttonWithTitle:@"↩️ Reset" target:self action:@selector(resetClicked:)];
    resetBtn.bezelStyle = NSBezelStyleRounded;
    resetBtn.toolTip = @"Restore calm default snowfall";
    [s addArrangedSubview:[self makePairRow:snowfallBtn right:resetBtn]];

    _lastActiveGarlandPreset = GarlandPresetTopBar;
    _mainSnowCheck = [NSButton checkboxWithTitle:@"❄️ Snow" target:self action:@selector(mainQuickToggled:)];
    _mainCatCheck = [NSButton checkboxWithTitle:@"🐱 Cat" target:self action:@selector(mainQuickToggled:)];
    _mainTreeCheck = [NSButton checkboxWithTitle:@"🎄 Tree" target:self action:@selector(mainQuickToggled:)];
    _mainLightsCheck = [NSButton checkboxWithTitle:@"💡 Lights" target:self action:@selector(mainQuickToggled:)];
    for (NSButton *cb in @[_mainSnowCheck, _mainCatCheck, _mainTreeCheck, _mainLightsCheck]) {
        cb.controlSize = NSControlSizeSmall;
        cb.font = [NSFont systemFontOfSize:11];
    }
    NSStackView *quickRow = [NSStackView stackViewWithViews:@[_mainSnowCheck, _mainCatCheck, _mainTreeCheck, _mainLightsCheck]];
    quickRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    quickRow.distribution = NSStackViewDistributionFillEqually;
    quickRow.spacing = 4;
    [quickRow.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;
    [s addArrangedSubview:quickRow];

    return s;
}

- (NSView *)buildSnowTab {
    NSStackView *s = [self makeTabStack];
    s.spacing = 7;

    _snowEnableCheck = [NSButton checkboxWithTitle:@"❄️ Enable Snowfall" target:self action:@selector(snowEnableToggled:)];
    [s addArrangedSubview:_snowEnableCheck];

    [s addArrangedSubview:[self makeSliderRow:@"Snowfall Intensity" min:0 max:1000 slider:&_intensitySlider valueLabel:&_intensityValue]];
    [s addArrangedSubview:[self makeSliderRow:@"Snowflake Size" min:0.6 max:1.8 slider:&_sizeSlider valueLabel:&_sizeValue]];
    [s addArrangedSubview:[self makeSliderRow:@"Wind" min:-1.0 max:1.0 slider:&_windSlider valueLabel:&_windValue]];
    [s addArrangedSubview:[self makeSliderRow:@"Max Drift Height" min:8 max:140 slider:&_driftSlider valueLabel:&_driftValue]];

    [s addArrangedSubview:[self makeDivider]];

    _winCheck = [NSButton checkboxWithTitle:@"Window Drifts" target:self action:@selector(settingsChanged:)];
    _bottomCheck = [NSButton checkboxWithTitle:@"Bottom Drift" target:self action:@selector(settingsChanged:)];
    _cursorCheck = [NSButton checkboxWithTitle:@"Cursor Brush" target:self action:@selector(settingsChanged:)];
    _frostCheck = [NSButton checkboxWithTitle:@"Corner Frost" target:self action:@selector(settingsChanged:)];

    [s addArrangedSubview:[self makePairRow:_winCheck right:_bottomCheck]];
    [s addArrangedSubview:[self makePairRow:_cursorCheck right:_frostCheck]];

    [s addArrangedSubview:[self makeDivider]];
    _pauseFSCheck = [NSButton checkboxWithTitle:@"🎬 Pause in Fullscreen" target:self action:@selector(settingsChanged:)];
    _pauseFSCheck.controlSize = NSControlSizeSmall;
    _pauseFSCheck.font = [NSFont systemFontOfSize:11];
    _pauseFSCheck.toolTip = @"Automatically pause Solstice over fullscreen videos, presentations & games";
    _pauseLPCheck = [NSButton checkboxWithTitle:@"🔋 Low Power Pause" target:self action:@selector(settingsChanged:)];
    _pauseLPCheck.controlSize = NSControlSizeSmall;
    _pauseLPCheck.font = [NSFont systemFontOfSize:11];
    _pauseLPCheck.toolTip = @"Automatically pause Solstice when macOS Low Power Mode is active";
    [s addArrangedSubview:[self makePairRow:_pauseFSCheck right:_pauseLPCheck]];

    NSTextField *snowTip = [NSTextField wrappingLabelWithString:@"Tip: Shake any window to drop its snow! Right-click ❄️ in the menu bar to pause."];
    snowTip.font = [NSFont systemFontOfSize:10.5];
    snowTip.textColor = [NSColor secondaryLabelColor];
    [s addArrangedSubview:snowTip];
    [snowTip.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;

    return s;
}

- (NSView *)buildLightsTab {
    NSStackView *s = [self makeTabStack];
    s.spacing = 6;

    [s addArrangedSubview:[self makeSectionLabel:@"Garland Layout"]];
    _garlandPresetControl = [NSSegmentedControl segmentedControlWithLabels:@[@"Top", @"Windows", @"Both", @"Frame", @"Off"]
                                                              trackingMode:NSSegmentSwitchTrackingSelectOne
                                                                    target:self
                                                                    action:@selector(settingsChanged:)];
    _garlandPresetControl.controlSize = NSControlSizeSmall;
    _garlandPresetControl.segmentDistribution = NSSegmentDistributionFillEqually;
    [s addArrangedSubview:_garlandPresetControl];
    [_garlandPresetControl.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;

    // Blink style + Color palette + Custom color picker in one crisp row
    NSStackView *styleRow = [[NSStackView alloc] init];
    styleRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    styleRow.alignment = NSLayoutAttributeCenterY;
    styleRow.spacing = 6;

    _garlandPatternPopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    _garlandPatternPopup.controlSize = NSControlSizeSmall;
    _garlandPatternPopup.font = [NSFont systemFontOfSize:11];
    [_garlandPatternPopup addItemsWithTitles:@[@"✨ Twinkle", @"🌊 Wave", @"⚡ Chase", @"💫 Pulse", @"🌟 Sparkle", @"💡 Steady"]];
    _garlandPatternPopup.target = self;
    _garlandPatternPopup.action = @selector(settingsChanged:);

    _garlandPalettePopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    _garlandPalettePopup.controlSize = NSControlSizeSmall;
    _garlandPalettePopup.font = [NSFont systemFontOfSize:11];
    [_garlandPalettePopup addItemsWithTitles:@[@"Classic", @"Warm Gold", @"Ice Blue", @"Candy", @"Aurora", @"Sunset", @"Neon", @"Custom"]];
    _garlandPalettePopup.target = self;
    _garlandPalettePopup.action = @selector(settingsChanged:);

    _garlandColorWell = [[NSColorWell alloc] initWithFrame:NSMakeRect(0, 0, 28, 20)];
    _garlandColorWell.target = self;
    _garlandColorWell.action = @selector(customColorChanged:);
    _garlandColorWell.toolTip = @"Pick a custom garland color (switches palette to Custom)";
    [_garlandColorWell.widthAnchor constraintEqualToConstant:28].active = YES;
    [_garlandColorWell.heightAnchor constraintEqualToConstant:20].active = YES;

    [styleRow addArrangedSubview:_garlandPatternPopup];
    [styleRow addArrangedSubview:_garlandPalettePopup];
    [styleRow addArrangedSubview:_garlandColorWell];
    [_garlandPatternPopup.widthAnchor constraintEqualToAnchor:_garlandPalettePopup.widthAnchor].active = YES;
    [styleRow.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;
    [s addArrangedSubview:styleRow];

    [s addArrangedSubview:[self makeSliderRow:@"Blink Speed" min:0.2 max:3.0 slider:&_speedSlider valueLabel:&_speedValue]];
    [s addArrangedSubview:[self makeSliderRow:@"Brightness & Glow" min:0.3 max:1.5 slider:&_brightnessSlider valueLabel:&_brightnessValue]];
    [s addArrangedSubview:[self makeSliderRow:@"Bulb Size" min:0.7 max:1.5 slider:&_bulbSizeSlider valueLabel:&_bulbSizeValue]];
    [s addArrangedSubview:[self makeSliderRow:@"Droop (or Pull Cord)" min:0.3 max:2.5 slider:&_sagSlider valueLabel:&_sagValue]];

    NSButton *hangBtn = [NSButton buttonWithTitle:@"✋ Stretch / Hang" target:self action:@selector(hangGarlandClicked:)];
    hangBtn.bezelStyle = NSBezelStyleRounded;
    hangBtn.toolTip = @"Enter Lights Mode: drag any garland cord to stretch it or draw a new strand";
    NSButton *clearG = [NSButton buttonWithTitle:@"↩️ Reset Lights" target:self action:@selector(clearCustomGarlandsClicked:)];
    clearG.bezelStyle = NSBezelStyleRounded;
    [s addArrangedSubview:[self makePairRow:hangBtn right:clearG]];

    return s;
}

- (NSView *)buildCatTab {
    NSStackView *s = [self makeTabStack];
    s.spacing = 6.5;

    _catEnableCheck = [NSButton checkboxWithTitle:@"🐱 Show Desktop Cat" target:self action:@selector(catSettingsChanged:)];
    [s addArrangedSubview:_catEnableCheck];

    [s addArrangedSubview:[self makeSectionLabel:@"Accessories"]];

    _catHatPopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    _catHatPopup.controlSize = NSControlSizeSmall;
    _catHatPopup.font = [NSFont systemFontOfSize:11];
    [_catHatPopup addItemsWithTitles:@[@"No Hat", @"🎅 Santa Hat", @"🧶 Beanie"]];
    _catHatPopup.target = self;
    _catHatPopup.action = @selector(catSettingsChanged:);

    _catScarfPopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    _catScarfPopup.controlSize = NSControlSizeSmall;
    _catScarfPopup.font = [NSFont systemFontOfSize:11];
    [_catScarfPopup addItemsWithTitles:@[@"No Scarf", @"🔴 Red Scarf", @"🔵 Blue Scarf", @"🟢 Green Scarf"]];
    _catScarfPopup.target = self;
    _catScarfPopup.action = @selector(catSettingsChanged:);

    [s addArrangedSubview:[self makePairRow:_catHatPopup right:_catScarfPopup]];

    [s addArrangedSubview:[self makeSectionLabel:@"Behavior & Play"]];
    _catBehaviorControl = [NSSegmentedControl segmentedControlWithLabels:@[@"Auto", @"Follow", @"Bottom", @"Sleep"]
                                                            trackingMode:NSSegmentSwitchTrackingSelectOne
                                                                  target:self
                                                                  action:@selector(catSettingsChanged:)];
    _catBehaviorControl.controlSize = NSControlSizeSmall;
    _catBehaviorControl.segmentDistribution = NSSegmentDistributionFillEqually;
    [s addArrangedSubview:_catBehaviorControl];
    [_catBehaviorControl.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;

    _laserToggleBtn = [NSButton buttonWithTitle:@"🔴 Laser: Off" target:self action:@selector(laserToggled:)];
    _laserToggleBtn.bezelStyle = NSBezelStyleRounded;
    NSButton *treatBtn = [NSButton buttonWithTitle:@"🐟 Drop Treat" target:self action:@selector(dropTreatClicked:)];
    treatBtn.bezelStyle = NSBezelStyleRounded;
    [s addArrangedSubview:[self makePairRow:_laserToggleBtn right:treatBtn]];

    NSTextField *tip = [NSTextField wrappingLabelWithString:@"Stroke with cursor to pet, or grab & drag the cat onto any window!"];
    tip.font = [NSFont systemFontOfSize:10.5];
    tip.textColor = [NSColor secondaryLabelColor];
    [s addArrangedSubview:tip];
    [tip.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;

    return s;
}

- (NSView *)buildGamesTab {
    NSStackView *s = [self makeTabStack];
    s.spacing = 8;

    [s addArrangedSubview:[self makeSectionLabel:@"Floating Winter Mini-Games"]];
    NSButton *tttBtn = [NSButton buttonWithTitle:@"❄️ Tic-Tac-Toe" target:self action:@selector(ticTacToeClicked:)];
    tttBtn.bezelStyle = NSBezelStyleRounded;
    NSButton *memBtn = [NSButton buttonWithTitle:@"🃏 Winter Memory" target:self action:@selector(winterMemoryClicked:)];
    memBtn.bezelStyle = NSBezelStyleRounded;
    [s addArrangedSubview:[self makePairRow:tttBtn right:memBtn]];

    NSButton *fishBtn = [NSButton buttonWithTitle:@"🐟 Catch the Fish" target:self action:@selector(catchFishClicked:)];
    fishBtn.bezelStyle = NSBezelStyleRounded;
    NSButton *brkBtn = [NSButton buttonWithTitle:@"🧱 Snowball Breaker" target:self action:@selector(snowballBreakerClicked:)];
    brkBtn.bezelStyle = NSBezelStyleRounded;
    [s addArrangedSubview:[self makePairRow:fishBtn right:brkBtn]];

    NSTextField *boardTip = [NSTextField wrappingLabelWithString:@"Opens in a snow-free floating glass window above the snowfall without blocking your other apps."];
    boardTip.font = [NSFont systemFontOfSize:10.5];
    boardTip.textColor = [NSColor secondaryLabelColor];
    [s addArrangedSubview:boardTip];
    [boardTip.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;

    [s addArrangedSubview:[self makeDivider]];
    [s addArrangedSubview:[self makeSectionLabel:@"Full-Screen Winter Modes"]];

    NSButton *sbBtn = [NSButton buttonWithTitle:@"🎯 Snowball Fight" target:self action:@selector(snowballClicked:)];
    sbBtn.bezelStyle = NSBezelStyleRounded;
    NSButton *smBtn = [NSButton buttonWithTitle:@"⛄️ Snowman Mode" target:self action:@selector(snowmanClicked:)];
    smBtn.bezelStyle = NSBezelStyleRounded;
    [s addArrangedSubview:[self makePairRow:sbBtn right:smBtn]];

    [s addArrangedSubview:[self makeDivider]];
    [s addArrangedSubview:[self makeSectionLabel:@"🏆 Best Scores"]];

    _gamesScoresLabel = [NSTextField wrappingLabelWithString:@""];
    _gamesScoresLabel.font = [NSFont monospacedDigitSystemFontOfSize:11 weight:NSFontWeightMedium];
    _gamesScoresLabel.textColor = [NSColor secondaryLabelColor];
    [s addArrangedSubview:_gamesScoresLabel];
    [_gamesScoresLabel.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;

    return s;
}

- (void)refreshGameScores {
    if (!_gamesScoresLabel) return;
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    NSInteger tttW = [d integerForKey:@"solstice_ttt_wins"];
    NSInteger memB = [d integerForKey:@"solstice_memory_best_moves"];
    NSInteger fishB = [d integerForKey:@"solstice_fish_best_score"];
    NSInteger brkB = [d integerForKey:@"solstice_breaker_best_score"];
    NSInteger sbB = [d integerForKey:@"solstice_snowball_best_score"];
    NSString *memStr = (memB > 0) ? [NSString stringWithFormat:@"%ld moves", (long)memB] : @"—";
    _gamesScoresLabel.stringValue = [NSString stringWithFormat:@"❄️ Tic-Tac-Toe: %ld wins   •   🃏 Memory: %@\n🐟 Catch Fish: %ld pts   •   🧱 Breaker: %ld pts\n🎯 Snowballs: %ld pts",
                                     (long)tttW, memStr, (long)fishB, (long)brkB, (long)sbB];
}

- (NSView *)buildLabsView {
    NSStackView *s = [self makeTabStack];
    s.spacing = 9;

    [s addArrangedSubview:[self makeSectionLabel:@"🧪 Experimental Labs"]];

    NSTextField *desc = [NSTextField wrappingLabelWithString:@"Wild experimental effects & characters tucked away from the main controls."];
    desc.font = [NSFont systemFontOfSize:11];
    desc.textColor = [NSColor secondaryLabelColor];
    [s addArrangedSubview:desc];
    [desc.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;

    [s addArrangedSubview:[self makeDivider]];

    NSButton *randomBtn = [NSButton buttonWithTitle:@"🎲 Random Surprise" target:self action:@selector(randomClicked:)];
    randomBtn.bezelStyle = NSBezelStyleRounded;
    [s addArrangedSubview:randomBtn];
    [randomBtn.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;

    NSButton *blastBtn = [NSButton buttonWithTitle:@"💥 Snow Explosion (Blanket All)" target:self action:@selector(explosionClicked:)];
    blastBtn.bezelStyle = NSBezelStyleRounded;
    [s addArrangedSubview:blastBtn];
    [blastBtn.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;

    NSButton *patBtn = [NSButton buttonWithTitle:@"⭐️ Drop Patrick into Snow" target:self action:@selector(patrickClicked:)];
    patBtn.bezelStyle = NSBezelStyleRounded;
    [s addArrangedSubview:patBtn];
    [patBtn.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;

    _squidwardCheck = [NSButton checkboxWithTitle:@"🐙 Show Grumpy Squidward" target:self action:@selector(squidwardToggled:)];
    [s addArrangedSubview:_squidwardCheck];

    NSButton *collabBtn = [NSButton buttonWithTitle:@"⭐️➡️🐙 Drop Patrick on Squidward" target:self action:@selector(collabPatrickSquidClicked:)];
    collabBtn.bezelStyle = NSBezelStyleRounded;
    [s addArrangedSubview:collabBtn];
    [collabBtn.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;

    return s;
}

#pragma mark - UI Helpers

- (NSTextField *)makeSectionLabel:(NSString *)text {
    NSTextField *lbl = [NSTextField labelWithString:text];
    lbl.font = [NSFont systemFontOfSize:11 weight:NSFontWeightMedium];
    lbl.textColor = [NSColor secondaryLabelColor];
    return lbl;
}

- (NSView *)makePairRow:(NSView *)left right:(NSView *)right {
    NSStackView *row = [[NSStackView alloc] init];
    row.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    row.distribution = NSStackViewDistributionFillEqually;
    row.spacing = 6;
    [row addArrangedSubview:left];
    [row addArrangedSubview:right];
    [row.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;
    return row;
}

- (NSBox *)makeDivider {
    NSBox *line = [[NSBox alloc] init];
    line.boxType = NSBoxSeparator;
    line.translatesAutoresizingMaskIntoConstraints = NO;
    [line.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;
    return line;
}

- (NSView *)makeSliderRow:(NSString *)title
                      min:(double)minVal
                      max:(double)maxVal
                   slider:(NSSlider * __strong *)sliderOut
               valueLabel:(NSTextField * __strong *)labelOut {
    NSStackView *col = [[NSStackView alloc] init];
    col.orientation = NSUserInterfaceLayoutOrientationVertical;
    col.alignment = NSLayoutAttributeLeading;
    col.spacing = 1;

    NSStackView *top = [[NSStackView alloc] init];
    top.orientation = NSUserInterfaceLayoutOrientationHorizontal;

    NSTextField *lbl = [NSTextField labelWithString:title];
    lbl.font = [NSFont systemFontOfSize:11.5];

    NSView *sp = [[NSView alloc] init];
    [sp setContentHuggingPriority:1 forOrientation:NSLayoutConstraintOrientationHorizontal];

    NSTextField *valLbl = [NSTextField labelWithString:@""];
    valLbl.font = [NSFont monospacedDigitSystemFontOfSize:11 weight:NSFontWeightRegular];
    valLbl.textColor = [NSColor secondaryLabelColor];

    [top addArrangedSubview:lbl];
    [top addArrangedSubview:sp];
    [top addArrangedSubview:valLbl];

    NSSlider *sl = [NSSlider sliderWithValue:minVal minValue:minVal maxValue:maxVal target:self action:@selector(settingsChanged:)];
    sl.controlSize = NSControlSizeSmall;
    sl.continuous = YES;

    [col addArrangedSubview:top];
    [col addArrangedSubview:sl];
    [top.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;
    [sl.widthAnchor constraintEqualToConstant:kContentWidth].active = YES;

    *sliderOut = sl;
    *labelOut = valLbl;
    return col;
}

#pragma mark - State Sync

- (void)showTabIndex:(NSInteger)idx {
    if (idx < 0 || idx >= (NSInteger)_tabViews.count) idx = 0;
    _lastTabIndex = idx;
    _showingLabs = NO;
    _labsView.hidden = YES;
    _labsBtn.title = @"🧪 Labs";
    _tabControl.selectedSegment = idx;
    for (NSUInteger i = 0; i < _tabViews.count; i++) {
        _tabViews[i].hidden = ((NSInteger)i != idx);
    }
}

- (void)tabChanged:(NSSegmentedControl *)sender {
    [self showTabIndex:sender.selectedSegment];
}

- (void)labsToggled:(id)sender {
    if (_showingLabs) {
        [self showTabIndex:_lastTabIndex];
    } else {
        _showingLabs = YES;
        _tabControl.selectedSegment = -1;
        for (NSView *tv in _tabViews) tv.hidden = YES;
        _labsView.hidden = NO;
        _labsBtn.title = @"← Back";
    }
}

- (void)setControlsEnabled:(BOOL)enabled inView:(NSView *)view {
    for (NSView *sub in view.subviews) {
        if ([sub isKindOfClass:[NSControl class]]) {
            ((NSControl *)sub).enabled = enabled;
        }
        [self setControlsEnabled:enabled inView:sub];
    }
}

- (void)syncFromSettings {
    SnowSettings *s = [SnowSettings shared];
    _enabledSwitch.state = s.isEnabled ? NSControlStateValueOn : NSControlStateValueOff;
    _tabContainer.alphaValue = s.isEnabled ? 1.0 : 0.45;
    _tabControl.alphaValue = s.isEnabled ? 1.0 : 0.55;
    _tabControl.enabled = s.isEnabled;
    [self setControlsEnabled:s.isEnabled inView:_tabContainer];
    _presetControl.selectedSegment = s.activePresetIndex;
    _mainSnowCheck.state = s.showSnow ? NSControlStateValueOn : NSControlStateValueOff;
    _snowEnableCheck.state = s.showSnow ? NSControlStateValueOn : NSControlStateValueOff;
    _audioModeControl.selectedSegment = (NSInteger)s.audioMode;
    _sfxCheck.state = s.soundEffectsEnabled ? NSControlStateValueOn : NSControlStateValueOff;
    _volumeSlider.doubleValue = s.audioVolume;

    _intensitySlider.doubleValue = s.intensity;
    _sizeSlider.doubleValue = s.flakeSize;
    _windSlider.doubleValue = s.wind;
    _driftSlider.doubleValue = s.maxDriftHeight;
    _winCheck.state = s.accumulateOnWindows ? NSControlStateValueOn : NSControlStateValueOff;
    _bottomCheck.state = s.accumulateOnBottom ? NSControlStateValueOn : NSControlStateValueOff;
    _cursorCheck.state = s.cursorInteraction ? NSControlStateValueOn : NSControlStateValueOff;
    _frostCheck.state = s.showCornerFrost ? NSControlStateValueOn : NSControlStateValueOff;
    _pauseFSCheck.state = s.pauseInFullscreen ? NSControlStateValueOn : NSControlStateValueOff;
    _pauseLPCheck.state = s.pauseOnLowPower ? NSControlStateValueOn : NSControlStateValueOff;

    _garlandPresetControl.selectedSegment = (NSInteger)s.garlandPreset;
    if (s.garlandPreset != GarlandPresetOff) {
        _lastActiveGarlandPreset = s.garlandPreset;
    }
    _mainLightsCheck.state = (s.garlandPreset != GarlandPresetOff) ? NSControlStateValueOn : NSControlStateValueOff;
    [_garlandPatternPopup selectItemAtIndex:MAX(0, MIN(5, (NSInteger)s.garlandPattern))];
    [_garlandPalettePopup selectItemAtIndex:MAX(0, MIN(7, (NSInteger)s.garlandPalette))];
    _garlandColorWell.color = [NSColor colorWithSRGBRed:s.garlandCustomR green:s.garlandCustomG blue:s.garlandCustomB alpha:1.0];
    _speedSlider.doubleValue = s.garlandSpeed;
    _brightnessSlider.doubleValue = s.garlandBrightness;
    _bulbSizeSlider.doubleValue = s.garlandBulbSize;
    _sagSlider.doubleValue = s.garlandSag;
    _mainTreeCheck.state = s.showTree ? NSControlStateValueOn : NSControlStateValueOff;

    _catEnableCheck.state = s.showCat ? NSControlStateValueOn : NSControlStateValueOff;
    _mainCatCheck.state = s.showCat ? NSControlStateValueOn : NSControlStateValueOff;
    [_catHatPopup selectItemAtIndex:MAX(0, MIN(2, (NSInteger)s.catHat))];
    NSInteger scarfPopupIdx = (s.catScarf == CatScarfNone) ? 0 : ((NSInteger)s.catScarf + 1);
    [_catScarfPopup selectItemAtIndex:MAX(0, MIN(3, scarfPopupIdx))];
    _catBehaviorControl.selectedSegment = (NSInteger)s.catBehavior;
    _laserToggleBtn.title = s.catLaserActive ? @"🔴 Laser: ON" : @"🔴 Laser: Off";
    _squidwardCheck.state = s.showSquidward ? NSControlStateValueOn : NSControlStateValueOff;

    [self updateValueLabels];
}

- (void)updateValueLabels {
    SnowSettings *s = [SnowSettings shared];
    int pct = (int)round(s.intensity / 10.0);
    if (!s.showSnow || pct <= 0) {
        _intensityValue.stringValue = @"Off";
    } else if (pct < 15) {
        _intensityValue.stringValue = [NSString stringWithFormat:@"Light (%d%%)", pct];
    } else if (pct < 38) {
        _intensityValue.stringValue = [NSString stringWithFormat:@"Cozy (%d%%)", pct];
    } else if (pct < 72) {
        _intensityValue.stringValue = [NSString stringWithFormat:@"Heavy (%d%%)", pct];
    } else {
        _intensityValue.stringValue = [NSString stringWithFormat:@"Storm (%d%%)", pct];
    }
    _sizeValue.stringValue = [NSString stringWithFormat:@"%.1fx", s.flakeSize];
    if (fabs(s.wind) < 0.08) {
        _windValue.stringValue = @"Calm";
    } else {
        NSString *arrow = s.wind > 0 ? @"→" : @"←";
        _windValue.stringValue = [NSString stringWithFormat:@"%@ %d%%", arrow, (int)round(fabs(s.wind) * 100)];
    }
    _driftValue.stringValue = [NSString stringWithFormat:@"%dpx", (int)round(s.maxDriftHeight)];
    _speedValue.stringValue = [NSString stringWithFormat:@"%.1fx", s.garlandSpeed];
    _brightnessValue.stringValue = [NSString stringWithFormat:@"%d%%", (int)round(s.garlandBrightness * 100)];
    _bulbSizeValue.stringValue = [NSString stringWithFormat:@"%.1fx", s.garlandBulbSize];
    _sagValue.stringValue = [NSString stringWithFormat:@"%d%%", (int)round(s.garlandSag * 100)];
    _volumeValue.stringValue = [NSString stringWithFormat:@"%d%%", (int)round(s.audioVolume * 100)];
}

#pragma mark - Actions

- (void)audioChanged:(id)sender {
    SnowSettings *s = [SnowSettings shared];
    s.audioMode = (AudioMode)_audioModeControl.selectedSegment;
    s.soundEffectsEnabled = (_sfxCheck.state == NSControlStateValueOn);
    s.audioVolume = _volumeSlider.doubleValue;
    [s save];
    [[WinterAudioEngine shared] applySettings:s];
    [self updateValueLabels];
}

- (void)presetClicked:(NSSegmentedControl *)sender {
    [[SnowSettings shared] applyPreset:sender.selectedSegment];
    [self syncFromSettings];
    if (self.onPresetApplied) self.onPresetApplied();
}

- (void)snowEnableToggled:(NSButton *)sender {
    SnowSettings *s = [SnowSettings shared];
    s.showSnow = (sender.state == NSControlStateValueOn);
    if (s.showSnow && s.intensity < 10.0) {
        s.intensity = 240.0;
    }
    s.activePresetIndex = -1;
    [s save];
    [self syncFromSettings];
}

- (void)mainQuickToggled:(NSButton *)sender {
    SnowSettings *s = [SnowSettings shared];
    if (sender == _mainSnowCheck) {
        s.showSnow = (_mainSnowCheck.state == NSControlStateValueOn);
        if (s.showSnow && s.intensity < 10.0) {
            s.intensity = 240.0;
        }
    }
    s.showCat = (_mainCatCheck.state == NSControlStateValueOn);
    s.showTree = (_mainTreeCheck.state == NSControlStateValueOn);
    if (sender == _mainLightsCheck) {
        if (_mainLightsCheck.state == NSControlStateValueOn) {
            s.garlandPreset = (_lastActiveGarlandPreset != GarlandPresetOff) ? _lastActiveGarlandPreset : GarlandPresetTopBar;
        } else {
            if (s.garlandPreset != GarlandPresetOff) {
                _lastActiveGarlandPreset = s.garlandPreset;
            }
            s.garlandPreset = GarlandPresetOff;
        }
    }
    s.activePresetIndex = -1;
    [s save];
    [self syncFromSettings];
}

- (void)catSettingsChanged:(id)sender {
    SnowSettings *s = [SnowSettings shared];
    s.showCat = (_catEnableCheck.state == NSControlStateValueOn);
    s.catCoat = CatCoatBengal;
    s.catHat = (CatHat)_catHatPopup.indexOfSelectedItem;
    NSInteger scarfSel = _catScarfPopup.indexOfSelectedItem;
    s.catScarf = (scarfSel == 0) ? CatScarfNone : (CatScarf)(scarfSel - 1);
    s.catBehavior = (CatBehavior)_catBehaviorControl.selectedSegment;
    [s save];
    [self syncFromSettings];
}

- (void)laserToggled:(id)sender {
    SnowSettings *s = [SnowSettings shared];
    s.catLaserActive = !s.catLaserActive;
    if (s.catLaserActive) {
        s.showCat = YES;
        if (s.catBehavior == CatBehaviorSleep) s.catBehavior = CatBehaviorAuto;
    }
    [self syncFromSettings];
}

- (void)customColorChanged:(NSColorWell *)sender {
    NSColor *c = [sender.color colorUsingColorSpace:[NSColorSpace sRGBColorSpace]];
    if (!c) return;
    SnowSettings *s = [SnowSettings shared];
    s.garlandCustomR = c.redComponent;
    s.garlandCustomG = c.greenComponent;
    s.garlandCustomB = c.blueComponent;
    s.garlandPalette = GarlandPaletteCustom;
    [_garlandPalettePopup selectItemAtIndex:GarlandPaletteCustom];
    [s save];
}

- (void)settingsChanged:(id)sender {
    SnowSettings *s = [SnowSettings shared];
    s.isEnabled = (_enabledSwitch.state == NSControlStateValueOn);
    if (sender != _enabledSwitch && sender != _pauseFSCheck && sender != _pauseLPCheck) {
        s.activePresetIndex = -1;
    }
    s.intensity = _intensitySlider.doubleValue;
    if (sender == _intensitySlider) {
        s.showSnow = (s.intensity > 0.5);
        _mainSnowCheck.state = s.showSnow ? NSControlStateValueOn : NSControlStateValueOff;
        _snowEnableCheck.state = s.showSnow ? NSControlStateValueOn : NSControlStateValueOff;
    }
    _tabContainer.alphaValue = s.isEnabled ? 1.0 : 0.45;
    _tabControl.alphaValue = s.isEnabled ? 1.0 : 0.55;
    _tabControl.enabled = s.isEnabled;
    [self setControlsEnabled:s.isEnabled inView:_tabContainer];
    _presetControl.selectedSegment = s.activePresetIndex;
    s.flakeSize = _sizeSlider.doubleValue;
    s.wind = _windSlider.doubleValue;
    s.maxDriftHeight = _driftSlider.doubleValue;
    s.accumulateOnWindows = (_winCheck.state == NSControlStateValueOn);
    s.accumulateOnBottom = (_bottomCheck.state == NSControlStateValueOn);
    s.cursorInteraction = (_cursorCheck.state == NSControlStateValueOn);
    s.showCornerFrost = (_frostCheck.state == NSControlStateValueOn);
    s.pauseInFullscreen = (_pauseFSCheck.state == NSControlStateValueOn);
    s.pauseOnLowPower = (_pauseLPCheck.state == NSControlStateValueOn);
    s.garlandPreset = (GarlandPreset)_garlandPresetControl.selectedSegment;
    if (s.garlandPreset != GarlandPresetOff) {
        _lastActiveGarlandPreset = s.garlandPreset;
    }
    _mainLightsCheck.state = (s.garlandPreset != GarlandPresetOff) ? NSControlStateValueOn : NSControlStateValueOff;
    s.garlandPattern = (GarlandPattern)_garlandPatternPopup.indexOfSelectedItem;
    s.garlandPalette = (GarlandPalette)_garlandPalettePopup.indexOfSelectedItem;
    s.garlandSpeed = _speedSlider.doubleValue;
    s.garlandBrightness = _brightnessSlider.doubleValue;
    s.garlandBulbSize = _bulbSizeSlider.doubleValue;
    s.garlandSag = _sagSlider.doubleValue;
    [s save];
    [[WinterAudioEngine shared] applySettings:s];
    [self updateValueLabels];
}

- (void)loginToggled:(NSButton *)sender {
    if (@available(macOS 13.0, *)) {
        NSError *err = nil;
        if (sender.state == NSControlStateValueOn) {
            [[SMAppService mainAppService] registerAndReturnError:&err];
        } else {
            [[SMAppService mainAppService] unregisterAndReturnError:&err];
        }
        if (err) {
            sender.state = ([SMAppService mainAppService].status == SMAppServiceStatusEnabled)
                ? NSControlStateValueOn : NSControlStateValueOff;
        }
    }
}

- (void)clearSnowClicked:(id)sender { if (self.onClearSnow) self.onClearSnow(); }
- (void)removeAllClicked:(id)sender { if (self.onRemoveAll) self.onRemoveAll(); }
- (void)randomClicked:(id)sender { if (self.onRandomSurprise) self.onRandomSurprise(); }
- (void)resetClicked:(id)sender {
    if (self.onResetDefaults) self.onResetDefaults();
    [self syncFromSettings];
}
- (void)plowClicked:(id)sender { if (self.onLaunchPlows) self.onLaunchPlows(); }
- (void)snowmanClicked:(id)sender { if (self.onSculptSnowman) self.onSculptSnowman(); }
- (void)hangGarlandClicked:(id)sender { if (self.onHangGarland) self.onHangGarland(); }
- (void)clearCustomGarlandsClicked:(id)sender { if (self.onClearCustomGarlands) self.onClearCustomGarlands(); }
- (void)snowballClicked:(id)sender { if (self.onSnowballFight) self.onSnowballFight(); }
- (void)ticTacToeClicked:(id)sender { if (self.onTicTacToe) self.onTicTacToe(); }
- (void)winterMemoryClicked:(id)sender { if (self.onWinterMemory) self.onWinterMemory(); }
- (void)catchFishClicked:(id)sender { if (self.onCatchFish) self.onCatchFish(); }
- (void)snowballBreakerClicked:(id)sender { if (self.onSnowballBreaker) self.onSnowballBreaker(); }
- (void)dropTreatClicked:(id)sender { if (self.onDropTreat) self.onDropTreat(); }
- (void)tornadoClicked:(id)sender { if (self.onSnowTornado) self.onSnowTornado(); }
- (void)explosionClicked:(id)sender { if (self.onSnowExplosion) self.onSnowExplosion(); }
- (void)patrickClicked:(id)sender { if (self.onSummonPatrick) self.onSummonPatrick(); }
- (void)collabPatrickSquidClicked:(id)sender {
    if (self.onCollabPatrickSquidward) self.onCollabPatrickSquidward();
    [self syncFromSettings];
}
- (void)squidwardToggled:(NSButton *)sender {
    SnowSettings *s = [SnowSettings shared];
    s.showSquidward = (sender.state == NSControlStateValueOn);
    [s save];
}
- (void)quitClicked:(id)sender { if (self.onQuit) self.onQuit(); }

@end
