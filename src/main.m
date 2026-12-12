#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#import "SnowSettings.h"
#import "WindowTracker.h"
#import "SnowPhysics.h"
#import "WinterScene.h"
#import "SnowOverlayView.h"
#import "PopoverViewController.h"
#import "WinterAudioEngine.h"

@interface OverlayWindow : NSWindow
@property (nonatomic, assign) BOOL allowKeyForSculpt;
@end

@implementation OverlayWindow
- (BOOL)canBecomeKeyWindow { return self.allowKeyForSculpt; }
@end

@interface ScreenOverlay : NSObject
@property (nonatomic, strong) NSScreen *screen;
@property (nonatomic, strong) OverlayWindow *window;
@property (nonatomic, strong) SnowOverlayView *view;
@property (nonatomic, strong) SnowPhysics *physics;
@property (nonatomic, strong) WinterScene *scene;
@property (nonatomic, strong) WindowTracker *tracker;
@property (nonatomic, strong) NSArray<TrackedWindow *> *lastTracked;
- (instancetype)initWithScreen:(NSScreen *)screen isPrimary:(BOOL)isPrimary;
- (void)setInteractionMode:(OverlayInteractionMode)mode;
- (void)close;
@end

@implementation ScreenOverlay

- (instancetype)initWithScreen:(NSScreen *)screen isPrimary:(BOOL)isPrimary {
    self = [super init];
    if (self) {
        _screen = screen;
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
        _window.ignoresMouseEvents = YES;
        _window.allowKeyForSculpt = NO;
        _window.level = NSStatusWindowLevel - 1;
        _window.collectionBehavior = (NSWindowCollectionBehaviorCanJoinAllSpaces |
                                      NSWindowCollectionBehaviorStationary |
                                      NSWindowCollectionBehaviorIgnoresCycle |
                                      NSWindowCollectionBehaviorFullScreenAuxiliary);
        _window.contentView = _view;
        [_window setFrame:screen.frame display:YES];
        [_window orderFrontRegardless];
    }
    return self;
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
    [_window close];
}

@end

@interface AppDelegate : NSObject <NSApplicationDelegate>
@end

@implementation AppDelegate {
    NSStatusItem *_statusItem;
    NSPopover *_popover;
    NSMutableArray<ScreenOverlay *> *_overlays;
    NSTimer *_timer;
    CFTimeInterval _lastFrameTime;
    NSInteger _frameCount;
    OverlayInteractionMode _currentMode;
    id _globalClickMonitor;
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    _overlays = [NSMutableArray array];
    [self setupStatusBar];
    [self rebuildOverlays];
    [[WinterAudioEngine shared] applySettings:[SnowSettings shared]];

    __weak typeof(self) weakSelf = self;
    _globalClickMonitor = [NSEvent addGlobalMonitorForEventsMatchingMask:NSEventMaskLeftMouseDown
                                                                 handler:^(NSEvent *event) {
        [weakSelf handleGlobalMouseClick];
    }];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(screensChanged:)
                                                 name:NSApplicationDidChangeScreenParametersNotification
                                               object:nil];

    _lastFrameTime = CACurrentMediaTime();
    _timer = [NSTimer timerWithTimeInterval:(1.0 / 60.0)
                                     target:self
                                   selector:@selector(tick:)
                                   userInfo:nil
                                    repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:_timer forMode:NSRunLoopCommonModes];
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    if (_globalClickMonitor) {
        [NSEvent removeMonitor:_globalClickMonitor];
        _globalClickMonitor = nil;
    }
    [_timer invalidate];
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
    vc.onShakeAll = ^{
        [weakSelf shakeAll];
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
}

- (void)togglePopover:(id)sender {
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
    _currentMode = mode;
    [NSApp activateIgnoringOtherApps:YES];
    for (ScreenOverlay *ov in _overlays) {
        if (mode == OverlayModeSnowballFight) {
            [ov.scene resetSnowballGame];
        }
        [ov setInteractionMode:mode];
    }
}

- (void)exitInteractionMode {
    _currentMode = OverlayModeNone;
    for (ScreenOverlay *ov in _overlays) {
        [ov.scene cancelIncompleteSculpt];
        [ov.scene cancelGarlandPreview];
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
    for (ScreenOverlay *ov in _overlays) {
        [ov.window setFrame:ov.screen.frame display:YES];
        [ov.window orderFrontRegardless];
    }
}

- (void)handleGlobalMouseClick {
    if (_currentMode != OverlayModeNone) return;
    NSScreen *primary = [NSScreen screens].firstObject;
    CGFloat primaryHeight = primary ? NSHeight(primary.frame) : 0.0;
    NSPoint mouseCocoa = [NSEvent mouseLocation];
    CGFloat mouseQuartzX = mouseCocoa.x;
    CGFloat mouseQuartzY = primaryHeight - mouseCocoa.y;
    SnowSettings *s = [SnowSettings shared];

    for (ScreenOverlay *ov in _overlays) {
        CGFloat screenQuartzLeft = NSMinX(ov.screen.frame);
        CGFloat screenQuartzTop = primaryHeight - NSMaxY(ov.screen.frame);
        CGPoint localPt = CGPointMake(mouseQuartzX - screenQuartzLeft, mouseQuartzY - screenQuartzTop);
        if (CGRectContainsPoint(CGRectMake(0, 0, ov.screen.frame.size.width, ov.screen.frame.size.height), localPt)) {
            [ov.scene handlePassiveClickAt:localPt physics:ov.physics settings:s];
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
    [s applyPreset:0]; // Pure Only Snow — clean start!
    s.garlandSag = 1.25;
    s.catLaserActive = NO;
    s.showSquidward = NO;
    s.catBehavior = CatBehaviorAuto;
    s.audioMode = AudioModeOff;
    [s save];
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
        [ov.scene.windowIcicles removeAllObjects];
        [ov.scene.fallingShards removeAllObjects];
        [ov.scene resetSnowballGame];
    }
}

- (void)screensChanged:(NSNotification *)note {
    [self rebuildOverlays];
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
            BOOL completed = [strongOv.scene finishRollingSnowballAt:pt physics:strongOv.physics];
            if (completed) {
                [weakSelf exitInteractionMode];
            }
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

- (void)tick:(NSTimer *)timer {
    CFTimeInterval now = CACurrentMediaTime();
    CGFloat dt = (CGFloat)(now - _lastFrameTime);
    _lastFrameTime = now;
    _frameCount++;

    NSScreen *primary = [NSScreen screens].firstObject;
    CGFloat primaryHeight = primary ? NSHeight(primary.frame) : 0.0;
    NSPoint mouseCocoa = [NSEvent mouseLocation];
    CGFloat mouseQuartzX = mouseCocoa.x;
    CGFloat mouseQuartzY = primaryHeight - mouseCocoa.y;

    SnowSettings *settings = [SnowSettings shared];
    if (!settings.isEnabled) {
        if (_currentMode != OverlayModeNone) {
            [self exitInteractionMode];
        }
        for (ScreenOverlay *ov in _overlays) {
            if (ov.window.isVisible) {
                [ov.window orderOut:nil];
            }
        }
        return;
    }

    // Ensure overlays are visible when Master switch is ON
    for (ScreenOverlay *ov in _overlays) {
        if (!ov.window.isVisible) {
            [ov.window setFrame:ov.screen.frame display:YES];
            [ov.window orderFrontRegardless];
        }
    }

    // Poll WindowServer once every 3 frames (~20 Hz) and share across all screens!
    BOOL shouldPollWindows = ((_frameCount % 3) == 0);
    NSArray<NSDictionary *> *sharedWindowInfo = nil;
    if (shouldPollWindows) {
        CFArrayRef rawList = CGWindowListCopyWindowInfo(
            kCGWindowListOptionOnScreenOnly | kCGWindowListExcludeDesktopElements,
            kCGNullWindowID
        );
        if (rawList) {
            sharedWindowInfo = (__bridge_transfer NSArray<NSDictionary *> *)rawList;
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

        [ov.physics stepWithDeltaTime:dt mouseLocal:localMouse hasMouse:hasMouse settings:settings];
        [ov.scene stepWithDeltaTime:dt
                            physics:ov.physics
                            tracked:ov.lastTracked
                         mouseLocal:localMouse
                           hasMouse:hasMouse
                           settings:settings];
        ov.view.needsDisplay = YES;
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
