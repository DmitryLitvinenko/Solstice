#import <Cocoa/Cocoa.h>
#import <CoreGraphics/CoreGraphics.h>
#import <stdio.h>
#import "SnowSettings.h"
#import "WindowTracker.h"
#import "SnowPhysics.h"
#import "WinterScene.h"
#import "SnowOverlayView.h"

static int gTestsRun = 0;
static int gTestsFailed = 0;

#define ASSERT_TRUE(cond, msg, ...) do { \
    if (!(cond)) { \
        fprintf(stderr, "  FAIL [%s:%d]: " msg "\n", __func__, __LINE__, ##__VA_ARGS__); \
        gTestsFailed++; \
        return; \
    } \
} while (0)

#define RUN_TEST(fn) do { \
    int before = gTestsFailed; \
    gTestsRun++; \
    fn(); \
    if (gTestsFailed == before) { \
        printf("  PASS %s\n", #fn); \
    } \
} while (0)

static NSDictionary *makeWindowInfo(NSInteger winID, pid_t pid, NSInteger layer, CGRect quartzRect, NSString *ownerName) {
    CFDictionaryRef boundsDict = CGRectCreateDictionaryRepresentation(quartzRect);
    NSDictionary *info = @{
        (id)kCGWindowNumber: @(winID),
        (id)kCGWindowOwnerPID: @(pid),
        (id)kCGWindowLayer: @(layer),
        (id)kCGWindowAlpha: @(1.0),
        (id)kCGWindowIsOnscreen: @YES,
        (id)kCGWindowOwnerName: ownerName ?: @"TestApp",
        (id)kCGWindowBounds: (__bridge_transfer NSDictionary *)boundsDict
    };
    return info;
}

static SnowSettings *makeTestSettings(void) {
    SnowSettings *s = [[SnowSettings alloc] init];
    s.isEnabled = YES;
    s.showSnow = YES;
    s.intensity = 120.0;
    s.flakeSize = 1.2;
    s.wind = 0.0;
    s.maxDriftHeight = 40.0;
    s.accumulateOnWindows = YES;
    s.accumulateOnBottom = YES;
    s.cursorInteraction = NO;
    return s;
}

// -----------------------------------------------------------------------------
// 1. Disappearing Dock must be reported in disappearedIDs
// -----------------------------------------------------------------------------
static void testDockDisappearanceReportedInDisappearedIDs(void) {
    WindowTracker *tracker = [[WindowTracker alloc] init];
    CGRect screenFrame = CGRectMake(0, 0, 1440, 900);
    CGRect visibleWithDock = CGRectMake(0, 70, 1440, 805); // 25pt menu bar, 70pt bottom Dock
    CGRect visibleNoDock   = CGRectMake(0, 0,  1440, 875); // Dock auto-hidden!

    NSDictionary *dockInfo = makeWindowInfo(9001, 500, 20, CGRectMake(220, 830, 1000, 70), @"Dock");

    NSMutableArray<NSNumber *> *disappeared1 = [NSMutableArray array];
    NSArray<TrackedWindow *> *tracked1 = [tracker updateForScreenFrame:screenFrame
                                                          visibleFrame:visibleWithDock
                                                   primaryScreenHeight:900
                                                              infoList:@[dockInfo]
                                                                   now:1.0
                                                        disappearedIDs:disappeared1];

    BOOL foundDock = NO;
    for (TrackedWindow *tw in tracked1) {
        if (tw.windowID == kDockWindowID && tw.isDock) foundDock = YES;
    }
    ASSERT_TRUE(foundDock, "Dock should be tracked when bottomDockHeight > 8");

    // Now Dock hides!
    NSMutableArray<NSNumber *> *disappeared2 = [NSMutableArray array];
    NSArray<TrackedWindow *> *tracked2 = [tracker updateForScreenFrame:screenFrame
                                                          visibleFrame:visibleNoDock
                                                   primaryScreenHeight:900
                                                              infoList:@[]
                                                                   now:1.1
                                                        disappearedIDs:disappeared2];

    for (TrackedWindow *tw in tracked2) {
        ASSERT_TRUE(tw.windowID != kDockWindowID, "Dock must not be in tracked list after hiding");
    }
    ASSERT_TRUE([disappeared2 containsObject:@(kDockWindowID)],
                "kDockWindowID MUST be emitted in disappearedIDs when Dock hides (got: %s)",
                disappeared2.description.UTF8String);
}

// -----------------------------------------------------------------------------
// 2. Snow on Dock must NOT float in mid-air when Dock hides
// -----------------------------------------------------------------------------
static void testDockSnowShedsAndRemovesWhenDockHides(void) {
    WindowTracker *tracker = [[WindowTracker alloc] init];
    SnowPhysics *physics = [[SnowPhysics alloc] initWithBounds:CGSizeMake(1440, 900)];
    SnowSettings *settings = makeTestSettings();

    CGRect screenFrame = CGRectMake(0, 0, 1440, 900);
    CGRect visibleWithDock = CGRectMake(0, 70, 1440, 805);
    CGRect visibleNoDock   = CGRectMake(0, 0,  1440, 875);
    NSDictionary *dockInfo = makeWindowInfo(9001, 500, 20, CGRectMake(220, 830, 1000, 70), @"Dock");

    NSMutableArray<NSNumber *> *disappeared1 = [NSMutableArray array];
    NSArray<TrackedWindow *> *tracked1 = [tracker updateForScreenFrame:screenFrame
                                                          visibleFrame:visibleWithDock
                                                   primaryScreenHeight:900
                                                              infoList:@[dockInfo]
                                                                   now:1.0
                                                        disappearedIDs:disappeared1];
    [physics updateWindows:tracked1 disappearedIDs:disappeared1 settings:settings];

    SnowDrift *dockDrift = physics.windowDrifts[@(kDockWindowID)];
    ASSERT_TRUE(dockDrift != nil, "Dock drift should exist while Dock is visible");
    for (CGFloat x = 300; x < 900; x += 8.0) {
        [dockDrift addSnowAtScreenX:x amount:18.0 maxHeight:40.0];
    }
    ASSERT_TRUE([dockDrift maxCurrentHeight] > 5.0, "Dock drift should have accumulated snow");

    // Dock hides
    NSMutableArray<NSNumber *> *disappeared2 = [NSMutableArray array];
    NSArray<TrackedWindow *> *tracked2 = [tracker updateForScreenFrame:screenFrame
                                                          visibleFrame:visibleNoDock
                                                   primaryScreenHeight:900
                                                              infoList:@[]
                                                                   now:1.1
                                                        disappearedIDs:disappeared2];
    [physics updateWindows:tracked2 disappearedIDs:disappeared2 settings:settings];

    ASSERT_TRUE(physics.windowDrifts[@(kDockWindowID)] == nil,
                "Dock drift must be removed when Dock hides so snow never floats in mid-air");
    ASSERT_TRUE(![physics.orderedWindowIDs containsObject:@(kDockWindowID)],
                "orderedWindowIDs must not reference hidden Dock");
    ASSERT_TRUE(physics.clumpCount > 0,
                "Snow from hidden Dock should shed into falling clumps");
}

// -----------------------------------------------------------------------------
// 3. Defense-in-depth: SnowPhysics removes any orphaned drift not in tracked
// -----------------------------------------------------------------------------
static void testPhysicsRemovesOrphanDriftEvenWithoutDisappearedIDs(void) {
    SnowPhysics *physics = [[SnowPhysics alloc] initWithBounds:CGSizeMake(1440, 900)];
    SnowSettings *settings = makeTestSettings();

    HorizontalSpan span = { 200, 1000 };
    TrackedWindow *dockWin = [[TrackedWindow alloc] init];
    dockWin.windowID = kDockWindowID;
    dockWin.rect = CGRectMake(200, 830, 800, 70);
    dockWin.visibleTopSpans = @[ [NSValue valueWithBytes:&span objCType:@encode(HorizontalSpan)] ];
    dockWin.isDock = YES;

    [physics updateWindows:@[dockWin] disappearedIDs:@[] settings:settings];
    SnowDrift *dockDrift = physics.windowDrifts[@(kDockWindowID)];
    ASSERT_TRUE(dockDrift != nil, "Dock drift created");
    [dockDrift addSnowAtScreenX:500 amount:20.0 maxHeight:40.0];

    // Now update with empty tracked list AND empty disappearedIDs
    [physics updateWindows:@[] disappearedIDs:@[] settings:settings];

    ASSERT_TRUE(physics.windowDrifts[@(kDockWindowID)] == nil,
                "Orphaned drift missing from tracked MUST be removed even if disappearedIDs was empty");
}

// -----------------------------------------------------------------------------
// 4. Fullscreen Rule: snow falls, existing drifts clear, ZERO new accumulation
// -----------------------------------------------------------------------------
static void testFullscreenClearsDriftsAndPreventsAccumulationWhileSnowFalls(void) {
    SnowPhysics *physics = [[SnowPhysics alloc] initWithBounds:CGSizeMake(1440, 900)];
    SnowSettings *settings = makeTestSettings();

    // Populate a window drift and bottom drift first
    HorizontalSpan span = { 100, 900 };
    TrackedWindow *win = [[TrackedWindow alloc] init];
    win.windowID = 42;
    win.rect = CGRectMake(100, 300, 800, 400);
    win.visibleTopSpans = @[ [NSValue valueWithBytes:&span objCType:@encode(HorizontalSpan)] ];
    [physics updateWindows:@[win] disappearedIDs:@[] settings:settings];

    [physics.windowDrifts[@(42)] addSnowAtScreenX:400 amount:25.0 maxHeight:40.0];
    [physics.bottomDrift addSnowAtScreenX:700 amount:30.0 maxHeight:60.0];
    ASSERT_TRUE([physics.windowDrifts[@(42)] maxCurrentHeight] > 5.0, "Window drift populated");
    ASSERT_TRUE([physics.bottomDrift maxCurrentHeight] > 5.0, "Bottom drift populated");

    // Enter Fullscreen mode: ONLY falling snow, NO drifts!
    physics.fullscreenNoAccumulation = YES;

    ASSERT_TRUE(physics.windowDrifts.count == 0,
                "Entering fullscreen must immediately clear all windowDrifts (got %lu)", (unsigned long)physics.windowDrifts.count);
    ASSERT_TRUE(physics.orderedWindowIDs.count == 0,
                "Entering fullscreen must clear orderedWindowIDs");
    ASSERT_TRUE([physics.bottomDrift maxCurrentHeight] < 0.01,
                "Entering fullscreen must immediately clear bottomDrift (got %.2f)", [physics.bottomDrift maxCurrentHeight]);

    // Updating windows during fullscreen must NOT recreate drifts
    [physics updateWindows:@[win] disappearedIDs:@[] settings:settings];
    ASSERT_TRUE(physics.windowDrifts.count == 0,
                "updateWindows must not create drifts while fullscreenNoAccumulation is YES");

    // Step physics many frames so snowflakes fall across the entire screen & reach bottom
    for (int i = 0; i < 360; i++) {
        [physics stepWithDeltaTime:(1.0 / 30.0) mouseLocal:CGPointZero hasMouse:NO settings:settings];
    }

    ASSERT_TRUE(physics.flakeCount > 40,
                "Snowflakes must still be actively falling in fullscreen (got %ld)", (long)physics.flakeCount);
    ASSERT_TRUE(physics.windowDrifts.count == 0,
                "No window drifts may accumulate during fullscreen");
    ASSERT_TRUE([physics.bottomDrift maxCurrentHeight] < 0.01,
                "No bottom snowdrift may accumulate during fullscreen (got %.2f)", [physics.bottomDrift maxCurrentHeight]);

    // Snow explosion in fullscreen must also not leave drifts
    [physics triggerSnowExplosionWithSettings:settings];
    ASSERT_TRUE([physics.bottomDrift maxCurrentHeight] < 0.01,
                "Snow explosion must not pile drifts during fullscreen");

    // Exit Fullscreen: normal accumulation resumes!
    physics.fullscreenNoAccumulation = NO;
    [physics updateWindows:@[win] disappearedIDs:@[] settings:settings];
    ASSERT_TRUE(physics.windowDrifts[@(42)] != nil,
                "Exiting fullscreen must resume window drift tracking");

    // Drop a clump directly onto the bottom drift and verify it accumulates again
    [physics spawnClumpAt:CGPointMake(700, 895) velocity:CGVectorMake(0, 120) size:5.0 ignoreWindowID:0];
    for (int i = 0; i < 10; i++) {
        [physics stepWithDeltaTime:(1.0 / 30.0) mouseLocal:CGPointZero hasMouse:NO settings:settings];
    }
    ASSERT_TRUE([physics.bottomDrift maxCurrentHeight] > 0.5,
                "Exiting fullscreen must resume snow accumulation on bottom drift");
}

// -----------------------------------------------------------------------------
// 5. Fullscreen Detection Accuracy (native FS, notched Mac, desktop, Finder, multi-monitor)
// -----------------------------------------------------------------------------
static void testFullscreenDetectionRules(void) {
    CGRect screen = CGRectMake(0, 0, 1512, 982);
    CGRect fsVisible = screen; // menuInset == 0
    CGRect desktopVisible = CGRectMake(0, 70, 1512, 887); // 25pt menu bar, 70pt Dock

    pid_t myPID = 100;
    pid_t appPID = 200;

    // Case A: Native fullscreen regular app covering full display
    NSDictionary *fsWin = makeWindowInfo(1, appPID, 0, CGRectMake(0, 0, 1512, 982), @"Safari");
    BOOL isFS = [WindowTracker isFullscreenForScreenFrame:screen
                                             visibleFrame:fsVisible
                                      primaryScreenHeight:982
                                                 infoList:@[fsWin]
                                             frontmostPID:appPID
                                       frontmostIsRegular:YES
                                        frontmostBundleID:@"com.apple.Safari"
                                                    myPID:myPID];
    ASSERT_TRUE(isFS == YES, "Native fullscreen regular app must be detected as fullscreen");

    // Case B: Notched MacBook fullscreen app starting below 37pt notch (menuInset == 0)
    NSDictionary *notchWin = makeWindowInfo(2, appPID, 0, CGRectMake(0, 37, 1512, 945), @"Code");
    BOOL isNotchFS = [WindowTracker isFullscreenForScreenFrame:screen
                                                  visibleFrame:fsVisible
                                           primaryScreenHeight:982
                                                      infoList:@[notchWin]
                                                  frontmostPID:appPID
                                            frontmostIsRegular:YES
                                             frontmostBundleID:@"com.microsoft.VSCode"
                                                         myPID:myPID];
    ASSERT_TRUE(isNotchFS == YES, "Notched MacBook fullscreen app below notch must be detected as fullscreen");

    // Case C: Normal desktop with visible menu bar & Dock (window stops above Dock) -> NOT fullscreen
    NSDictionary *desktopMenuBar = makeWindowInfo(10, 1, 24, CGRectMake(0, 0, 1512, 37), @"Window Server");
    NSDictionary *maxDesktopWin = makeWindowInfo(11, appPID, 0, CGRectMake(0, 38, 1512, 874), @"Safari");
    BOOL isDesktopFS = [WindowTracker isFullscreenForScreenFrame:screen
                                                    visibleFrame:desktopVisible
                                             primaryScreenHeight:982
                                                        infoList:@[desktopMenuBar, maxDesktopWin]
                                                    frontmostPID:appPID
                                              frontmostIsRegular:YES
                                               frontmostBundleID:@"com.apple.Safari"
                                                           myPID:myPID];
    ASSERT_TRUE(isDesktopFS == NO, "Normal desktop window stopping above Dock must NOT be detected as fullscreen");

    // Case C2: Real macOS Fullscreen Space where NSScreen.visibleFrame STILL has stale menu/Dock insets!
    // (Exact Battle.net / MacBook Pro 14" notched scenario: visible=(0,85,1512,859), app covers full 982 height below 38pt notch)
    CGRect mbpVisible = CGRectMake(0, 85, 1512, 859);
    NSDictionary *bnetFS = makeWindowInfo(12, appPID, 0, CGRectMake(0, 38, 1512, 944), @"Battle.net");
    BOOL isStaleVisibleFS = [WindowTracker isFullscreenForScreenFrame:screen
                                                         visibleFrame:mbpVisible
                                                  primaryScreenHeight:982
                                                             infoList:@[desktopMenuBar, bnetFS]
                                                         frontmostPID:appPID
                                                   frontmostIsRegular:YES
                                                    frontmostBundleID:@"net.battle.app"
                                                                myPID:myPID];
    ASSERT_TRUE(isStaleVisibleFS == YES,
                "Fullscreen app covering Dock area must be detected even when NSScreen.visibleFrame keeps stale menu/Dock insets");

    // Case C3: External monitor (visible == frame, no Dock, 24pt Window Server menu bar):
    // Maximized desktop window below 24pt menu bar -> NOT fullscreen; Fullscreen covering 1440 height -> YES!
    CGRect extScreen = CGRectMake(-607, 982, 2560, 1440);
    NSDictionary *extMenuBar = makeWindowInfo(13, 1, 24, CGRectMake(-607, -1440, 2560, 24), @"Window Server");
    NSDictionary *extMaxWin  = makeWindowInfo(14, appPID, 0, CGRectMake(-607, -1416, 2560, 1416), @"Safari");
    NSDictionary *extFSWin   = makeWindowInfo(15, appPID, 0, CGRectMake(-607, -1440, 2560, 1440), @"Safari");
    BOOL isExtMaxFS = [WindowTracker isFullscreenForScreenFrame:extScreen
                                                   visibleFrame:extScreen
                                            primaryScreenHeight:982
                                                       infoList:@[extMenuBar, extMaxWin]
                                                   frontmostPID:appPID
                                             frontmostIsRegular:YES
                                              frontmostBundleID:@"com.apple.Safari"
                                                          myPID:myPID];
    ASSERT_TRUE(isExtMaxFS == NO, "Maximized desktop window below external monitor menu bar must NOT be fullscreen");

    BOOL isExtRealFS = [WindowTracker isFullscreenForScreenFrame:extScreen
                                                    visibleFrame:extScreen
                                             primaryScreenHeight:982
                                                        infoList:@[extMenuBar, extFSWin]
                                                    frontmostPID:appPID
                                              frontmostIsRegular:YES
                                               frontmostBundleID:@"com.apple.Safari"
                                                           myPID:myPID];
    ASSERT_TRUE(isExtRealFS == YES, "Fullscreen window covering external monitor top-to-bottom must be detected");

    // Case D: Finder or background daemon or Solstice itself -> NOT fullscreen (macOS 27 safe!)
    BOOL isFinderFS = [WindowTracker isFullscreenForScreenFrame:screen
                                                   visibleFrame:fsVisible
                                            primaryScreenHeight:982
                                                       infoList:@[fsWin]
                                                   frontmostPID:appPID
                                             frontmostIsRegular:YES
                                              frontmostBundleID:@"com.apple.finder"
                                                          myPID:myPID];
    ASSERT_TRUE(isFinderFS == NO, "Finder must NOT trigger fullscreen");

    BOOL isDaemonFS = [WindowTracker isFullscreenForScreenFrame:screen
                                                   visibleFrame:fsVisible
                                            primaryScreenHeight:982
                                                       infoList:@[fsWin]
                                                   frontmostPID:appPID
                                             frontmostIsRegular:NO
                                              frontmostBundleID:@"com.apple.WindowManager"
                                                          myPID:myPID];
    ASSERT_TRUE(isDaemonFS == NO, "Non-regular daemon must NOT trigger fullscreen");

    BOOL isSelfFS = [WindowTracker isFullscreenForScreenFrame:screen
                                                 visibleFrame:fsVisible
                                          primaryScreenHeight:982
                                                     infoList:@[makeWindowInfo(3, myPID, 0, CGRectMake(0, 0, 1512, 982), @"Solstice")]
                                                 frontmostPID:myPID
                                           frontmostIsRegular:YES
                                            frontmostBundleID:@"com.solstice.winter"
                                                        myPID:myPID];
    ASSERT_TRUE(isSelfFS == NO, "Solstice itself must NOT trigger fullscreen");

    // Case E: Fullscreen app on primary monitor must NOT mark secondary monitor as fullscreen
    CGRect secondaryScreen = CGRectMake(1512, 0, 2560, 1440);
    BOOL isSecondaryFS = [WindowTracker isFullscreenForScreenFrame:secondaryScreen
                                                      visibleFrame:secondaryScreen
                                               primaryScreenHeight:982
                                                          infoList:@[fsWin]
                                                      frontmostPID:appPID
                                                frontmostIsRegular:YES
                                                 frontmostBundleID:@"com.apple.Safari"
                                                             myPID:myPID];
    ASSERT_TRUE(isSecondaryFS == NO, "Fullscreen on primary screen must NOT trigger fullscreen on secondary screen");
}

// -----------------------------------------------------------------------------
// 6. Dock must NOT be fabricated when layer=20 Dock window is absent from infoList
//    (e.g. Fullscreen Space where NSScreen.visibleFrame keeps stale bottomDockHeight)
// -----------------------------------------------------------------------------
static void testDockNotFabricatedWhenDockWindowAbsent(void) {
    WindowTracker *tracker = [[WindowTracker alloc] init];
    CGRect screenFrame = CGRectMake(0, 0, 1512, 982);
    CGRect staleVisibleWithDock = CGRectMake(0, 85, 1512, 859); // Stale visibleFrame in fullscreen!

    // Desktop frame: macOS reports full-screen Dock container at layer 20
    NSDictionary *dockContainer = makeWindowInfo(9002, 500, 20, CGRectMake(0, 0, 1512, 982), @"Dock");
    NSMutableArray<NSNumber *> *dis1 = [NSMutableArray array];
    NSArray<TrackedWindow *> *t1 = [tracker updateForScreenFrame:screenFrame
                                                    visibleFrame:staleVisibleWithDock
                                             primaryScreenHeight:982
                                                        infoList:@[dockContainer]
                                                             now:1.0
                                                  disappearedIDs:dis1];
    BOOL foundDock1 = NO;
    for (TrackedWindow *tw in t1) {
        if (tw.windowID == kDockWindowID) foundDock1 = YES;
    }
    ASSERT_TRUE(foundDock1, "Dock should be tracked when layer=20 Dock window is present on screen");

    // Fullscreen frame: Dock window disappears from infoList even though visibleFrame still says bottomDockHeight=85!
    NSMutableArray<NSNumber *> *dis2 = [NSMutableArray array];
    NSArray<TrackedWindow *> *t2 = [tracker updateForScreenFrame:screenFrame
                                                    visibleFrame:staleVisibleWithDock
                                             primaryScreenHeight:982
                                                        infoList:@[]
                                                             now:1.1
                                                  disappearedIDs:dis2];
    for (TrackedWindow *tw in t2) {
        ASSERT_TRUE(tw.windowID != kDockWindowID,
                    "Dock must NOT be fabricated when layer=20 Dock window is absent from infoList");
    }
    ASSERT_TRUE([dis2 containsObject:@(kDockWindowID)],
                "kDockWindowID must be emitted in disappearedIDs when Dock window vanishes from infoList");
}

// -----------------------------------------------------------------------------
// 7. Fullscreen Snow-Only Rule: NOTHING renders except falling snow
//    (NO cat, NO tree, NO garlands, NO frost, NO snowmen, NO drifts!)
// -----------------------------------------------------------------------------
static void testFullscreenHidesCatTreeLightsAndAllNonSnowElements(void) {
    CGSize sz = CGSizeMake(1512, 982);
    SnowPhysics *physics = [[SnowPhysics alloc] initWithBounds:sz];
    WinterScene *scene = [[WinterScene alloc] initWithBounds:sz isPrimary:YES];
    SnowOverlayView *view = [[SnowOverlayView alloc] initWithFrame:NSMakeRect(0, 0, sz.width, sz.height)
                                                           physics:physics
                                                             scene:scene];

    SnowSettings *settings = makeTestSettings();
    settings.showCat = YES;
    settings.showTree = YES;
    settings.showCornerFrost = YES;
    settings.garlandPreset = GarlandPresetTopBar;
    settings.garlandPattern = GarlandPatternTwinkle;

    // Step normal desktop frame so flakes & cat are active
    [physics stepWithDeltaTime:(1.0 / 30.0) mouseLocal:CGPointZero hasMouse:NO settings:settings];
    [scene stepWithDeltaTime:(1.0 / 30.0) physics:physics tracked:@[] mouseLocal:CGPointZero hasMouse:NO settings:settings];

    ASSERT_TRUE([view shouldRenderStaticDecorationsWithSettings:settings] == YES,
                "Desktop mode should render static decorations (tree, lights, frost, drifts)");
    ASSERT_TRUE([view shouldRenderSceneEntitiesWithSettings:settings] == YES,
                "Desktop mode should render scene entities (cat, etc.)");
    CGRect desktopDirty = [view computeDynamicDirtyRectWithSettings:settings];
    ASSERT_TRUE(!CGRectIsNull(desktopDirty) && !CGRectIsEmpty(desktopDirty),
                "Desktop mode with cat enabled must have non-empty dynamic dirty rect");
    NSUInteger sigDesktop = [view computeStaticSignatureWithSettings:settings];

    // Enter Fullscreen: ONLY falling snow allowed!
    physics.fullscreenNoAccumulation = YES;

    ASSERT_TRUE([view shouldRenderStaticDecorationsWithSettings:settings] == NO,
                "Fullscreen MUST hide all static decorations (tree, lights, frost, drifts)");
    ASSERT_TRUE([view shouldRenderSceneEntitiesWithSettings:settings] == NO,
                "Fullscreen MUST hide all scene entities (cat, snowmen, train, sleigh, popups)");
    ASSERT_TRUE([view hasAnimatedStaticElementsWithSettings:settings] == NO,
                "Fullscreen MUST disable animated static redraws (tree/garland animation)");
    NSUInteger sigFullscreen = [view computeStaticSignatureWithSettings:settings];
    ASSERT_TRUE(sigFullscreen != sigDesktop,
                "Static signature MUST change on fullscreen toggle so static layer clears immediately");

    // Step in fullscreen: snow keeps falling, while dynamic layer has zero entity dirty rect (when Metal available)
    for (int i = 0; i < 30; i++) {
        [physics stepWithDeltaTime:(1.0 / 30.0) mouseLocal:CGPointZero hasMouse:NO settings:settings];
    }
    ASSERT_TRUE(physics.flakeCount > 0, "Falling snowflakes must remain active in fullscreen");

    // Exit Fullscreen: cat & decorations return!
    physics.fullscreenNoAccumulation = NO;
    ASSERT_TRUE([view shouldRenderStaticDecorationsWithSettings:settings] == YES,
                "Exiting fullscreen must restore static decorations");
    ASSERT_TRUE([view shouldRenderSceneEntitiesWithSettings:settings] == YES,
                "Exiting fullscreen must restore scene entities (cat, etc.)");
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        printf("Running Solstice TDD Test Suite...\n");
        RUN_TEST(testDockDisappearanceReportedInDisappearedIDs);
        RUN_TEST(testDockSnowShedsAndRemovesWhenDockHides);
        RUN_TEST(testPhysicsRemovesOrphanDriftEvenWithoutDisappearedIDs);
        RUN_TEST(testFullscreenClearsDriftsAndPreventsAccumulationWhileSnowFalls);
        RUN_TEST(testFullscreenDetectionRules);
        RUN_TEST(testDockNotFabricatedWhenDockWindowAbsent);
        RUN_TEST(testFullscreenHidesCatTreeLightsAndAllNonSnowElements);
        printf("Results: %d tests run, %d failed.\n", gTestsRun, gTestsFailed);
        return (gTestsFailed == 0) ? 0 : 1;
    }
}
