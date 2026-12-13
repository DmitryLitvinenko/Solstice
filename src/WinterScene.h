#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import "SnowPhysics.h"
#import "WindowTracker.h"
#import "SnowSettings.h"

typedef NS_ENUM(NSInteger, SceneForceKind) {
    SceneForceTornado = 0,
    SceneForceSleighGust = 1,
    SceneForcePlowApproach = 2
};

typedef struct {
    SceneForceKind kind;
    CGPoint origin;
    CGFloat radius;
    CGFloat dir;
    CGFloat strength;
    CGFloat spinPhase;
    NSInteger windowID;
} SceneEnvironmentalForce;

/// Unified protocol for any desktop scene object (pets, snowmen, treats, seasonal characters)
/// that reacts to environmental forces like Snow Tornadoes, Santa's Sleigh gusts, and Snowplows.
@protocol SceneInteractiveEntity <NSObject>
@property (nonatomic, assign) BOOL caughtInTornado;
- (void)applyEnvironmentalForce:(SceneEnvironmentalForce)force
                             dt:(CGFloat)dt
                         bounds:(CGSize)bounds
                     trackedMap:(NSDictionary<NSNumber *, TrackedWindow *> *)trackedMap
                        onBurst:(void (^)(CGPoint pos, NSInteger count, NSInteger winID))burstBlock
                        onPopup:(void (^)(NSString *text, CGPoint pos))popupBlock;
- (void)releaseFromTornadoWithBounds:(CGSize)bounds
                          trackedMap:(NSDictionary<NSNumber *, TrackedWindow *> *)trackedMap;
@end

typedef NS_ENUM(NSInteger, CatState) {
    CatStateWalking = 0,
    CatStateSitting = 1,
    CatStatePouncing = 2,
    CatStateJumpingToLedge = 3,
    CatStateSleeping = 4,
    CatStateStretching = 5,
    CatStateGrooming = 6,
    CatStateShaking = 7,
    CatStateCarried = 8
};

@interface SnowCat : NSObject <SceneInteractiveEntity>
@property (nonatomic, assign) BOOL caughtInTornado;
@property (nonatomic, assign) BOOL ridingTrain;
@property (nonatomic, assign) CGFloat trainRideOffsetX;
@property (nonatomic, assign) NSInteger windowID; // 0 = bottom of screen
@property (nonatomic, assign) CGFloat offsetX;    // relative to window left when on a window
@property (nonatomic, assign) CGFloat x;
@property (nonatomic, assign) CGFloat y;
@property (nonatomic, assign) CGFloat vy;
@property (nonatomic, assign) CGFloat dir; // +1 right, -1 left
@property (nonatomic, assign) CatState state;
@property (nonatomic, assign) CGFloat stateTimer;
@property (nonatomic, assign) CGFloat hopCooldown;
@property (nonatomic, assign) CGFloat walkPhase;
@property (nonatomic, assign) CGFloat tailPhase;
@property (nonatomic, assign) CGFloat blinkTimer;
@property (nonatomic, assign) BOOL isBlinking;
@property (nonatomic, assign) CGFloat lookAngle;
@property (nonatomic, assign) BOOL lookingAtCursor;
// Live eye tracking, emotions, snow-on-head, and animation phases
@property (nonatomic, assign) CGFloat eyeLookX;       // -1.6 .. +1.6 in local flipped space
@property (nonatomic, assign) CGFloat eyeLookY;       // -1.3 .. +1.3
@property (nonatomic, assign) CGFloat happyTimer;     // >0 -> happy ^_^ eyes & rosy cheeks
@property (nonatomic, assign) CGFloat earTwitch;      // 0..1 twitch impulse
@property (nonatomic, assign) CGFloat earTwitchTimer;
@property (nonatomic, assign) CGFloat snowOnHead;     // 0..1 snow accumulation on head/hat
@property (nonatomic, assign) CGFloat animPhase;      // breath / stretch / groom / shake / dangle
@property (nonatomic, assign) CGFloat scarfWavePhase;
@property (nonatomic, assign) CGFloat garlandBatCooldown;
@property (nonatomic, assign) CGFloat heartSpawnCooldown;
@property (nonatomic, assign) CGFloat fishCarryTimer; // >0 -> proudly carrying caught fish in mouth!
// Parabolic ledge jump state
@property (nonatomic, assign) CGPoint jumpStart;
@property (nonatomic, assign) CGPoint jumpEnd;
@property (nonatomic, assign) CGFloat jumpProgress;
@property (nonatomic, assign) NSInteger jumpTargetWindowID;
@property (nonatomic, assign) CGFloat jumpTargetOffsetX;
// Cute speech/thought bubble above head
@property (nonatomic, copy) NSString *bubbleText;
@property (nonatomic, assign) CGFloat bubbleTimer;
@property (nonatomic, assign) CGFloat ambientMoodTimer;
@end

@interface SnowPlow : NSObject
@property (nonatomic, assign) NSInteger windowID; // 0 = screen bottom
@property (nonatomic, assign) CGFloat x;
@property (nonatomic, assign) CGFloat offsetX;
@property (nonatomic, assign) CGFloat baseY;
@property (nonatomic, assign) CGFloat maxX;
@property (nonatomic, assign) CGFloat minX;
@property (nonatomic, assign) CGFloat dir;
@property (nonatomic, assign) CGFloat speed;
@property (nonatomic, assign) CGFloat wheelPhase;
@property (nonatomic, assign) CGFloat beaconPhase;
@property (nonatomic, assign) CGFloat bladeSnowLoad;
@property (nonatomic, assign) CGFloat bladeScale;
@property (nonatomic, assign) BOOL finished;
@end

@interface SnowHelicopter : NSObject
@property (nonatomic, assign) CGFloat x;
@property (nonatomic, assign) CGFloat y;
@property (nonatomic, assign) CGFloat hoverY;
@property (nonatomic, assign) CGFloat cruiseY;
@property (nonatomic, assign) CGFloat dockMinX;
@property (nonatomic, assign) CGFloat dockMaxX;
@property (nonatomic, assign) CGFloat dir;
@property (nonatomic, assign) CGFloat speed;
@property (nonatomic, assign) CGFloat rotorPhase;
@property (nonatomic, assign) CGFloat bobPhase;
@property (nonatomic, assign) CGFloat beaconPhase;
@property (nonatomic, assign) CGFloat downwashStrength;
@property (nonatomic, assign) BOOL finished;
@end

@interface Snowman : NSObject <SceneInteractiveEntity>
@property (nonatomic, assign) BOOL caughtInTornado;
@property (nonatomic, assign) BOOL destroyedByForce;
@property (nonatomic, assign) NSInteger windowID; // 0 = screen bottom
@property (nonatomic, assign) CGFloat offsetX;
@property (nonatomic, assign) CGFloat x;
@property (nonatomic, assign) CGFloat baseY;
@property (nonatomic, assign) NSInteger stage;    // 1, 2, or 3
@property (nonatomic, assign) CGFloat r1;         // base ball radius
@property (nonatomic, assign) CGFloat r2;         // torso ball radius
@property (nonatomic, assign) CGFloat r3;         // head ball radius
@property (nonatomic, assign) CGFloat bounce;
@property (nonatomic, assign) NSInteger hatStyle;
@property (nonatomic, assign) NSInteger scarfColorIndex;
@property (nonatomic, assign) BOOL hatKnockedOff;
@end

@interface RollingSnowball : NSObject
@property (nonatomic, assign) BOOL active;
@property (nonatomic, assign) CGFloat x;
@property (nonatomic, assign) CGFloat y;
@property (nonatomic, assign) CGFloat lastX;
@property (nonatomic, assign) CGFloat lastY;
@property (nonatomic, assign) CGFloat radius;
@property (nonatomic, assign) CGFloat rotation;
@property (nonatomic, assign) CGFloat rolledDistance;
@property (nonatomic, assign) BOOL hasFace;
@end

@interface SnowTornado : NSObject
@property (nonatomic, assign) BOOL active;
@property (nonatomic, assign) CGFloat x;
@property (nonatomic, assign) CGFloat vx;
@property (nonatomic, assign) CGFloat radius;
@property (nonatomic, assign) CGFloat age;
@property (nonatomic, assign) CGFloat duration;
@property (nonatomic, assign) CGFloat spinPhase;
@end

typedef NS_ENUM(NSInteger, PatrickState) {
    PatrickStateFalling = 0,
    PatrickStateStuck = 1
};

@interface PatrickDive : NSObject <SceneInteractiveEntity>
@property (nonatomic, assign) BOOL caughtInTornado;
@property (nonatomic, assign) NSInteger windowID;
@property (nonatomic, assign) CGFloat offsetX;
@property (nonatomic, assign) CGFloat x;
@property (nonatomic, assign) CGFloat y;
@property (nonatomic, assign) CGFloat targetY;
@property (nonatomic, assign) CGFloat vy;
@property (nonatomic, assign) CGFloat spin;
@property (nonatomic, assign) CGFloat kickPhase;
@property (nonatomic, assign) CGFloat stuckTimer;
@property (nonatomic, assign) PatrickState state;
@end

@interface GrumpySquidward : NSObject <SceneInteractiveEntity>
@property (nonatomic, assign) BOOL caughtInTornado;
@property (nonatomic, assign) CGFloat x;
@property (nonatomic, assign) CGFloat y;
@property (nonatomic, assign) CGFloat dir;
@property (nonatomic, assign) CGFloat walkPhase;
@property (nonatomic, assign) CGFloat stateTimer;
@property (nonatomic, assign) BOOL isStopped;
@property (nonatomic, assign) CGFloat angryTimer;
@property (nonatomic, assign) CGFloat grumbleCooldown;
@end

@interface ThrownSnowball : NSObject
@property (nonatomic, assign) CGPoint start;
@property (nonatomic, assign) CGPoint target;
@property (nonatomic, assign) CGFloat progress; // 0..1
@property (nonatomic, assign) CGFloat duration;
@end

@interface SnowSplat : NSObject
@property (nonatomic, assign) CGFloat x;
@property (nonatomic, assign) CGFloat y;
@property (nonatomic, assign) CGFloat radius;
@property (nonatomic, assign) CGFloat age;
@property (nonatomic, assign) CGFloat maxAge;
@property (nonatomic, assign) CGFloat seed;
@end

@interface FloatingPopup : NSObject
@property (nonatomic, copy) NSString *text;
@property (nonatomic, assign) CGFloat x;
@property (nonatomic, assign) CGFloat y;
@property (nonatomic, assign) CGFloat age;
@end

@interface GarlandBulb : NSObject
@property (nonatomic, assign) CGFloat u;          // 0..1 along string
@property (nonatomic, assign) CGFloat swayAngle;
@property (nonatomic, assign) CGFloat swayVel;
@property (nonatomic, assign) NSInteger colorIndex;
@end

@interface GarlandString : NSObject
@property (nonatomic, assign) NSInteger windowID; // 0 = screen pinned
@property (nonatomic, assign) CGPoint startPoint;
@property (nonatomic, assign) CGPoint endPoint;
@property (nonatomic, assign) CGPoint startOffset;
@property (nonatomic, assign) CGPoint endOffset;
@property (nonatomic, assign) CGFloat sag;
@property (nonatomic, assign) CGFloat baseSag;
@property (nonatomic, assign) CGFloat userStretch;   // persistent user pull-down stretch
@property (nonatomic, assign) CGFloat springOffset;  // elastic release bounce
@property (nonatomic, assign) CGFloat springVel;
@property (nonatomic, assign) CGFloat pullX;         // temporary horizontal pull offset
@property (nonatomic, assign) CGFloat pullVelX;
@property (nonatomic, assign) BOOL isBeingPulled;
@property (nonatomic, assign) BOOL isMenuBar;
@property (nonatomic, strong) NSMutableArray<GarlandBulb *> *bulbs;
- (CGPoint)controlPoint;
- (CGPoint)pointAtU:(CGFloat)u;
@end

@interface CatTreat : NSObject <SceneInteractiveEntity>
@property (nonatomic, assign) BOOL caughtInTornado;
@property (nonatomic, assign) NSInteger windowID;
@property (nonatomic, assign) CGFloat offsetX;
@property (nonatomic, assign) CGFloat x;
@property (nonatomic, assign) CGFloat y;
@property (nonatomic, assign) CGFloat vy;
@property (nonatomic, assign) BOOL landed;
@end

@interface CatPawPrint : NSObject
@property (nonatomic, assign) CGFloat x;
@property (nonatomic, assign) CGFloat y;
@property (nonatomic, assign) CGFloat age;
@property (nonatomic, assign) CGFloat dir;
@end

@interface FishArcadeItem : NSObject
@property (nonatomic, assign) CGFloat x;
@property (nonatomic, assign) CGFloat y;
@property (nonatomic, assign) CGFloat vy;
@property (nonatomic, assign) NSInteger kind; // 0 = silver fish (+10), 1 = golden fish (+25), 2 = ice snowball (-15)
@property (nonatomic, assign) CGFloat wobblePhase;
@end

@interface WinterScene : NSObject

@property (nonatomic, assign) CGSize bounds;
@property (nonatomic, assign) BOOL isPrimaryScreen;
@property (nonatomic, assign) CGFloat time;
@property (nonatomic, assign) CGFloat treeX;
@property (nonatomic, assign) CGFloat treeBaseY;
@property (nonatomic, assign) CGFloat treeHeight;
@property (nonatomic, assign) CGFloat treeSparkle;
@property (nonatomic, strong, readonly) SnowCat *cat;
@property (nonatomic, strong, readonly) NSMutableArray<SnowPlow *> *plows;
@property (nonatomic, strong, readonly) NSMutableArray<SnowHelicopter *> *helicopters;
@property (nonatomic, strong, readonly) NSMutableArray<Snowman *> *snowmen;
@property (nonatomic, strong, readonly) RollingSnowball *rollingBall;
@property (nonatomic, strong, readonly) NSMutableArray<ThrownSnowball *> *thrownBalls;
@property (nonatomic, strong, readonly) NSMutableArray<SnowSplat *> *splats;
@property (nonatomic, strong, readonly) NSMutableArray<FloatingPopup *> *popups;
@property (nonatomic, strong, readonly) GarlandString *menuBarGarland;
@property (nonatomic, strong, readonly) NSMutableDictionary<NSNumber *, GarlandString *> *windowGarlands;
@property (nonatomic, strong, readonly) NSMutableArray<GarlandString *> *frameGarlands;
@property (nonatomic, strong, readonly) NSMutableArray<GarlandString *> *customGarlands;
@property (nonatomic, strong) GarlandString *previewGarland;
@property (nonatomic, weak, readonly) GarlandString *grabbedGarland;
@property (nonatomic, assign, readonly) CGPoint grabbedHandlePoint;
@property (nonatomic, assign, readonly) BOOL hasActiveGarlandMotion;
@property (nonatomic, strong, readonly) NSMutableArray<CatTreat *> *treats;
@property (nonatomic, strong, readonly) NSMutableArray<CatPawPrint *> *pawPrints;
@property (nonatomic, strong, readonly) NSMutableArray<PatrickDive *> *patricks;
@property (nonatomic, strong, readonly) GrumpySquidward *squidward;
@property (nonatomic, strong, readonly) SnowTornado *tornado;
@property (nonatomic, assign) CGFloat explosionProgress; // >0 .. 1.0 active shockwave
@property (nonatomic, assign) CGPoint lastMouseLocal;
@property (nonatomic, assign) BOOL hasLastMouse;
@property (nonatomic, assign) CGFloat menuBarHeight;
@property (nonatomic, assign) CGFloat frostMeltTL;
@property (nonatomic, assign) CGFloat frostMeltTR;
@property (nonatomic, assign) CGFloat frostMeltBL;
@property (nonatomic, assign) CGFloat frostMeltBR;
@property (nonatomic, weak) Snowman *activeSculptSnowman;
@property (nonatomic, assign) NSInteger snowballScore;
@property (nonatomic, assign) NSInteger snowballHits;
// Catch the Fish arcade mini-game
@property (nonatomic, assign, readonly) BOOL fishGameActive;
@property (nonatomic, assign, readonly) BOOL fishGameFinished;
@property (nonatomic, assign, readonly) CGFloat fishGameTimeLeft;
@property (nonatomic, assign, readonly) NSInteger fishGameScore;
@property (nonatomic, assign, readonly) NSInteger fishGameCombo;
@property (nonatomic, strong, readonly) NSMutableArray<FishArcadeItem *> *fishItems;

- (instancetype)initWithBounds:(CGSize)bounds isPrimary:(BOOL)isPrimary;
- (void)stepWithDeltaTime:(CGFloat)dt
                  physics:(SnowPhysics *)physics
                  tracked:(NSArray<TrackedWindow *> *)tracked
               mouseLocal:(CGPoint)mouseLocal
                 hasMouse:(BOOL)hasMouse
                 settings:(SnowSettings *)settings;

- (void)launchPlowsWithPhysics:(SnowPhysics *)physics;

// Rolling snowman builder
- (void)beginRollingSnowballAt:(CGPoint)pt physics:(SnowPhysics *)physics;
- (void)continueRollingSnowballTo:(CGPoint)pt physics:(SnowPhysics *)physics;
/// Finishes rolling and places/stacks the snowball. Returns YES when a snowman reaches stage 3.
- (BOOL)finishRollingSnowballAt:(CGPoint)pt physics:(SnowPhysics *)physics;
- (void)cancelIncompleteSculpt;
- (void)clearSnowmenWithPhysics:(SnowPhysics *)physics burst:(BOOL)burst;

// Snowball fight & Catch the Fish mini-games
- (void)throwSnowballTo:(CGPoint)target;
- (void)resetSnowballGame;
- (void)startCatchFishGame;
- (void)stopCatchFishGame;
- (void)catReactWithBubble:(NSString *)text happy:(BOOL)happy;

// Interactive garland hanging & grab-to-stretch
- (void)beginGarlandAt:(CGPoint)pt;
- (void)updateGarlandPreviewTo:(CGPoint)pt;
- (void)finishGarlandAt:(CGPoint)pt physics:(SnowPhysics *)physics;
- (void)cancelGarlandPreview;
- (void)clearCustomGarlands;
- (BOOL)tryBeginPassiveGarlandPullAt:(CGPoint)pt settings:(SnowSettings *)settings;
- (void)updatePassiveGarlandPullTo:(CGPoint)pt settings:(SnowSettings *)settings;
- (void)endPassiveGarlandPull;

// Cat interactive play & pickup/carry
- (void)triggerCatJumpToWindowWithPhysics:(SnowPhysics *)physics;
- (void)triggerCatHopWithPhysics:(SnowPhysics *)physics;
- (void)dropCatTreatWithPhysics:(SnowPhysics *)physics;
- (void)handlePassiveClickAt:(CGPoint)pt physics:(SnowPhysics *)physics settings:(SnowSettings *)settings;
- (BOOL)tryBeginCatGrabAt:(CGPoint)pt settings:(SnowSettings *)settings;
- (void)updateCatCarryTo:(CGPoint)pt;
- (void)endCatCarryWithPhysics:(SnowPhysics *)physics settings:(SnowSettings *)settings;
- (BOOL)isHoldingOrGrabbingCat;

// Snow Tornado, Snow Explosion, Random, Reset & Labs Experimental
- (void)triggerSnowTornado;
- (void)triggerSnowExplosionWithPhysics:(SnowPhysics *)physics settings:(SnowSettings *)settings;
- (void)summonPatrickWithPhysics:(SnowPhysics *)physics;
- (void)collabPatrickOnSquidwardWithPhysics:(SnowPhysics *)physics settings:(SnowSettings *)settings;
- (void)triggerRandomSurpriseWithPhysics:(SnowPhysics *)physics settings:(SnowSettings *)settings;
- (void)resetSceneWithPhysics:(SnowPhysics *)physics;

@end
