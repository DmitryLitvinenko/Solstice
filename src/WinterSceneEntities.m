#import "WinterScene.h"
#import <math.h>

@implementation SnowCat

- (void)applyEnvironmentalForce:(SceneEnvironmentalForce)force
                             dt:(CGFloat)dt
                         bounds:(CGSize)bounds
                     trackedMap:(NSDictionary<NSNumber *, TrackedWindow *> *)trackedMap
                        onBurst:(void (^)(CGPoint, NSInteger, NSInteger))burstBlock
                        onPopup:(void (^)(NSString *, CGPoint))popupBlock {
    if (self.state == CatStateCarried) return;

    if (force.kind == SceneForceTornado) {
        if (!self.caughtInTornado && fabs(self.x - force.origin.x) >= force.radius * 1.15) return;
        if (!self.caughtInTornado) {
            self.caughtInTornado = YES;
            self.ridingTrain = NO;
            self.windowID = 0;
            self.bubbleText = @"Wheee! 🌪️";
            self.bubbleTimer = 2.4;
            if (burstBlock) burstBlock(CGPointMake(self.x, self.y - 4.0), 10, 0);
        }
        CGFloat swirlX = force.origin.x + cos(force.spinPhase * 1.15) * 44.0;
        CGFloat swirlY = MAX(115.0, bounds.height * 0.42 + sin(force.spinPhase * 0.68) * 95.0);
        self.x += (swirlX - self.x) * MIN(1.0, dt * 8.5);
        self.x = MAX(36.0, MIN(bounds.width - 36.0, self.x));
        self.y += (swirlY - self.y) * MIN(1.0, dt * 4.8);
        self.dir = (sin(force.spinPhase * 1.15) >= 0.0) ? 1.0 : -1.0;
        self.state = CatStatePouncing;
        self.vy = 0.0;
        self.walkPhase += dt * 16.0;
        if (self.bubbleTimer <= 0.2) {
            self.bubbleText = @"Wheee! 🌪️";
            self.bubbleTimer = 1.6;
        }
    } else if (force.kind == SceneForceSleighGust) {
        if (self.windowID == force.windowID &&
            !self.ridingTrain &&
            self.state != CatStatePouncing &&
            self.state != CatStateJumpingToLedge &&
            fabs(self.x - force.origin.x) < force.radius) {
            self.windowID = 0; // Blown off the Dock down to the bottom of the screen!
            self.dir = force.dir;
            self.state = CatStatePouncing;
            self.vy = -125.0;
            self.stateTimer = 1.4;
            self.bubbleText = @"Whoa! 💨🎅";
            self.bubbleTimer = 2.0;
            if (burstBlock) burstBlock(CGPointMake(self.x, self.y - 4.0), 10, force.windowID);
        }
    } else if (force.kind == SceneForcePlowApproach) {
        if (self.ridingTrain || self.state == CatStatePouncing || self.state == CatStateJumpingToLedge) return;
        BOOL sameLedge = (force.windowID == self.windowID) || (fabs(force.origin.y - self.y) < 30.0);
        if (!sameLedge) return;
        CGFloat ahead = (self.x - force.origin.x) * force.dir;
        if (ahead > -22.0 && ahead < force.radius) {
            BOOL roomToRide = (force.dir > 0) ? (force.origin.x < bounds.width - 250.0) : (force.origin.x > 250.0);
            if (force.windowID == 0 && roomToRide && arc4random_uniform(100) < 60) {
                // Hop right onto the snowy roof of one of the Polar Express carriages!
                self.ridingTrain = YES;
                self.windowID = 0;
                self.trainRideOffsetX = (arc4random_uniform(2) == 0) ? -104.0 : -198.0;
                self.dir = force.dir;
                self.state = CatStateSitting;
                self.vy = 0.0;
                self.happyTimer = 3.0;
                self.bubbleText = @"All aboard! 🚂🐾";
                self.bubbleTimer = 2.6;
                if (burstBlock) burstBlock(CGPointMake(self.x, self.y - 3.0), 8, 0);
            } else {
                // Classic acrobatic leap right over the locomotive!
                self.dir = -force.dir;
                self.state = CatStatePouncing;
                self.vy = -275.0;
                self.stateTimer = 1.25;
                self.bubbleText = @"Choo-choo! 🚂";
                self.bubbleTimer = 1.5;
                if (burstBlock) burstBlock(CGPointMake(self.x, self.y - 3.0), 7, self.windowID);
            }
        }
    }
}

- (void)releaseFromTornadoWithBounds:(CGSize)bounds
                          trackedMap:(NSDictionary<NSNumber *, TrackedWindow *> *)trackedMap {
    if (!self.caughtInTornado) return;
    self.caughtInTornado = NO;
    TrackedWindow *dockWin = trackedMap[@(kDockWindowID)];
    if (dockWin && self.x >= dockWin.rect.origin.x + 12.0 && self.x <= CGRectGetMaxX(dockWin.rect) - 12.0) {
        self.windowID = kDockWindowID;
        self.offsetX = self.x - dockWin.rect.origin.x;
    } else {
        self.windowID = 0;
    }
    self.state = CatStatePouncing;
    self.vy = -35.0;
    self.stateTimer = 2.2;
}

@end

@implementation SnowPlow
@end

@implementation SnowHelicopter
@end

@implementation Snowman

- (void)applyEnvironmentalForce:(SceneEnvironmentalForce)force
                             dt:(CGFloat)dt
                         bounds:(CGSize)bounds
                     trackedMap:(NSDictionary<NSNumber *, TrackedWindow *> *)trackedMap
                        onBurst:(void (^)(CGPoint, NSInteger, NSInteger))burstBlock
                        onPopup:(void (^)(NSString *, CGPoint))popupBlock {
    if (self.destroyedByForce) return;
    if (force.kind == SceneForceTornado) {
        if (fabs(self.x - force.origin.x) < force.radius * 0.95) {
            self.destroyedByForce = YES;
            if (burstBlock) burstBlock(CGPointMake(self.x, self.baseY - 26.0), 28, self.windowID);
            if (popupBlock) popupBlock(@"⛄️🌪️", CGPointMake(self.x, self.baseY - 56.0));
        }
    } else if (force.kind == SceneForceSleighGust) {
        if (self.windowID == force.windowID && fabs(self.x - force.origin.x) < force.radius) {
            self.bounce = 1.0;
            self.hatKnockedOff = YES;
        }
    }
}

- (void)releaseFromTornadoWithBounds:(CGSize)bounds
                          trackedMap:(NSDictionary<NSNumber *, TrackedWindow *> *)trackedMap {
    self.caughtInTornado = NO;
}

@end

@implementation RollingSnowball
@end

@implementation ThrownSnowball
@end

@implementation SnowSplat
@end

@implementation FloatingPopup
@end

@implementation GarlandBulb
@end

@implementation GarlandString
- (CGPoint)controlPoint {
    return CGPointMake(
        (_startPoint.x + _endPoint.x) * 0.5 + _pullX * 2.0,
        (_startPoint.y + _endPoint.y) * 0.5 + _sag * 2.0
    );
}
- (CGPoint)pointAtU:(CGFloat)u {
    CGPoint ctrl = [self controlPoint];
    CGFloat inv = 1.0 - u;
    CGFloat x = inv * inv * _startPoint.x + 2.0 * inv * u * ctrl.x + u * u * _endPoint.x;
    CGFloat y = inv * inv * _startPoint.y + 2.0 * inv * u * ctrl.y + u * u * _endPoint.y;
    return CGPointMake(x, y);
}
@end

@implementation CatTreat

- (void)applyEnvironmentalForce:(SceneEnvironmentalForce)force
                             dt:(CGFloat)dt
                         bounds:(CGSize)bounds
                     trackedMap:(NSDictionary<NSNumber *, TrackedWindow *> *)trackedMap
                        onBurst:(void (^)(CGPoint, NSInteger, NSInteger))burstBlock
                        onPopup:(void (^)(NSString *, CGPoint))popupBlock {
    if (force.kind == SceneForceTornado) {
        if (!self.caughtInTornado && fabs(self.x - force.origin.x) >= force.radius * 1.15) return;
        self.caughtInTornado = YES;
        self.windowID = 0;
        self.landed = NO;
        CGFloat swirlX = force.origin.x + cos(force.spinPhase * 1.45 + 1.2) * 34.0;
        CGFloat swirlY = MAX(100.0, bounds.height * 0.36 + sin(force.spinPhase * 0.85 + 0.8) * 85.0);
        self.x += (swirlX - self.x) * MIN(1.0, dt * 9.0);
        self.y += (swirlY - self.y) * MIN(1.0, dt * 5.0);
        self.vy = 0.0;
    } else if (force.kind == SceneForceSleighGust) {
        if (self.windowID == force.windowID && fabs(self.x - force.origin.x) < force.radius) {
            self.windowID = 0;
            self.landed = NO;
            self.vy = -90.0;
        }
    }
}

- (void)releaseFromTornadoWithBounds:(CGSize)bounds
                          trackedMap:(NSDictionary<NSNumber *, TrackedWindow *> *)trackedMap {
    if (!self.caughtInTornado) return;
    self.caughtInTornado = NO;
    self.landed = NO;
    self.vy = -20.0;
}

@end

@implementation CatPawPrint
@end

@implementation FishArcadeItem
@end

@implementation SnowTornado
@end

@implementation PatrickDive

- (void)applyEnvironmentalForce:(SceneEnvironmentalForce)force
                             dt:(CGFloat)dt
                         bounds:(CGSize)bounds
                     trackedMap:(NSDictionary<NSNumber *, TrackedWindow *> *)trackedMap
                        onBurst:(void (^)(CGPoint, NSInteger, NSInteger))burstBlock
                        onPopup:(void (^)(NSString *, CGPoint))popupBlock {
    if (force.kind == SceneForceTornado) {
        if (!self.caughtInTornado && fabs(self.x - force.origin.x) >= force.radius * 1.15) return;
        if (!self.caughtInTornado) {
            self.caughtInTornado = YES;
            self.state = PatrickStateFalling;
            self.windowID = 0;
            if (burstBlock) burstBlock(CGPointMake(self.x, self.y - 6.0), 12, 0);
            if (popupBlock) popupBlock(@"⭐️ Waaaah!!", CGPointMake(self.x, self.y - 42.0));
        }
        CGFloat swirlX = force.origin.x + cos(force.spinPhase * 1.25 + 2.4) * 52.0;
        CGFloat swirlY = MAX(105.0, bounds.height * 0.35 + sin(force.spinPhase * 0.72 + 1.5) * 90.0);
        self.x += (swirlX - self.x) * MIN(1.0, dt * 8.0);
        self.y += (swirlY - self.y) * MIN(1.0, dt * 4.5);
        self.spin += dt * 11.0;
        self.vy = 0.0;
    }
}

- (void)releaseFromTornadoWithBounds:(CGSize)bounds
                          trackedMap:(NSDictionary<NSNumber *, TrackedWindow *> *)trackedMap {
    if (!self.caughtInTornado) return;
    self.caughtInTornado = NO;
    self.state = PatrickStateFalling;
    self.targetY = bounds.height;
    self.vy = 40.0;
}

@end

@implementation GrumpySquidward

- (void)applyEnvironmentalForce:(SceneEnvironmentalForce)force
                             dt:(CGFloat)dt
                         bounds:(CGSize)bounds
                     trackedMap:(NSDictionary<NSNumber *, TrackedWindow *> *)trackedMap
                        onBurst:(void (^)(CGPoint, NSInteger, NSInteger))burstBlock
                        onPopup:(void (^)(NSString *, CGPoint))popupBlock {
    if (force.kind == SceneForceTornado) {
        if (!self.caughtInTornado && fabs(self.x - force.origin.x) >= force.radius * 1.15) return;
        if (!self.caughtInTornado) {
            self.caughtInTornado = YES;
            self.angryTimer = 5.0;
            if (popupBlock) popupBlock(@"🐙 NOOO! 🌪️", CGPointMake(self.x, self.y - 66.0));
        }
        CGFloat swirlX = force.origin.x + cos(force.spinPhase * 1.05 + 3.6) * 48.0;
        CGFloat swirlY = MAX(125.0, bounds.height * 0.45 + sin(force.spinPhase * 0.62 + 2.1) * 85.0);
        self.x += (swirlX - self.x) * MIN(1.0, dt * 7.5);
        self.x = MAX(45.0, MIN(bounds.width - 45.0, self.x));
        self.y += (swirlY - self.y) * MIN(1.0, dt * 4.5);
        self.dir = (sin(force.spinPhase * 1.05 + 3.6) >= 0.0) ? 1.0 : -1.0;
    } else if (force.kind == SceneForceSleighGust) {
        if (fabs(self.x - force.origin.x) < force.radius && self.angryTimer <= 0.1) {
            self.angryTimer = 3.0;
            if (popupBlock) popupBlock(@"🐙 Bah! 🎅", CGPointMake(self.x, self.y - 66.0));
        }
    }
}

- (void)releaseFromTornadoWithBounds:(CGSize)bounds
                          trackedMap:(NSDictionary<NSNumber *, TrackedWindow *> *)trackedMap {
    self.caughtInTornado = NO;
}

@end

