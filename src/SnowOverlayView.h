#import <Cocoa/Cocoa.h>
#import "SnowPhysics.h"
#import "WinterScene.h"
#import "SnowSettings.h"

typedef NS_ENUM(NSInteger, OverlayInteractionMode) {
    OverlayModeNone = 0,
    OverlayModeSculptSnowman = 1,
    OverlayModeSnowballFight = 2,
    OverlayModeHangGarland = 3,
    OverlayModeCatchFish = 4
};

@interface SnowOverlayView : NSView

@property (nonatomic, strong, readonly) SnowPhysics *physics;
@property (nonatomic, strong, readonly) WinterScene *scene;
@property (nonatomic, assign) OverlayInteractionMode interactionMode;

@property (nonatomic, copy) void (^onRollBegin)(CGPoint localPoint);
@property (nonatomic, copy) void (^onRollMove)(CGPoint localPoint);
@property (nonatomic, copy) void (^onRollEnd)(CGPoint localPoint);
@property (nonatomic, copy) void (^onThrowSnowball)(CGPoint localPoint);
@property (nonatomic, copy) void (^onGarlandBegin)(CGPoint localPoint);
@property (nonatomic, copy) void (^onGarlandMove)(CGPoint localPoint);
@property (nonatomic, copy) void (^onGarlandEnd)(CGPoint localPoint);
@property (nonatomic, copy) void (^onExitMode)(void);

- (instancetype)initWithFrame:(NSRect)frame
                      physics:(SnowPhysics *)physics
                        scene:(WinterScene *)scene;

- (void)renderFrameAtTime:(CFTimeInterval)now;
- (void)invalidateStaticLayer;
- (BOOL)shouldRenderStaticDecorationsWithSettings:(SnowSettings *)settings;
- (BOOL)shouldRenderSceneEntitiesWithSettings:(SnowSettings *)settings;
- (BOOL)hasAnimatedStaticElementsWithSettings:(SnowSettings *)settings;
- (NSUInteger)computeStaticSignatureWithSettings:(SnowSettings *)settings;
- (CGRect)computeDynamicDirtyRectWithSettings:(SnowSettings *)settings;

@end
