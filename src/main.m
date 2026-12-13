#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#import "SnowSettings.h"
#import "WindowTracker.h"
#import "SnowPhysics.h"
#import "WinterScene.h"
#import "SnowOverlayView.h"
#import "PopoverViewController.h"
#import "WinterAudioEngine.h"
#import "MiniGamesWindow.h"

@interface OverlayWindow : NSWindow
@property (nonatomic, assign) BOOL allowKeyForSculpt;
@end

@implementation OverlayWindow
- (BOOL)canBecomeKeyWindow { return self.allowKeyForSculpt; }
@end

@interface ScreenOverlay : NSObject
@property (nonatomic, strong) NSScreen *screen;
@property (nonatomic, assign) BOOL isPrimary;
@property (nonatomic, strong) OverlayWindow *window;
@property (nonatomic, strong) SnowOverlayView *view;
@property (nonatomic, strong) SnowPhysics *physics;
@property (nonatomic, strong) WinterScene *scene;
@property (nonatomic, strong) WindowTracker *tracker;
@property (nonatomic, strong) NSArray<TrackedWindow *> *lastTracked;
@property (nonatomic, assign) CFTimeInterval pendingDt;
@property (nonatomic, assign) NSInteger passiveCounter;
- (instancetype)initWithScreen:(NSScreen *)screen isPrimary:(BOOL)isPrimary;
- (void)setInteractionMode:(OverlayInteractionMode)mode;
- (void)close;
@end

@implementation ScreenOverlay

- (instancetype)initWithScreen:(NSScreen *)screen isPrimary:(BOOL)isPrimary {
    self = [super init];
    if (self) {
        _screen = screen;
        _isPrimary = isPrimary;
        _tracker = [[WindowTracker alloc] init];
        _physics = [[SnowPhysics alloc] initWithBounds:screen.frame.size];
        _scene = [[WinterScene alloc] initWithBounds:screen.frame.size isPrimary:isPrimary];
        _scene.menuBarHeight = MAX(24.0, NSMaxY(screen.frame) - NSMaxY(screen.visibleFrame));
        _lastTracked = @[];
        _view = [[SnowOverlayView alloc] initWithFrame:NSMakeRect(0, 0, screen.frame.size.width, screen.frame.size.height)
                                               physics:_physics
                                                 scene:_scene];

        _window = [[OverlayWindow alloc] initWithContentRect:screen.frame
                                                   styleMask:NSWindowStyleMaskBorderless
                                                     backing:NSBackingStoreBuffered
                                                       defer:NO];
        _window.backgroundColor = [NSColor clearColor];
        _window.opaque = NO;
        _window.hasShadow = NO;
        _window.releasedWhenClosed = NO;
        _window.ignoresMouseEvents = YES;
        _window.allowKeyForSculpt = NO;
        _window.level = NSStatusWindowLevel - 1;
        _window.collectionBehavior = [self collectionBehaviorForPauseInFullscreen:[SnowSettings shared].pauseInFullscreen];
        _window.contentView = _view;
        [_window setFrame:screen.frame display:YES];
        [_window orderFrontRegardless];
    }
    return self;
}

- (NSWindowCollectionBehavior)collectionBehaviorForPauseInFullscreen:(BOOL)pauseInFS {
    NSWindowCollectionBehavior b = (NSWindowCollectionBehaviorCanJoinAllSpaces |
                                    NSWindowCollectionBehaviorStationary |
                                    NSWindowCollectionBehaviorIgnoresCycle);
    if (!pauseInFS) {
        b |= NSWindowCollectionBehaviorFullScreenAuxiliary;
    }
    return b;
}

- (void)applyFullscreenBehavior:(BOOL)pauseInFS {
    NSWindowCollectionBehavior desired = [self collectionBehaviorForPauseInFullscreen:pauseInFS];
    if (_window.collectionBehavior != desired) {
        _window.collectionBehavior = desired;
    }
}

- (void)setInteractionMode:(OverlayInteractionMode)mode {
    BOOL interactive = (mode != OverlayModeNone);
    _view.interactionMode = mode;
    _window.ignoresMouseEvents = !interactive;
    _window.allowKeyForSculpt = interactive;
    if (interactive) {
        [_window makeKeyAndOrderFront:nil];
        [_window makeFirstResponder:_view];
    }
}

- (void)close {
    [_window orderOut:nil];
    _window.contentView = nil;
    [_window close];
}

@end

@interface AppDelegate : NSObject <NSApplicationDelegate>
@end

@implementation AppDelegate {
    NSStatusItem *_statusItem;
    NSPopover *_popover;
    NSMutableArray<ScreenOverlay *> *_overlays;
    NSTimer *_fallbackTimer;
    id _displayLink; // CADisplayLink on macOS 14+ (vsync-locked, zero ProMotion jitter!)
    CFTimeInterval _lastFrameTime;
    NSInteger _frameCount;
    OverlayInteractionMode _currentMode;
    id _globalClickMonitor;
    BOOL _lowPowerActive;
    BOOL _fullscreenDetected;
    BOOL _wasAutoPaused;
    BOOL _overlaysPausedOut;
    NSInteger _displayLinkTicks;
    NSString *_lastStatusTooltip;
}

- (void)startFallbackTimer {
    if (_displayLink) {
        if (@available(macOS 14.0, *)) {
            [(CADisplayLink *)_displayLink invalidate];
        }
        _displayLink = nil;
    }
    if (_fallbackTimer) return;
    _fallbackTimer = [NSTimer timerWithTimeInterval:(1.0 / 60.0)
                                             target:self
                                           selector:@selector(timerTick:)
                                           userInfo:nil
                                            repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:_fallbackTimer forMode:NSRunLoopCommonModes];
}

- (void)startFrameLoop {
    [self stopFrameLoop];
    _lastFrameTime = CACurrentMediaTime();
    _displayLinkTicks = 0;

    if (@available(macOS 14.0, *)) {
        NSScreen *primary = [NSScreen screens].firstObject;
        CADisplayLink *link = primary
            ? [primary displayLinkWithTarget:self selector:@selector(displayLinkTick:)]
            : nil;
        if (link) {
            link.preferredFrameRateRange = CAFrameRateRangeMake(30.0f, 60.0f, 60.0f);
            [link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
            _displayLink = link;

            // Watchdog: if CADisplayLink fails to deliver ticks for an LSUIElement app on a newer macOS
            // (e.g. macOS 27 / Golden Gate), automatically fall back to universal NSTimer!
            __weak typeof(self) weakSelf = self;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                AppDelegate *s = weakSelf;
                if (!s || !s->_displayLink) return;
                if (s->_displayLinkTicks < 3) {
                    NSLog(@"[Solstice] CADisplayLink did not tick — falling back to NSTimer.");
                    [s startFallbackTimer];
                }
            });
            return;
        }
    }

    [self startFallbackTimer];
}

- (void)stopFrameLoop {
    if (_displayLink) {
        if (@available(macOS 14.0, *)) {
            [(CADisplayLink *)_displayLink invalidate];
        }
        _displayLink = nil;
    }
    if (_fallbackTimer) {
        [_fallbackTimer invalidate];
        _fallbackTimer = nil;
    }
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    _overlays = [NSMutableArray array];
    [self setupStatusBar];
    [self rebuildOverlays];
    [[WinterAudioEngine shared] applySettings:[SnowSettings shared]];

    __weak typeof(self) weakSelf = self;
    NSEventMask mouseMask = (NSEventMaskLeftMouseDown | NSEventMaskLeftMouseDragged | NSEventMaskLeftMouseUp);
    _globalClickMonitor = [NSEvent addGlobalMonitorForEventsMatchingMask:mouseMask
                                                                 handler:^(NSEvent *event) {
        [weakSelf handleGlobalMouseEvent:event];
    }];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(screensChanged:)
                                                 name:NSApplicationDidChangeScreenParametersNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(powerStateChanged:)
                                                 name:NSProcessInfoPowerStateDidChangeNotification
                                               object:nil];
    _lowPowerActive = [NSProcessInfo processInfo].lowPowerModeEnabled;
    [self updateStatusIconActive:[SnowSettings shared].isEnabled reason:nil];

    // Friendly one-time discoverability hint from the desktop cat on first launch!
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    if (![d boolForKey:@"solstice_seen_cat_tip"]) {
        [d setBool:YES forKey:@"solstice_seen_cat_tip"];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            for (ScreenOverlay *ov in self->_overlays) {
                if (ov.scene.isPrimaryScreen && [SnowSettings shared].showCat) {
                    [ov.scene catReactWithBubble:@"Pet or drag me! 🐾" happy:YES];
                }
            }
        });
    }

    [self startFrameLoop];
}

- (void)powerStateChanged:(NSNotification *)note {
    BOOL lp = [NSProcessInfo processInfo].lowPowerModeEnabled;
    dispatch_async(dispatch_get_main_queue(), ^{
        self->_lowPowerActive = lp;
    });
}

- (void)updateStatusIconActive:(BOOL)active reason:(NSString *)reason {
    NSStatusBarButton *btn = _statusItem.button;
    if (!btn) return;
    btn.appearsDisabled = !active;
    NSString *tip = active
        ? @"Solstice — Left-click for menu, Right-click to Pause"
        : (reason ? [NSString stringWithFormat:@"Solstice (Paused: %@) — Right-click to toggle", reason]
                  : @"Solstice (Paused) — Right-click to Resume");
    if (![_lastStatusTooltip isEqualToString:tip]) {
        _lastStatusTooltip = tip;
        btn.toolTip = tip;
    }
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    if (_globalClickMonitor) {
        [NSEvent removeMonitor:_globalClickMonitor];
        _globalClickMonitor = nil;
    }
    [self stopFrameLoop];
    [[WinterAudioEngine shared] stop];
    for (ScreenOverlay *ov in _overlays) {
        [ov close];
    }
}

- (void)setupStatusBar {
    _statusItem = [[NSStatusBar systemStatusBar] statusItemWithLength:NSSquareStatusItemLength];
    if (@available(macOS 11.0, *)) {
        _statusItem.button.image = [NSImage imageWithSystemSymbolName:@"snowflake"
                                             accessibilityDescription:@"Solstice"];
    } else {
        _statusItem.button.title = @"❄️";
    }
    _statusItem.button.target = self;
    _statusItem.button.action = @selector(togglePopover:);
    [_statusItem.button sendActionOn:(NSEventMaskLeftMouseUp | NSEventMaskRightMouseUp)];

    PopoverViewController *vc = [[PopoverViewController alloc] init];
    __weak typeof(self) weakSelf = self;
    vc.onLaunchPlows = ^{
        [weakSelf launchPlows];
    };
    vc.onSculptSnowman = ^{
        [weakSelf enterMode:OverlayModeSculptSnowman];
    };
    vc.onSnowballFight = ^{
        [weakSelf enterMode:OverlayModeSnowballFight];
    };
    vc.onTicTacToe = ^{
        [weakSelf openMiniGame:MiniGameTicTacToe];
    };
    vc.onWinterMemory = ^{
        [weakSelf openMiniGame:MiniGameWinterMemory];
    };
    vc.onCatchFish = ^{
        [weakSelf openMiniGame:MiniGameCatchFish];
    };
    vc.onSnowballBreaker = ^{
        [weakSelf openMiniGame:MiniGameSnowballBreaker];
    };
    vc.onHangGarland = ^{
        [weakSelf enterMode:OverlayModeHangGarland];
    };
    vc.onClearCustomGarlands = ^{
        [weakSelf clearCustomGarlands];
    };
    vc.onDropTreat = ^{
        [weakSelf dropCatTreat];
    };
    vc.onSnowTornado = ^{
        [weakSelf launchSnowTornado];
    };
    vc.onSnowExplosion = ^{
        [weakSelf launchSnowExplosion];
    };
    vc.onSummonPatrick = ^{
        [weakSelf summonPatrick];
    };
    vc.onCollabPatrickSquidward = ^{
        [weakSelf collabPatrickOnSquidward];
    };
    vc.onPresetApplied = ^{
        [weakSelf refreshOverlayOrder];
    };
    vc.onRandomSurprise = ^{
        [weakSelf triggerRandomSurprise];
    };
    vc.onResetDefaults = ^{
        [weakSelf resetAllDefaults];
    };
    vc.onClearSnow = ^{
        [weakSelf clearSnowOnly];
    };
    vc.onRemoveAll = ^{
        [weakSelf clearAll];
    };
    vc.onQuit = ^{
        [NSApp terminate:nil];
    };

    _popover = [[NSPopover alloc] init];
    _popover.behavior = NSPopoverBehaviorTransient;
    _popover.contentViewController = vc;

    MiniGamesWindowController *mg = [MiniGamesWindowController shared];
    __weak PopoverViewController *weakVC = vc;
    mg.onCatReaction = ^(NSString *bubbleText, BOOL happy) {
        AppDelegate *strongSelf = weakSelf;
        if (!strongSelf) return;
        for (ScreenOverlay *ov in strongSelf->_overlays) {
            if (ov.scene.isPrimaryScreen) {
                [ov.scene catReactWithBubble:bubbleText happy:happy];
            }
        }
    };
    mg.onScoresUpdated = ^{
        [weakVC refreshGameScores];
    };
}

- (void)openMiniGame:(MiniGameKind)kind {
    if (_popover.isShown) [_popover performClose:nil];
    if (_currentMode != OverlayModeNone) [self exitInteractionMode];
    [[MiniGamesWindowController shared] showGame:kind];
}

- (void)togglePopover:(id)sender {
    NSEvent *ev = [NSApp currentEvent];
    BOOL quickPauseToggle = (ev.type == NSEventTypeRightMouseUp) ||
                            ((ev.modifierFlags & NSEventModifierFlagOption) != 0);
    if (quickPauseToggle) {
        if (_popover.isShown) [_popover performClose:sender];
        if (_currentMode != OverlayModeNone) [self exitInteractionMode];
        SnowSettings *s = [SnowSettings shared];
        s.isEnabled = !s.isEnabled;
        [s save];
        [[WinterAudioEngine shared] applySettings:s];
        [self updateStatusIconActive:s.isEnabled reason:nil];
        return;
    }
    if (_currentMode != OverlayModeNone) {
        [self exitInteractionMode];
    }
    NSStatusBarButton *btn = _statusItem.button;
    if (!btn) return;
    if (_popover.isShown) {
        [_popover performClose:sender];
    } else {
        [_popover showRelativeToRect:btn.bounds ofView:btn preferredEdge:NSRectEdgeMinY];
        [NSApp activateIgnoringOtherApps:YES];
    }
}

- (void)launchPlows {
    if (_popover.isShown) [_popover performClose:nil];
    for (ScreenOverlay *ov in _overlays) {
        [ov.scene launchPlowsWithPhysics:ov.physics];
    }
}

- (void)enterMode:(OverlayInteractionMode)mode {
    if (_popover.isShown) [_popover performClose:nil];
    [[MiniGamesWindowController shared] closePanel];
    _currentMode = mode;
    if (mode == OverlayModeCatchFish) {
        SnowSettings *s = [SnowSettings shared];
        s.isEnabled = YES;
        s.showCat = YES;
        [s save];
    }
    [NSApp activateIgnoringOtherApps:YES];
    for (ScreenOverlay *ov in _overlays) {
        if (mode == OverlayModeSnowballFight) {
            [ov.scene resetSnowballGame];
        } else if (mode == OverlayModeCatchFish) {
            [ov.scene startCatchFishGame];
        }
        [ov setInteractionMode:mode];
    }
}

- (void)exitInteractionMode {
    _currentMode = OverlayModeNone;
    for (ScreenOverlay *ov in _overlays) {
        [ov.scene cancelIncompleteSculpt];
        [ov.scene cancelGarlandPreview];
        [ov.scene stopCatchFishGame];
        [ov setInteractionMode:OverlayModeNone];
    }
}

- (void)shakeAll {
    for (ScreenOverlay *ov in _overlays) {
        [ov.physics shakeAllSnow];
        [ov.scene clearSnowmenWithPhysics:ov.physics burst:YES];
    }
}

- (void)clearSnowOnly {
    for (ScreenOverlay *ov in _overlays) {
        [ov.physics clearAllSnow];
    }
}

- (void)clearCustomGarlands {
    for (ScreenOverlay *ov in _overlays) {
        [ov.scene clearCustomGarlands];
        [ov.view invalidateStaticLayer];
    }
}

- (void)dropCatTreat {
    for (ScreenOverlay *ov in _overlays) {
        [ov.scene dropCatTreatWithPhysics:ov.physics];
    }
}

- (void)launchSnowTornado {
    if (_popover.isShown) [_popover performClose:nil];
    for (ScreenOverlay *ov in _overlays) {
        [ov.scene triggerSnowTornado];
    }
}

- (void)launchSnowExplosion {
    if (_popover.isShown) [_popover performClose:nil];
    SnowSettings *s = [SnowSettings shared];
    for (ScreenOverlay *ov in _overlays) {
        [ov.scene triggerSnowExplosionWithPhysics:ov.physics settings:s];
    }
}

- (void)summonPatrick {
    if (_popover.isShown) [_popover performClose:nil];
    for (ScreenOverlay *ov in _overlays) {
        if (ov.scene.isPrimaryScreen) [ov.scene summonPatrickWithPhysics:ov.physics];
    }
}

- (void)collabPatrickOnSquidward {
    if (_popover.isShown) [_popover performClose:nil];
    SnowSettings *s = [SnowSettings shared];
    for (ScreenOverlay *ov in _overlays) {
        if (ov.scene.isPrimaryScreen) [ov.scene collabPatrickOnSquidwardWithPhysics:ov.physics settings:s];
    }
}

- (void)refreshOverlayOrder {
    SnowSettings *s = [SnowSettings shared];
    for (ScreenOverlay *ov in _overlays) {
        if (!s.showSnow || (s.intensity <= 0.5 && !s.accumulateOnWindows && !s.accumulateOnBottom)) {
            [ov.physics clearAllSnow];
        }
        [ov.window setFrame:ov.screen.frame display:YES];
        [ov.window orderFrontRegardless];
        [ov.view invalidateStaticLayer];
    }
}

- (void)handleGlobalMouseEvent:(NSEvent *)event {
    if (_currentMode != OverlayModeNone) return;
    NSScreen *primary = [NSScreen screens].firstObject;
    CGFloat primaryHeight = primary ? NSHeight(primary.frame) : 0.0;
    NSPoint mouseCocoa = [NSEvent mouseLocation];
    CGFloat mouseQuartzX = mouseCocoa.x;
    CGFloat mouseQuartzY = primaryHeight - mouseCocoa.y;
    SnowSettings *s = [SnowSettings shared];

    if (event.type == NSEventTypeLeftMouseUp) {
        for (ScreenOverlay *ov in _overlays) {
            [ov.scene endCatCarryWithPhysics:ov.physics settings:s];
        }
        return;
    }

    for (ScreenOverlay *ov in _overlays) {
        CGFloat screenQuartzLeft = NSMinX(ov.screen.frame);
        CGFloat screenQuartzTop = primaryHeight - NSMaxY(ov.screen.frame);
        CGPoint localPt = CGPointMake(mouseQuartzX - screenQuartzLeft, mouseQuartzY - screenQuartzTop);
        BOOL inside = CGRectContainsPoint(CGRectMake(0, 0, ov.screen.frame.size.width, ov.screen.frame.size.height), localPt);
        if (event.type == NSEventTypeLeftMouseDown) {
            if (inside) {
                [ov.scene tryBeginCatGrabAt:localPt settings:s];
            }
        } else if (event.type == NSEventTypeLeftMouseDragged) {
            if ([ov.scene isHoldingOrGrabbingCat]) {
                [ov.scene updateCatCarryTo:localPt];
            }
        }
    }
}

- (void)triggerRandomSurprise {
    SnowSettings *s = [SnowSettings shared];
    for (ScreenOverlay *ov in _overlays) {
        if (ov.scene.isPrimaryScreen) {
            [ov.scene triggerRandomSurpriseWithPhysics:ov.physics settings:s];
        }
    }
}

- (void)resetAllDefaults {
    SnowSettings *s = [SnowSettings shared];
    [s resetToCleanSnow];
    [[WinterAudioEngine shared] applySettings:s];

    for (ScreenOverlay *ov in _overlays) {
        [ov.scene resetSceneWithPhysics:ov.physics];
    }
    [self refreshOverlayOrder];
}

- (void)clearAll {
    for (ScreenOverlay *ov in _overlays) {
        [ov.physics clearAllSnow];
        [ov.scene clearSnowmenWithPhysics:ov.physics burst:NO];
        [ov.scene clearCustomGarlands];
        [ov.scene.plows removeAllObjects];
        [ov.scene resetSnowballGame];
        [ov.view invalidateStaticLayer];
    }
}

- (void)screensChanged:(NSNotification *)note {
    // Ignore HDR headroom / color-profile notifications when screen count & frames didn't change
    // (preserves snowdrifts, snowmen & cat and avoids unnecessary window teardown!).
    NSArray<NSScreen *> *screens = [NSScreen screens];
    BOOL geometryChanged = (screens.count != _overlays.count);
    if (!geometryChanged) {
        for (NSUInteger i = 0; i < screens.count; i++) {
            if (!NSEqualRects(screens[i].frame, _overlays[i].screen.frame)) {
                geometryChanged = YES;
                break;
            }
        }
    }
    if (!geometryChanged) return;

    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        AppDelegate *s = weakSelf;
        if (!s) return;
        [s rebuildOverlays];
        [s startFrameLoop];
    });
}

- (void)rebuildOverlays {
    for (ScreenOverlay *ov in _overlays) {
        [ov close];
    }
    [_overlays removeAllObjects];
    NSArray<NSScreen *> *screens = [NSScreen screens];
    __weak typeof(self) weakSelf = self;
    for (NSUInteger i = 0; i < screens.count; i++) {
        ScreenOverlay *ov = [[ScreenOverlay alloc] initWithScreen:screens[i] isPrimary:(i == 0)];
        __weak ScreenOverlay *weakOv = ov;
        ov.view.onRollBegin = ^(CGPoint pt) {
            ScreenOverlay *strongOv = weakOv;
            if (strongOv) [strongOv.scene beginRollingSnowballAt:pt physics:strongOv.physics];
        };
        ov.view.onRollMove = ^(CGPoint pt) {
            ScreenOverlay *strongOv = weakOv;
            if (strongOv) [strongOv.scene continueRollingSnowballTo:pt physics:strongOv.physics];
        };
        ov.view.onRollEnd = ^(CGPoint pt) {
            ScreenOverlay *strongOv = weakOv;
            if (!strongOv) return;
            [strongOv.scene finishRollingSnowballAt:pt physics:strongOv.physics];
        };
        ov.view.onThrowSnowball = ^(CGPoint pt) {
            ScreenOverlay *strongOv = weakOv;
            if (strongOv) [strongOv.scene throwSnowballTo:pt];
        };
        ov.view.onGarlandBegin = ^(CGPoint pt) {
            ScreenOverlay *strongOv = weakOv;
            if (strongOv) [strongOv.scene beginGarlandAt:pt];
        };
        ov.view.onGarlandMove = ^(CGPoint pt) {
            ScreenOverlay *strongOv = weakOv;
            if (strongOv) [strongOv.scene updateGarlandPreviewTo:pt];
        };
        ov.view.onGarlandEnd = ^(CGPoint pt) {
            ScreenOverlay *strongOv = weakOv;
            if (strongOv) [strongOv.scene finishGarlandAt:pt physics:strongOv.physics];
        };
        ov.view.onExitMode = ^{
            [weakSelf exitInteractionMode];
        };
        [_overlays addObject:ov];
    }
}

- (void)displayLinkTick:(id)link API_AVAILABLE(macos(14.0)) {
    _displayLinkTicks++;
    [self stepFrame];
}

- (void)timerTick:(NSTimer *)timer {
    [self stepFrame];
}

- (void)stepFrame {
    CFTimeInterval now = CACurrentMediaTime();
    CGFloat dt = (CGFloat)(now - _lastFrameTime);
    if (dt < 0.001) return;
    _lastFrameTime = now;
    _frameCount++;

    NSScreen *primary = [NSScreen screens].firstObject;
    CGFloat primaryHeight = primary ? NSHeight(primary.frame) : 0.0;
    NSPoint mouseCocoa = [NSEvent mouseLocation];
    CGFloat mouseQuartzX = mouseCocoa.x;
    CGFloat mouseQuartzY = primaryHeight - mouseCocoa.y;

    SnowSettings *settings = [SnowSettings shared];

    // Check fullscreen & Low Power Smart Pause (~every 20 frames for fullscreen to keep CPU tiny)
    BOOL shouldPollWindows = ((_frameCount % 3) == 0);
    NSArray<NSDictionary *> *sharedWindowInfo = nil;
    if (settings.isEnabled && (shouldPollWindows || (_frameCount % 20 == 0))) {
        CFArrayRef rawList = CGWindowListCopyWindowInfo(
            kCGWindowListOptionOnScreenOnly | kCGWindowListExcludeDesktopElements,
            kCGNullWindowID
        );
        if (rawList) {
            sharedWindowInfo = (__bridge_transfer NSArray<NSDictionary *> *)rawList;
        }
        if (settings.pauseInFullscreen && sharedWindowInfo && (_frameCount % 15 == 0)) {
            BOOL fsFound = NO;
            NSRunningApplication *frontApp = [NSWorkspace sharedWorkspace].frontmostApplication;
            pid_t myPID = [NSProcessInfo processInfo].processIdentifier;
            // ONLY consider a true visible foreground regular user app (never background system daemons,
            // WindowManager, Wallpaper extensions, Finder desktop, or Solstice itself!)
            if (frontApp &&
                frontApp.activationPolicy == NSApplicationActivationPolicyRegular &&
                frontApp.processIdentifier != myPID &&
                ![frontApp.bundleIdentifier isEqualToString:@"com.apple.finder"]) {
                pid_t frontPID = frontApp.processIdentifier;
                for (NSDictionary *info in sharedWindowInfo) {
                    NSInteger layer = [info[(__bridge NSString *)kCGWindowLayer] integerValue];
                    if (layer != 0) continue;
                    pid_t ownerPID = [info[(__bridge NSString *)kCGWindowOwnerPID] intValue];
                    if (ownerPID != frontPID) continue;
                    NSNumber *onscreen = info[(__bridge NSString *)kCGWindowIsOnscreen];
                    if (onscreen && !onscreen.boolValue) continue;
                    double alpha = [info[(__bridge NSString *)kCGWindowAlpha] doubleValue];
                    if (alpha < 0.5) continue;
                    CGRect wb = CGRectZero;
                    CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)info[(__bridge NSString *)kCGWindowBounds], &wb);
                    for (ScreenOverlay *ov in _overlays) {
                        CGFloat sLeft = NSMinX(ov.screen.frame);
                        CGFloat sTop = primaryHeight - NSMaxY(ov.screen.frame);
                        CGFloat sW = NSWidth(ov.screen.frame);
                        CGFloat sH = NSHeight(ov.screen.frame);
                        // Require native fullscreen space (no top menu bar inset on that screen)
                        // AND frontmost regular app window covering the entire display!
                        CGFloat menuInset = NSMaxY(ov.screen.frame) - NSMaxY(ov.screen.visibleFrame);
                        if (menuInset <= 2.0 &&
                            wb.origin.x <= sLeft + 2.0 && wb.origin.y <= sTop + 2.0 &&
                            wb.size.width >= sW - 2.0 && wb.size.height >= sH - 2.0) {
                            fsFound = YES;
                            break;
                        }
                    }
                    if (fsFound) break;
                }
            }
            _fullscreenDetected = fsFound;
        } else if (!settings.pauseInFullscreen) {
            _fullscreenDetected = NO;
        }
    }

    BOOL lowPowerPaused = (settings.pauseOnLowPower && _lowPowerActive);
    BOOL fullscreenPaused = (settings.pauseInFullscreen && _fullscreenDetected);
    BOOL autoPaused = settings.isEnabled && (lowPowerPaused || fullscreenPaused);

    if (!settings.isEnabled || autoPaused) {
        NSString *reason = !settings.isEnabled ? nil : (fullscreenPaused ? @"Fullscreen" : @"Low Power");
        [self updateStatusIconActive:NO reason:reason];
        if (!settings.isEnabled) {
            if (_currentMode != OverlayModeNone) [self exitInteractionMode];
            [[MiniGamesWindowController shared] closePanel];
        }
        if (autoPaused && !_wasAutoPaused) {
            _wasAutoPaused = YES;
            [[WinterAudioEngine shared] stop];
        }
        if (!_overlaysPausedOut) {
            _overlaysPausedOut = YES;
            for (ScreenOverlay *ov in _overlays) {
                [ov applyFullscreenBehavior:settings.pauseInFullscreen];
                if (ov.window.isVisible) {
                    NSWindow *win = ov.window;
                    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *ctx) {
                        ctx.duration = 0.20;
                        win.animator.alphaValue = 0.0;
                    } completionHandler:^{
                        if (self->_overlaysPausedOut) {
                            [win orderOut:nil];
                        }
                    }];
                }
            }
        }
        return;
    }

    if (_wasAutoPaused) {
        _wasAutoPaused = NO;
        [[WinterAudioEngine shared] applySettings:settings];
    }
    [self updateStatusIconActive:YES reason:nil];

    // Ensure overlays fade in smoothly when active (zero race with previous fade-out!)
    BOOL wakingFromPause = _overlaysPausedOut;
    _overlaysPausedOut = NO;
    for (ScreenOverlay *ov in _overlays) {
        [ov applyFullscreenBehavior:settings.pauseInFullscreen];
        if (!ov.window.isVisible || wakingFromPause) {
            [ov.window setFrame:ov.screen.frame display:YES];
            if (!ov.window.isVisible) {
                ov.window.alphaValue = 0.0;
                [ov.window orderFrontRegardless];
            }
            [ov.view invalidateStaticLayer];
            NSWindow *win = ov.window;
            [NSAnimationContext runAnimationGroup:^(NSAnimationContext *ctx) {
                ctx.duration = 0.22;
                win.animator.alphaValue = 1.0;
            } completionHandler:nil];
        }
    }

    for (ScreenOverlay *ov in _overlays) {
        NSScreen *screen = ov.screen;
        CGFloat screenQuartzLeft = NSMinX(screen.frame);
        CGFloat screenQuartzTop = primaryHeight - NSMaxY(screen.frame);

        if (shouldPollWindows && sharedWindowInfo) {
            NSMutableArray<NSNumber *> *disappeared = [NSMutableArray array];
            NSArray<TrackedWindow *> *tracked = [ov.tracker updateForScreen:screen
                                                        primaryScreenHeight:primaryHeight
                                                                   infoList:sharedWindowInfo
                                                                        now:now
                                                             disappearedIDs:disappeared];
            ov.lastTracked = tracked;
            [ov.physics updateWindows:tracked disappearedIDs:disappeared settings:settings];
        }

        CGPoint localMouse = CGPointMake(mouseQuartzX - screenQuartzLeft,
                                         mouseQuartzY - screenQuartzTop);
        CGRect expanded = CGRectInset(CGRectMake(0, 0, screen.frame.size.width, screen.frame.size.height), -50, -50);
        BOOL hasMouse = CGRectContainsPoint(expanded, localMouse);

        // Adaptive FPS for passive secondary/external monitors:
        // Runs at full 60 Hz whenever cursor/windows/clumps/plows/effects are active on that screen,
        // and smoothly steps at 30 Hz when passive (cuts external 2560x1440 load in half!).
        CGFloat stepDt = dt;
        if (!ov.isPrimary) {
            BOOL screenActive = (hasMouse ||
                                 ov.physics.clumpCount > 0 ||
                                 ov.physics.urgentStaticDirty ||
                                 ov.scene.hasActiveGarlandMotion ||
                                 ov.scene.plows.count > 0 ||
                                 ov.scene.tornado.active ||
                                 ov.scene.explosionProgress > 0.0 ||
                                 ov.scene.thrownBalls.count > 0 ||
                                 ov.scene.patricks.count > 0 ||
                                 ov.view.interactionMode != OverlayModeNone);
            if (!screenActive) {
                ov.pendingDt += dt;
                ov.passiveCounter++;
                if ((ov.passiveCounter & 1) != 0) {
                    continue;
                }
                stepDt = (CGFloat)ov.pendingDt;
                ov.pendingDt = 0.0;
            } else {
                stepDt = (CGFloat)(dt + ov.pendingDt);
                ov.pendingDt = 0.0;
                ov.passiveCounter = 0;
            }
        }

        [ov.physics stepWithDeltaTime:stepDt mouseLocal:localMouse hasMouse:hasMouse settings:settings];
        [ov.scene stepWithDeltaTime:stepDt
                            physics:ov.physics
                            tracked:ov.lastTracked
                         mouseLocal:localMouse
                           hasMouse:hasMouse
                           settings:settings];
        [ov.view renderFrameAtTime:now];
    }
}

@end

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        AppDelegate *delegate = [[AppDelegate alloc] init];
        app.delegate = delegate;
        [app run];
    }
    return 0;
}
