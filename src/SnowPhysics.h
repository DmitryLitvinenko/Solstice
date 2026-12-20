#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import "WindowTracker.h"
#import "SnowSettings.h"

typedef NS_ENUM(uint8_t, FlakeKind) {
    FlakeKindBokeh = 0,      // distant soft snow dot
    FlakeKindTuft = 1,       // irregular fluffy snow flake
    FlakeKindCrystal = 2,    // 6-pointed crystalline snowflake
    FlakeKindPowder = 3,     // fine drifting snow mist
    FlakeKindClod = 4,       // irregular tumbling snow chunk/slab
    FlakeKindSnowball = 5    // heavy falling snowball from deep drifts (shatters on impact!)
};

typedef struct {
    CGFloat x;
    CGFloat y;
    CGFloat vx;
    CGFloat vy;
    CGFloat radius;
    CGFloat alpha;
    CGFloat phase;
    CGFloat swaySpeed;
    CGFloat swayAmp;
    CGFloat angle;
    CGFloat spin;
    FlakeKind kind;
    uint8_t variant;
    BOOL isClump;
    NSInteger ignoreWindowID; // 0 = none
    CGFloat ignoreTimer;
} SnowFlake;

@interface SnowDrift : NSObject

@property (nonatomic, assign, readonly) CGFloat binWidth;
@property (nonatomic, assign) CGFloat originX;
@property (nonatomic, assign) CGFloat baseY;
@property (nonatomic, assign) CGFloat width;
@property (nonatomic, assign, readonly) NSInteger binCount;
@property (nonatomic, assign, readonly) CGFloat *heights;
@property (nonatomic, strong) NSArray<NSValue *> *visibleSpans;
@property (nonatomic, assign) BOOL isWindowDrift;

- (instancetype)initWithOriginX:(CGFloat)originX
                          baseY:(CGFloat)baseY
                          width:(CGFloat)width
                   visibleSpans:(NSArray<NSValue *> *)spans
                  isWindowDrift:(BOOL)isWindowDrift;

- (CGFloat)maxCurrentHeight;
- (CGFloat)heightAtScreenX:(CGFloat)screenX;
- (BOOL)isVisibleAtScreenX:(CGFloat)screenX;
- (void)addSnowAtScreenX:(CGFloat)screenX amount:(CGFloat)amount maxHeight:(CGFloat)maxHeight;
- (void)relaxWithMaxHeight:(CGFloat)maxHeight;
- (void)clear;

@end

@interface SnowPhysics : NSObject

@property (nonatomic, assign) CGSize bounds;
@property (nonatomic, assign) BOOL fullscreenNoAccumulation;
@property (nonatomic, assign, readonly) SnowFlake *flakes;
@property (nonatomic, assign, readonly) NSInteger flakeCount;
@property (nonatomic, assign, readonly) NSInteger clumpCount;
@property (nonatomic, assign, readonly) uint64_t driftVersion;
@property (nonatomic, assign, readonly) BOOL urgentStaticDirty;
@property (nonatomic, strong, readonly) NSMutableDictionary<NSNumber *, SnowDrift *> *windowDrifts;
@property (nonatomic, strong, readonly) SnowDrift *bottomDrift;
@property (nonatomic, strong, readonly) NSArray<NSNumber *> *orderedWindowIDs;

- (instancetype)initWithBounds:(CGSize)bounds;
- (void)consumeUrgentStaticDirty;
- (void)updateWindows:(NSArray<TrackedWindow *> *)tracked
       disappearedIDs:(NSArray<NSNumber *> *)disappearedIDs
             settings:(SnowSettings *)settings;
- (void)stepWithDeltaTime:(CGFloat)dt
               mouseLocal:(CGPoint)mouseLocal
                 hasMouse:(BOOL)hasMouse
                 settings:(SnowSettings *)settings;
- (void)shakeAllSnow;
- (void)shakeUpperWindowsToBottom;
- (void)clearAllSnow;
- (void)spawnClumpAt:(CGPoint)pos velocity:(CGVector)vel size:(CGFloat)size ignoreWindowID:(NSInteger)winID;
- (CGFloat)plowDrift:(SnowDrift *)drift atX:(CGFloat)x width:(CGFloat)w direction:(CGFloat)dir windowID:(NSInteger)winID;
- (CGFloat)scoopSnowAt:(CGPoint)pt radius:(CGFloat)radius;
- (void)applyTornadoAtX:(CGFloat)tx radius:(CGFloat)radius dt:(CGFloat)dt;
- (void)triggerSnowExplosionWithSettings:(SnowSettings *)settings;

@end
