#import "WinterScene.h"
#import "WinterAudioEngine.h"
#import <stdlib.h>
#import <math.h>

static inline CGFloat wsRandUnit(void) {
    return (CGFloat)arc4random() / (CGFloat)UINT32_MAX;
}

static inline CGFloat wsRandRange(CGFloat lo, CGFloat hi) {
    return lo + wsRandUnit() * (hi - lo);
}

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
        if (self.state == CatStatePouncing || self.state == CatStateJumpingToLedge) return;
        BOOL sameLedge = (force.windowID == self.windowID) || (fabs(force.origin.y - self.y) < 30.0);
        if (!sameLedge) return;
        CGFloat ahead = (self.x - force.origin.x) * force.dir;
        if (ahead > -22.0 && ahead < force.radius) {
            self.dir = -force.dir;
            self.state = CatStatePouncing;
            self.vy = -275.0;
            self.stateTimer = 1.25;
            self.bubbleText = @"Hop! 🚜";
            self.bubbleTimer = 1.4;
            if (burstBlock) burstBlock(CGPointMake(self.x, self.y - 3.0), 7, self.windowID);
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

@implementation WinterScene {
    CGFloat _catPetTimer;
    CGFloat _catPurrCooldown;
    BOOL _catGrabPending;
    CGPoint _catGrabStart;
    CGPoint _catLastMouseForPet;
    BOOL _hasCatLastMouse;
    __weak GarlandString *_grabbedGarland;
    CGFloat _grabbedU;
    BOOL _grabIsPassive;
    CGPoint _grabInitialWinOrigin;
    CGFloat _grabLastSag;
    CGPoint _grabbedHandlePoint;
    BOOL _hasActiveGarlandMotion;
    CGFloat _fishSpawnTimer;
}

- (GarlandString *)grabbedGarland { return _grabbedGarland; }
- (CGPoint)grabbedHandlePoint { return _grabbedHandlePoint; }
- (BOOL)hasActiveGarlandMotion { return _hasActiveGarlandMotion; }

- (instancetype)initWithBounds:(CGSize)bounds isPrimary:(BOOL)isPrimary {
    self = [super init];
    if (self) {
        _bounds = bounds;
        _isPrimaryScreen = isPrimary;
        _time = 0.0;
        _treeHeight = 186.0;
        _treeX = MAX(115.0, bounds.width - 108.0);
        _treeBaseY = bounds.height;
        _treeSparkle = 0.0;

        _cat = [[SnowCat alloc] init];
        _cat.windowID = 0;
        _cat.x = MAX(120.0, bounds.width * 0.35);
        _cat.y = bounds.height;
        _cat.dir = 1.0;
        _cat.state = CatStateWalking;
        _cat.stateTimer = 4.0;
        _cat.hopCooldown = 4.5;
        _cat.blinkTimer = 2.5;
        _cat.earTwitchTimer = 3.5;
        _cat.ambientMoodTimer = 6.5;

        _plows = [NSMutableArray array];
        _helicopters = [NSMutableArray array];
        _snowmen = [NSMutableArray array];
        _rollingBall = [[RollingSnowball alloc] init];
        _thrownBalls = [NSMutableArray array];
        _splats = [NSMutableArray array];
        _popups = [NSMutableArray array];
        _customGarlands = [NSMutableArray array];
        _windowGarlands = [NSMutableDictionary dictionary];
        _frameGarlands = [NSMutableArray array];
        _treats = [NSMutableArray array];
        _fishItems = [NSMutableArray array];
        _patricks = [NSMutableArray array];
        _squidward = [[GrumpySquidward alloc] init];
        _squidward.x = MAX(120.0, bounds.width * 0.65);
        _squidward.y = bounds.height;
        _squidward.dir = -1.0;
        _squidward.stateTimer = 4.0;
        _squidward.grumbleCooldown = 5.0;
        _tornado = [[SnowTornado alloc] init];
        _explosionProgress = 0.0;
        _menuBarHeight = 25.0;
        [self buildMenuBarGarland];
        [self buildFrameGarlands];
    }
    return self;
}

- (void)buildMenuBarGarland {
    GarlandString *g = [[GarlandString alloc] init];
    g.windowID = 0;
    g.isMenuBar = YES;
    g.startPoint = CGPointMake(8.0, _menuBarHeight);
    g.endPoint = CGPointMake(_bounds.width - 8.0, _menuBarHeight);
    g.baseSag = 22.0;
    g.sag = 22.0;
    g.bulbs = [NSMutableArray array];
    NSInteger count = MAX(14, (NSInteger)(_bounds.width / 46.0));
    for (NSInteger i = 0; i < count; i++) {
        GarlandBulb *b = [[GarlandBulb alloc] init];
        b.u = ((CGFloat)i + 0.5) / (CGFloat)count;
        b.colorIndex = i % 5;
        [g.bulbs addObject:b];
    }
    _menuBarGarland = g;
}

- (void)buildFrameGarlands {
    [_frameGarlands removeAllObjects];
    // Left vertical swag & right vertical swag curving gently inward
    CGFloat topY = _menuBarHeight + 6.0;
    CGFloat botY = _bounds.height - 24.0;
    for (int side = 0; side < 2; side++) {
        GarlandString *g = [[GarlandString alloc] init];
        g.windowID = 0;
        g.isMenuBar = NO;
        CGFloat xEdge = (side == 0) ? 10.0 : (_bounds.width - 10.0);
        g.startPoint = CGPointMake(xEdge, topY);
        g.endPoint = CGPointMake(xEdge, botY);
        g.baseSag = 0.0;
        g.sag = 0.0;
        g.bulbs = [NSMutableArray array];
        NSInteger count = MAX(8, (NSInteger)((botY - topY) / 60.0));
        for (NSInteger i = 0; i < count; i++) {
            GarlandBulb *b = [[GarlandBulb alloc] init];
            b.u = ((CGFloat)i + 0.5) / (CGFloat)count;
            b.colorIndex = (i + side * 2) % 5;
            [g.bulbs addObject:b];
        }
        [_frameGarlands addObject:g];
    }
}

#pragma mark - Cat Interactive Actions

- (void)triggerCatJumpToWindowWithPhysics:(SnowPhysics *)physics {
    if (!_isPrimaryScreen) return;
    _cat.hopCooldown = 0.0;
    if (![self tryCatHopToAnotherSurfaceWithPhysics:physics]) {
        [self triggerCatHopWithPhysics:physics];
    }
}

- (void)triggerCatHopWithPhysics:(SnowPhysics *)physics {
    if (!_isPrimaryScreen) return;
    if (_cat.state != CatStateJumpingToLedge) {
        _cat.state = CatStatePouncing;
        _cat.vy = -195.0;
        _cat.stateTimer = 0.7;
        [self burstSnowAt:CGPointMake(_cat.x, _cat.y - 3.0) count:8 physics:physics windowID:_cat.windowID];
        [self addPopup:@"🐾" at:CGPointMake(_cat.x, _cat.y - 36.0)];
    }
}

- (void)dropCatTreatWithPhysics:(SnowPhysics *)physics {
    if (!_isPrimaryScreen) return;
    CatTreat *t = [[CatTreat alloc] init];
    t.windowID = _cat.windowID;
    CGFloat offset = (_cat.dir >= 0 ? 1.0 : -1.0) * wsRandRange(52.0, 108.0);
    CGFloat tx = MAX(60.0, MIN(_bounds.width - 60.0, _cat.x + offset));
    if (t.windowID != 0) {
        SnowDrift *d = physics.windowDrifts[@(t.windowID)];
        if (d) {
            tx = MAX(d.originX + 26.0, MIN(d.originX + d.width - 26.0, tx));
            t.offsetX = tx - d.originX;
        } else {
            // Even if snow is off, keep treat on the same ledge relative to cat!
            t.offsetX = _cat.offsetX + (tx - _cat.x);
        }
    }
    t.x = tx;
    t.y = MAX(32.0, _cat.y - 170.0);
    t.vy = 0.0;
    t.landed = NO;
    [_treats addObject:t];
}

- (BOOL)isHoldingOrGrabbingCat {
    return _catGrabPending || (_cat.state == CatStateCarried);
}

- (BOOL)tryBeginCatGrabAt:(CGPoint)pt settings:(SnowSettings *)settings {
    if (!_isPrimaryScreen || !settings.showCat) return NO;
    CGFloat dx = pt.x - _cat.x;
    CGFloat dy = pt.y - (_cat.y - 25.0);
    if (hypot(dx, dy) < 46.0) {
        _catGrabPending = YES;
        _catGrabStart = pt;
        return YES;
    }
    return NO;
}

- (void)updateCatCarryTo:(CGPoint)pt {
    if (!_catGrabPending && _cat.state != CatStateCarried) return;
    if (_catGrabPending) {
        if (hypot(pt.x - _catGrabStart.x, pt.y - _catGrabStart.y) < 8.0) {
            return;
        }
        _catGrabPending = NO;
        _cat.state = CatStateCarried;
        _cat.windowID = 0;
        _cat.vy = 0.0;
        _cat.bubbleText = @"Mrrp?!";
        _cat.bubbleTimer = 1.6;
        [[WinterAudioEngine shared] playCatMeow];
    }
    if (_cat.state == CatStateCarried) {
        CGFloat dx = pt.x - _cat.x;
        if (fabs(dx) > 3.0) _cat.dir = (dx >= 0.0) ? 1.0 : -1.0;
        _cat.x = MAX(36.0, MIN(_bounds.width - 36.0, pt.x));
        _cat.y = MAX(56.0, MIN(_bounds.height - 6.0, pt.y + 34.0));
    }
}

- (void)endCatCarryWithPhysics:(SnowPhysics *)physics settings:(SnowSettings *)settings {
    if (_catGrabPending) {
        // Quick click on the cat (not a drag) -> happy meow + purr + hop + heart!
        _catGrabPending = NO;
        [self handlePassiveClickAt:_catGrabStart physics:physics settings:settings];
        return;
    }
    if (_cat.state != CatStateCarried) return;

    // Drop the cat cleanly onto the nearest visible window/Dock ledge beneath the cursor, or screen bottom!
    NSInteger bestWinID = 0;
    CGFloat bestY = _bounds.height;
    CGFloat bestOffsetX = _cat.x;
    CGFloat catFootY = _cat.y;

    for (NSNumber *idNum in physics.orderedWindowIDs) {
        SnowDrift *d = physics.windowDrifts[idNum];
        if (!d || d.width < 60.0) continue;
        if (_cat.x < d.originX + 18.0 || _cat.x > d.originX + d.width - 18.0) continue;
        if (![d isVisibleAtScreenX:_cat.x]) continue;
        if (d.baseY >= catFootY - 22.0 && d.baseY < bestY) {
            bestY = d.baseY;
            bestWinID = idNum.integerValue;
            bestOffsetX = _cat.x - d.originX;
        }
    }

    _cat.windowID = bestWinID;
    _cat.offsetX = bestOffsetX;
    _cat.y = bestY;
    _cat.vy = 0.0;
    _cat.state = CatStateSitting;
    _cat.stateTimer = wsRandRange(2.0, 4.0);
    _cat.happyTimer = 1.6;
    _cat.bubbleText = @"🐾!";
    _cat.bubbleTimer = 1.4;
    [self burstSnowAt:CGPointMake(_cat.x, _cat.y - 2.0) count:8 physics:physics windowID:bestWinID];
}

- (void)handlePassiveClickAt:(CGPoint)pt physics:(SnowPhysics *)physics settings:(SnowSettings *)settings {
    // Click on the desktop cat -> meow + purr + happy eyes + hop + floating heart!
    if (!_isPrimaryScreen || !settings.showCat) return;
    CGFloat dx = pt.x - _cat.x;
    CGFloat dy = pt.y - (_cat.y - 25.0);
    if (hypot(dx, dy) < 46.0) {
        [[WinterAudioEngine shared] playCatMeow];
        [[WinterAudioEngine shared] playCatPurr];
        _catPurrCooldown = 3.0;
        _cat.happyTimer = 2.8;
        _cat.bubbleText = @"Meow~ ❤️";
        _cat.bubbleTimer = 2.4;
        [self addPopup:@"❤️" at:CGPointMake(_cat.x + wsRandRange(-12, 12), _cat.y - 60.0)];
        if (_cat.state != CatStateJumpingToLedge && _cat.state != CatStateCarried) {
            _cat.state = CatStatePouncing;
            _cat.vy = -135.0;
            _cat.stateTimer = 0.6;
        }
    }
}

#pragma mark - Snow Tornado & Snow Explosion

- (void)triggerSnowTornado {
    _tornado.active = YES;
    _tornado.age = 0.0;
    _tornado.duration = 7.5;
    _tornado.radius = 85.0;
    _tornado.spinPhase = 0.0;
    BOOL fromLeft = (arc4random() & 1) != 0;
    _tornado.x = fromLeft ? -40.0 : (_bounds.width + 40.0);
    _tornado.vx = (fromLeft ? 1.0 : -1.0) * ((_bounds.width + 80.0) / _tornado.duration);
}

- (void)triggerSnowExplosionWithPhysics:(SnowPhysics *)physics settings:(SnowSettings *)settings {
    _explosionProgress = 0.01;
    [physics triggerSnowExplosionWithSettings:settings];
}

- (void)summonPatrickWithPhysics:(SnowPhysics *)physics {
    PatrickDive *p = [[PatrickDive alloc] init];
    p.state = PatrickStateFalling;
    p.y = -45.0;
    p.vy = 120.0;
    p.spin = 0.0;
    p.stuckTimer = 14.0;

    SnowDrift *dockDrift = physics.windowDrifts[@(kDockWindowID)];
    if (dockDrift && wsRandUnit() < 0.45) {
        p.windowID = kDockWindowID;
        p.offsetX = wsRandRange(45.0, MAX(50.0, dockDrift.width - 45.0));
        p.x = dockDrift.originX + p.offsetX;
        p.targetY = dockDrift.baseY;
    } else if (physics.orderedWindowIDs.count > 0 && wsRandUnit() < 0.45) {
        NSNumber *winID = physics.orderedWindowIDs[arc4random_uniform((uint32_t)physics.orderedWindowIDs.count)];
        SnowDrift *d = physics.windowDrifts[winID];
        if (d && d.width > 110.0) {
            p.windowID = winID.integerValue;
            p.offsetX = wsRandRange(45.0, d.width - 45.0);
            p.x = d.originX + p.offsetX;
            p.targetY = d.baseY;
        } else {
            p.windowID = 0;
            p.x = wsRandRange(90.0, MAX(120.0, _bounds.width - 90.0));
            p.targetY = _bounds.height;
        }
    } else {
        p.windowID = 0;
        p.x = wsRandRange(90.0, MAX(120.0, _bounds.width - 90.0));
        p.targetY = _bounds.height;
    }

    [_patricks addObject:p];
    if (_patricks.count > 8) [_patricks removeObjectAtIndex:0];
}

- (void)collabPatrickOnSquidwardWithPhysics:(SnowPhysics *)physics settings:(SnowSettings *)settings {
    if (!_isPrimaryScreen) return;
    settings.showSquidward = YES;
    [settings save];
    _squidward.isStopped = YES;
    _squidward.stateTimer = 3.0;

    PatrickDive *p = [[PatrickDive alloc] init];
    p.state = PatrickStateFalling;
    p.y = -45.0;
    p.vy = 145.0;
    p.stuckTimer = 14.0;
    CGFloat tx = _squidward.x + _squidward.dir * 12.0;
    SnowDrift *dockDrift = physics.windowDrifts[@(kDockWindowID)];
    if (dockDrift && tx >= dockDrift.originX && tx <= dockDrift.originX + dockDrift.width) {
        p.windowID = kDockWindowID;
        p.offsetX = tx - dockDrift.originX;
        p.x = tx;
        p.targetY = dockDrift.baseY;
    } else {
        p.windowID = 0;
        p.x = MAX(60.0, MIN(_bounds.width - 60.0, tx));
        p.targetY = _bounds.height;
    }
    [_patricks addObject:p];
    if (_patricks.count > 8) [_patricks removeObjectAtIndex:0];
    [self addPopup:@"⭐️ Incoming, Squidward!" at:CGPointMake(_squidward.x, 86.0)];
}

- (void)triggerRandomSurpriseWithPhysics:(SnowPhysics *)physics settings:(SnowSettings *)settings {
    uint32_t roll = arc4random_uniform(5);
    CGPoint toastPt = CGPointMake(_bounds.width * 0.5, 92.0);

    if (roll == 0) {
        // Spawn 2 complete random snowmen!
        for (int k = 0; k < 2; k++) {
            Snowman *sm = [[Snowman alloc] init];
            sm.stage = 3;
            sm.r1 = wsRandRange(14.0, 20.0);
            sm.r2 = sm.r1 * 0.76;
            sm.r3 = sm.r2 * 0.76;
            sm.bounce = 1.0;
            sm.hatStyle = (NSInteger)arc4random_uniform(3);
            sm.scarfColorIndex = (NSInteger)arc4random_uniform(3);

            if (physics.orderedWindowIDs.count > 0 && wsRandUnit() < 0.6) {
                NSNumber *wid = physics.orderedWindowIDs[arc4random_uniform((uint32_t)physics.orderedWindowIDs.count)];
                SnowDrift *d = physics.windowDrifts[wid];
                if (d && d.width > 90.0) {
                    sm.windowID = wid.integerValue;
                    sm.offsetX = wsRandRange(36.0, d.width - 36.0);
                    sm.x = d.originX + sm.offsetX;
                    sm.baseY = d.baseY;
                } else {
                    sm.windowID = 0;
                    sm.x = wsRandRange(80.0, MAX(120.0, _bounds.width - 80.0));
                    sm.baseY = _bounds.height;
                }
            } else {
                sm.windowID = 0;
                sm.x = wsRandRange(80.0, MAX(120.0, _bounds.width - 80.0));
                sm.baseY = _bounds.height;
            }
            [_snowmen addObject:sm];
            [self burstSnowAt:CGPointMake(sm.x, sm.baseY - 22.0) count:16 physics:physics windowID:sm.windowID];
        }
        [self addPopup:@"🎲 Random: Wild Snowmen!" at:toastPt];
    } else if (roll == 1) {
        [self triggerSnowExplosionWithPhysics:physics settings:settings];
        [self addPopup:@"🎲 Random: Snow Explosion!" at:toastPt];
    } else if (roll == 2) {
        // Hang 2 extra festive garlands across windows or upper corners!
        CGFloat sagMult = (CGFloat)settings.garlandSag;
        for (int k = 0; k < 2; k++) {
            GarlandString *g = [[GarlandString alloc] init];
            g.bulbs = [NSMutableArray array];
            if (k == 0 && physics.orderedWindowIDs.count > 0) {
                NSNumber *wid = physics.orderedWindowIDs[arc4random_uniform((uint32_t)physics.orderedWindowIDs.count)];
                SnowDrift *d = physics.windowDrifts[wid];
                if (d && wid.integerValue != kDockWindowID && d.width > 120.0) {
                    g.windowID = wid.integerValue;
                    g.startOffset = CGPointMake(12.0, 2.0);
                    g.endOffset = CGPointMake(d.width - 12.0, 2.0);
                    g.startPoint = CGPointMake(d.originX + 12.0, d.baseY + 2.0);
                    g.endPoint = CGPointMake(d.originX + d.width - 12.0, d.baseY + 2.0);
                } else {
                    g.windowID = 0;
                    g.startPoint = CGPointMake(wsRandRange(20, _bounds.width * 0.35), wsRandRange(40, _bounds.height * 0.35));
                    g.endPoint = CGPointMake(wsRandRange(_bounds.width * 0.65, _bounds.width - 20), wsRandRange(40, _bounds.height * 0.35));
                }
            } else {
                g.windowID = 0;
                g.startPoint = CGPointMake(wsRandRange(15, _bounds.width * 0.4), wsRandRange(35, _bounds.height * 0.4));
                g.endPoint = CGPointMake(wsRandRange(_bounds.width * 0.55, _bounds.width - 15), wsRandRange(35, _bounds.height * 0.4));
            }
            CGFloat dist = hypot(g.endPoint.x - g.startPoint.x, g.endPoint.y - g.startPoint.y);
            g.baseSag = MIN(85.0, MAX(24.0, dist * 0.20));
            g.sag = MIN(120.0, g.baseSag * sagMult);
            NSInteger cnt = MAX(5, MIN(32, (NSInteger)(dist / 32.0)));
            for (NSInteger bIdx = 0; bIdx < cnt; bIdx++) {
                GarlandBulb *b = [[GarlandBulb alloc] init];
                b.u = ((CGFloat)bIdx + 0.5) / (CGFloat)cnt;
                b.colorIndex = bIdx % 5;
                [g.bulbs addObject:b];
            }
            [_customGarlands addObject:g];
        }
        [self addPopup:@"🎲 Random: Extra Garlands!" at:toastPt];
    } else if (roll == 3) {
        [self triggerSnowTornado];
        [self addPopup:@"🎲 Random: Snow Tornado!" at:toastPt];
    } else {
        [self launchPlowsWithPhysics:physics];
        [self addPopup:@"🎲 Random: Snowplow Fleet!" at:toastPt];
    }
}

- (void)resetSceneWithPhysics:(SnowPhysics *)physics {
    [physics clearAllSnow];
    [self clearSnowmenWithPhysics:physics burst:NO];
    [self clearCustomGarlands];
    [_plows removeAllObjects];
    [_helicopters removeAllObjects];
    [_patricks removeAllObjects];
    [_treats removeAllObjects];
    [self resetSnowballGame];
    _tornado.active = NO;
    _cat.caughtInTornado = NO;
    _squidward.caughtInTornado = NO;
    _explosionProgress = 0.0;
}

#pragma mark - Interactive Garland Hanging & Pull-Down Stretching

- (GarlandString *)findGarlandNearPoint:(CGPoint)pt
                                maxDist:(CGFloat)maxDist
                               settings:(SnowSettings *)settings
                                   outU:(CGFloat *)outU {
    NSMutableArray<GarlandString *> *candidates = [NSMutableArray array];
    BOOL showTop = (settings.garlandPreset == GarlandPresetTopBar ||
                    settings.garlandPreset == GarlandPresetTopAndWindows ||
                    settings.garlandPreset == GarlandPresetFrame);
    if (showTop && _menuBarGarland) [candidates addObject:_menuBarGarland];
    if (settings.garlandPreset == GarlandPresetFrame) {
        [candidates addObjectsFromArray:_frameGarlands];
    }
    [candidates addObjectsFromArray:_customGarlands];
    [candidates addObjectsFromArray:_windowGarlands.allValues];

    GarlandString *best = nil;
    CGFloat bestDist = maxDist;
    CGFloat bestU = 0.5;

    for (GarlandString *g in candidates) {
        for (int step = 1; step <= 24; step++) {
            CGFloat u = (CGFloat)step / 25.0;
            CGPoint p = [g pointAtU:u];
            // Include bulb hanging ~8px below the wire
            CGFloat d = MIN(hypot(pt.x - p.x, pt.y - p.y), hypot(pt.x - p.x, pt.y - (p.y + 8.0)));
            if (d < bestDist) {
                bestDist = d;
                best = g;
                bestU = u;
            }
        }
    }
    if (outU) *outU = bestU;
    return best;
}

- (void)applyPullToGarland:(GarlandString *)g atPoint:(CGPoint)pt settings:(SnowSettings *)settings {
    if (!g) return;
    CGFloat u = MAX(0.18, MIN(0.82, _grabbedU));
    CGFloat denom = MAX(0.35, 4.0 * u * (1.0 - u));
    CGFloat linX = g.startPoint.x + (g.endPoint.x - g.startPoint.x) * u;
    CGFloat linY = g.startPoint.y + (g.endPoint.y - g.startPoint.y) * u;
    CGFloat sagMult = (CGFloat)settings.garlandSag;
    CGFloat baseS = g.baseSag * sagMult;

    CGFloat desiredSag = (pt.y - linY) / denom;
    // Clamp stretch cleanly between subtle curve (4px) and dramatic pull-down (up to 65% screen height)
    CGFloat maxStretchSag = MAX(220.0, _bounds.height * 0.65);
    desiredSag = MAX(4.0, MIN(maxStretchSag, desiredSag));

    CGFloat deltaSag = desiredSag - _grabLastSag;
    _grabLastSag = desiredSag;

    g.userStretch = desiredSag - baseS;
    g.sag = desiredSag;
    g.springOffset = 0.0;
    g.springVel = MAX(-260.0, MIN(260.0, deltaSag * 18.0));

    CGFloat dx = (pt.x - linX) / denom;
    g.pullX = MAX(-150.0, MIN(150.0, dx * 0.65));
    g.pullVelX = 0.0;

    // Excite nearby bulbs slightly as the cord stretches
    for (GarlandBulb *b in g.bulbs) {
        CGFloat distU = fabs(b.u - u);
        if (distU < 0.25) {
            b.swayVel = MAX(-8.0, MIN(8.0, b.swayVel + (deltaSag > 0 ? 0.14 : -0.14) * (1.0 - distU * 4.0)));
        }
    }
    _grabbedHandlePoint = [g pointAtU:u];
    _hasActiveGarlandMotion = YES;
}

- (void)releaseGrabbedGarland {
    GarlandString *g = _grabbedGarland;
    if (!g) return;
    g.isBeingPulled = NO;
    g.springVel += (g.springVel >= 0 ? 42.0 : -42.0);
    _grabbedGarland = nil;
    _grabIsPassive = NO;
}

- (BOOL)tryBeginPassiveGarlandPullAt:(CGPoint)pt settings:(SnowSettings *)settings {
    if (!settings.isEnabled) return NO;
    CGFloat hitU = 0.5;
    GarlandString *hit = [self findGarlandNearPoint:pt maxDist:24.0 settings:settings outU:&hitU];
    if (!hit) return NO;
    _grabbedGarland = hit;
    _grabbedU = hitU;
    _grabIsPassive = YES;
    _grabInitialWinOrigin = hit.startPoint;
    _grabLastSag = hit.sag;
    hit.isBeingPulled = YES;
    _grabbedHandlePoint = [hit pointAtU:hitU];
    _hasActiveGarlandMotion = YES;
    return YES;
}

- (void)updatePassiveGarlandPullTo:(CGPoint)pt settings:(SnowSettings *)settings {
    GarlandString *g = _grabbedGarland;
    if (!g || !_grabIsPassive) return;
    // If this is a window-attached garland and the user is actually dragging the window itself, abort stretch!
    if (g.windowID != 0) {
        if (hypot(g.startPoint.x - _grabInitialWinOrigin.x, g.startPoint.y - _grabInitialWinOrigin.y) > 4.0) {
            g.isBeingPulled = NO;
            _grabbedGarland = nil;
            _grabIsPassive = NO;
            return;
        }
    }
    [self applyPullToGarland:g atPoint:pt settings:settings];
}

- (void)endPassiveGarlandPull {
    if (_grabIsPassive) {
        [self releaseGrabbedGarland];
    }
}

- (void)beginGarlandAt:(CGPoint)pt {
    SnowSettings *settings = [SnowSettings shared];
    CGFloat hitU = 0.5;
    GarlandString *hit = [self findGarlandNearPoint:pt maxDist:32.0 settings:settings outU:&hitU];
    if (hit) {
        _grabbedGarland = hit;
        _grabbedU = hitU;
        _grabIsPassive = NO;
        _grabLastSag = hit.sag;
        hit.isBeingPulled = YES;
        _grabbedHandlePoint = [hit pointAtU:hitU];
        _hasActiveGarlandMotion = YES;
        return;
    }

    GarlandString *g = [[GarlandString alloc] init];
    g.windowID = 0;
    g.isMenuBar = NO;
    g.startPoint = pt;
    g.endPoint = pt;
    g.sag = 12.0;
    g.bulbs = [NSMutableArray array];
    _previewGarland = g;
}

- (void)updateGarlandPreviewTo:(CGPoint)pt {
    if (_grabbedGarland) {
        [self applyPullToGarland:_grabbedGarland atPoint:pt settings:[SnowSettings shared]];
        return;
    }
    if (!_previewGarland) return;
    _previewGarland.endPoint = pt;
    CGFloat dist = hypot(pt.x - _previewGarland.startPoint.x, pt.y - _previewGarland.startPoint.y);
    // Natural, cozy deeper droop for custom hand-hung garlands
    CGFloat sagMult = (CGFloat)[SnowSettings shared].garlandSag;
    _previewGarland.baseSag = MIN(92.0, MAX(22.0, dist * 0.22));
    _previewGarland.sag = MIN(125.0, _previewGarland.baseSag * sagMult);
    NSInteger targetCount = MAX(3, MIN(40, (NSInteger)(dist / 30.0)));
    if ((NSInteger)_previewGarland.bulbs.count != targetCount) {
        [_previewGarland.bulbs removeAllObjects];
        for (NSInteger i = 0; i < targetCount; i++) {
            GarlandBulb *b = [[GarlandBulb alloc] init];
            b.u = ((CGFloat)i + 0.5) / (CGFloat)targetCount;
            b.colorIndex = i % 5;
            [_previewGarland.bulbs addObject:b];
        }
    }
}

- (void)finishGarlandAt:(CGPoint)pt physics:(SnowPhysics *)physics {
    if (_grabbedGarland) {
        [self releaseGrabbedGarland];
        return;
    }
    if (!_previewGarland) return;
    [self updateGarlandPreviewTo:pt];
    CGFloat dist = hypot(pt.x - _previewGarland.startPoint.x, pt.y - _previewGarland.startPoint.y);
    if (dist >= 36.0) {
        // Check if endpoints are near a window top edge so the garland rides with that window!
        CGPoint s = _previewGarland.startPoint;
        CGPoint e = _previewGarland.endPoint;
        for (NSNumber *idNum in physics.orderedWindowIDs) {
            SnowDrift *d = physics.windowDrifts[idNum];
            if (!d) continue;
            BOOL sNear = (s.x >= d.originX - 18 && s.x <= d.originX + d.width + 18 && fabs(s.y - d.baseY) < 36.0);
            BOOL eNear = (e.x >= d.originX - 18 && e.x <= d.originX + d.width + 18 && fabs(e.y - d.baseY) < 36.0);
            if (sNear && eNear) {
                _previewGarland.windowID = idNum.integerValue;
                _previewGarland.startOffset = CGPointMake(s.x - d.originX, s.y - d.baseY);
                _previewGarland.endOffset = CGPointMake(e.x - d.originX, e.y - d.baseY);
                break;
            }
        }
        [_customGarlands addObject:_previewGarland];
    }
    _previewGarland = nil;
}

- (void)cancelGarlandPreview {
    [self releaseGrabbedGarland];
    _previewGarland = nil;
}

- (void)clearCustomGarlands {
    [self releaseGrabbedGarland];
    [_customGarlands removeAllObjects];
    _previewGarland = nil;
    if (_menuBarGarland) {
        _menuBarGarland.userStretch = 0.0;
        _menuBarGarland.springOffset = 0.0;
        _menuBarGarland.springVel = 0.0;
        _menuBarGarland.pullX = 0.0;
        _menuBarGarland.pullVelX = 0.0;
    }
    for (GarlandString *wg in _windowGarlands.allValues) {
        wg.userStretch = 0.0;
        wg.springOffset = 0.0;
        wg.springVel = 0.0;
        wg.pullX = 0.0;
        wg.pullVelX = 0.0;
    }
    for (GarlandString *fg in _frameGarlands) {
        fg.userStretch = 0.0;
        fg.springOffset = 0.0;
        fg.springVel = 0.0;
        fg.pullX = 0.0;
        fg.pullVelX = 0.0;
    }
}

#pragma mark - Snowplows

- (void)launchPlowsWithPhysics:(SnowPhysics *)physics {
    // 1. Shake snow off all upper app windows so it cascades down to the Dock & screen bottom with matching volume!
    [physics shakeUpperWindowsToBottom];

    // 2. Fly a winter rescue helicopter in from off-screen to blow snow off the Dock with rotor downwash!
    SnowDrift *dockDrift = physics.windowDrifts[@(kDockWindowID)];
    if (dockDrift && _helicopters.count == 0) {
        SnowHelicopter *h = [[SnowHelicopter alloc] init];
        h.dir = 1.0;
        h.x = -165.0;
        h.cruiseY = MAX(65.0, dockDrift.baseY - 195.0);
        h.hoverY = MAX(55.0, dockDrift.baseY - 76.0);
        h.y = h.cruiseY;
        h.dockMinX = dockDrift.originX;
        h.dockMaxX = dockDrift.originX + dockDrift.width;
        h.speed = 165.0;
        h.rotorPhase = 0.0;
        h.bobPhase = 0.0;
        h.beaconPhase = 0.0;
        h.downwashStrength = 0.0;
        [_helicopters addObject:h];
    }

    // 3. Launch the snowplow cleanly from off-screen along the bottom of the screen!
    if (![self hasPlowOnWindowID:0]) {
        SnowPlow *p = [[SnowPlow alloc] init];
        p.windowID = 0;
        p.dir = 1.0;
        p.minX = 0.0;
        p.maxX = _bounds.width;
        p.offsetX = -45.0;
        p.x = -45.0;
        p.baseY = _bounds.height;
        p.speed = 148.0;
        p.bladeScale = 1.0 + MIN(1.0, MAX(0.0, ([physics.bottomDrift maxCurrentHeight] - 12.0) / 80.0));
        [_plows addObject:p];
    }
}

- (BOOL)hasPlowOnWindowID:(NSInteger)winID {
    for (SnowPlow *p in _plows) {
        if (p.windowID == winID && !p.finished) return YES;
    }
    return NO;
}

#pragma mark - Rolling Snowman Builder

- (void)beginRollingSnowballAt:(CGPoint)pt physics:(SnowPhysics *)physics {
    _rollingBall.active = YES;
    _rollingBall.x = pt.x;
    _rollingBall.y = pt.y;
    _rollingBall.lastX = pt.x;
    _rollingBall.lastY = pt.y;
    _rollingBall.radius = 7.0;
    _rollingBall.rotation = 0.0;
    _rollingBall.rolledDistance = 0.0;
    _rollingBall.hasFace = (_activeSculptSnowman && _activeSculptSnowman.stage == 2);
}

- (void)continueRollingSnowballTo:(CGPoint)pt physics:(SnowPhysics *)physics {
    if (!_rollingBall.active) return;

    CGFloat dx = pt.x - _rollingBall.lastX;
    CGFloat dy = pt.y - _rollingBall.lastY;
    CGFloat dist = hypot(dx, dy);
    _rollingBall.x = pt.x;
    _rollingBall.y = pt.y;
    _rollingBall.lastX = pt.x;
    _rollingBall.lastY = pt.y;

    if (dist > 0.5) {
        // Scoop real snow from any drift under the cursor!
        CGFloat scooped = [physics scoopSnowAt:pt radius:_rollingBall.radius + 10.0];
        _rollingBall.rolledDistance += dist + scooped * 6.5;
        CGFloat maxR = 23.0;
        if (_activeSculptSnowman) {
            if (_activeSculptSnowman.stage == 1) maxR = MAX(10.0, _activeSculptSnowman.r1 * 0.80);
            else if (_activeSculptSnowman.stage == 2) maxR = MAX(8.5, _activeSculptSnowman.r2 * 0.78);
        }
        _rollingBall.radius = MIN(maxR, 7.0 + _rollingBall.rolledDistance * 0.055);
        _rollingBall.rotation += (dx >= 0 ? 1.0 : -1.0) * (dist / MAX(6.0, _rollingBall.radius));

        // Kick up snow puffs while rolling!
        if (scooped > 0.2 || wsRandUnit() < 0.35) {
            [physics spawnClumpAt:CGPointMake(pt.x + wsRandRange(-6, 6), pt.y + _rollingBall.radius * 0.5)
                         velocity:CGVectorMake(-dx * 4.0 + wsRandRange(-35, 35), -wsRandRange(25, 70))
                             size:wsRandRange(1.8, 3.4)
                   ignoreWindowID:0];
        }
    }
}

- (BOOL)finishRollingSnowballAt:(CGPoint)pt physics:(SnowPhysics *)physics {
    CGFloat rolledR = _rollingBall.active ? _rollingBall.radius : 14.0;
    BOOL wasDragged = (_rollingBall.active && _rollingBall.rolledDistance > 20.0);
    _rollingBall.active = NO;

    // If we have an active incomplete snowman, stack the rolled ball onto it!
    if (_activeSculptSnowman && _activeSculptSnowman.stage < 3) {
        _activeSculptSnowman.stage += 1;
        if (_activeSculptSnowman.stage == 2) {
            _activeSculptSnowman.r2 = wasDragged ? MAX(9.5, MIN(_activeSculptSnowman.r1 * 0.82, rolledR)) : (_activeSculptSnowman.r1 * 0.76);
        } else {
            _activeSculptSnowman.r3 = wasDragged ? MAX(7.5, MIN(_activeSculptSnowman.r2 * 0.80, rolledR)) : (_activeSculptSnowman.r2 * 0.76);
        }
        _activeSculptSnowman.bounce = 1.0;
        [self burstSnowAt:CGPointMake(_activeSculptSnowman.x, _activeSculptSnowman.baseY - _activeSculptSnowman.stage * 18.0)
                    count:14
                  physics:physics
                 windowID:_activeSculptSnowman.windowID];
        if (_activeSculptSnowman.stage >= 3) {
            _activeSculptSnowman = nil;
            return YES;
        }
        return NO;
    }

    // Start a new snowman base snapped to nearest window top edge or bottom of screen
    NSInteger targetWinID = 0;
    CGFloat targetOffsetX = pt.x;
    CGFloat targetBaseY = _bounds.height;
    CGFloat bestDist = 64.0;

    for (NSNumber *idNum in physics.orderedWindowIDs) {
        SnowDrift *drift = physics.windowDrifts[idNum];
        if (!drift) continue;
        if (pt.x >= drift.originX + 20.0 && pt.x <= drift.originX + drift.width - 20.0) {
            CGFloat dy = fabs(pt.y - drift.baseY);
            if (dy < bestDist && [drift isVisibleAtScreenX:pt.x]) {
                bestDist = dy;
                targetWinID = idNum.integerValue;
                targetOffsetX = pt.x - drift.originX;
                targetBaseY = drift.baseY;
            }
        }
    }

    Snowman *sm = [[Snowman alloc] init];
    sm.windowID = targetWinID;
    sm.offsetX = targetOffsetX;
    sm.x = pt.x;
    sm.baseY = targetBaseY;
    sm.stage = 1;
    sm.r1 = wasDragged ? MAX(13.0, MIN(24.0, rolledR)) : 16.5;
    sm.r2 = sm.r1 * 0.76;
    sm.r3 = sm.r2 * 0.76;
    sm.bounce = 1.0;
    sm.hatStyle = (NSInteger)(arc4random() % 3);
    sm.scarfColorIndex = (NSInteger)(arc4random() % 3);

    [_snowmen addObject:sm];
    _activeSculptSnowman = sm;

    [self burstSnowAt:CGPointMake(sm.x, sm.baseY - sm.r1) count:12 physics:physics windowID:targetWinID];
    return NO;
}

- (void)cancelIncompleteSculpt {
    _rollingBall.active = NO;
    _activeSculptSnowman = nil;
}

- (void)clearSnowmenWithPhysics:(SnowPhysics *)physics burst:(BOOL)burst {
    if (burst && physics) {
        for (Snowman *sm in _snowmen) {
            [self burstSnowAt:CGPointMake(sm.x, sm.baseY - 28.0) count:24 physics:physics windowID:0];
        }
    }
    [_snowmen removeAllObjects];
    _activeSculptSnowman = nil;
    _rollingBall.active = NO;
}

#pragma mark - Snowball Fight Mini-Game

- (void)throwSnowballTo:(CGPoint)target {
    ThrownSnowball *tb = [[ThrownSnowball alloc] init];
    CGFloat startX = _bounds.width * 0.5 + (target.x - _bounds.width * 0.5) * 0.25;
    tb.start = CGPointMake(startX, _bounds.height + 24.0);
    tb.target = target;
    tb.progress = 0.0;
    tb.duration = 0.30;
    [_thrownBalls addObject:tb];
}

- (void)catReactWithBubble:(NSString *)text happy:(BOOL)happy {
    if (!_isPrimaryScreen) return;
    _cat.bubbleText = text;
    _cat.bubbleTimer = 2.6;
    if (happy) {
        _cat.happyTimer = 2.8;
        [self addPopup:@"❤️" at:CGPointMake(_cat.x + wsRandRange(-10, 10), _cat.y - 56.0)];
    }
}

- (void)startCatchFishGame {
    if (!_isPrimaryScreen) return;
    _fishGameActive = YES;
    _fishGameFinished = NO;
    _fishGameTimeLeft = 30.0;
    _fishGameScore = 0;
    _fishGameCombo = 0;
    _fishSpawnTimer = 0.25;
    [_fishItems removeAllObjects];
    _cat.state = CatStateWalking;
    _cat.bubbleText = @"Catch 🐟!";
    _cat.bubbleTimer = 1.8;
}

- (void)stopCatchFishGame {
    _fishGameActive = NO;
    _fishGameFinished = NO;
    [_fishItems removeAllObjects];
}

- (void)resetSnowballGame {
    _snowballScore = 0;
    _snowballHits = 0;
    [_thrownBalls removeAllObjects];
    [_splats removeAllObjects];
    [_popups removeAllObjects];
}

- (void)addPopup:(NSString *)text at:(CGPoint)pt {
    FloatingPopup *p = [[FloatingPopup alloc] init];
    p.text = text;
    p.x = pt.x;
    p.y = pt.y;
    p.age = 0.0;
    [_popups addObject:p];
}

- (void)handleSnowballImpactAt:(CGPoint)pt physics:(SnowPhysics *)physics settings:(SnowSettings *)settings {
    // Spawn splat
    SnowSplat *sp = [[SnowSplat alloc] init];
    sp.x = pt.x;
    sp.y = pt.y;
    sp.radius = wsRandRange(14.0, 21.0);
    sp.age = 0.0;
    sp.maxAge = 6.0;
    sp.seed = wsRandRange(0.0, 100.0);
    [_splats addObject:sp];
    if (_splats.count > 28) {
        [_splats removeObjectAtIndex:0];
    }

    [self burstSnowAt:pt count:16 physics:physics windowID:0];

    // Check hits against targets!
    BOOL scored = NO;

    // 1. Cat hit (playful hop!)
    if (_isPrimaryScreen && settings.showCat) {
        CGFloat dx = pt.x - _cat.x;
        CGFloat dy = pt.y - (_cat.y - 16.0);
        if (hypot(dx, dy) < 34.0) {
            _snowballScore += 20;
            _snowballHits += 1;
            scored = YES;
            [[WinterAudioEngine shared] playCatMeow];
            [self addPopup:@"+20 🐱 Meow!" at:CGPointMake(pt.x, pt.y - 16)];
            if (_cat.state != CatStateJumpingToLedge) {
                _cat.state = CatStatePouncing;
                _cat.vy = -190.0;
                _cat.dir = (dx >= 0) ? -1.0 : 1.0;
                _cat.stateTimer = 0.7;
            }
        }
    }

    // 2. Snowman hit — gradual destruction (hat -> head -> torso -> collapse!)
    if (!scored) {
        for (NSInteger idx = (NSInteger)_snowmen.count - 1; idx >= 0; idx--) {
            Snowman *sm = _snowmen[(NSUInteger)idx];
            CGFloat totalH = sm.r1 * 2.0 + (sm.stage >= 2 ? sm.r2 * 1.7 : 0) + (sm.stage >= 3 ? sm.r3 * 1.7 : 0);
            if (fabs(pt.x - sm.x) < sm.r1 + 14.0 && pt.y <= sm.baseY + 8.0 && pt.y >= sm.baseY - totalH - 14.0) {
                sm.bounce = 1.0;
                _snowballHits += 1;
                scored = YES;
                if (sm.stage >= 3 && !sm.hatKnockedOff) {
                    sm.hatKnockedOff = YES;
                    _snowballScore += 10;
                    [self addPopup:@"+10 🎩 Hat off!" at:CGPointMake(pt.x, pt.y - 16)];
                    [self burstSnowAt:pt count:16 physics:physics windowID:sm.windowID];
                } else if (sm.stage >= 3) {
                    sm.stage = 2;
                    _snowballScore += 15;
                    [self addPopup:@"+15 ⛄️ Headshot!" at:CGPointMake(pt.x, pt.y - 16)];
                    [self burstSnowAt:pt count:22 physics:physics windowID:sm.windowID];
                } else if (sm.stage == 2) {
                    sm.stage = 1;
                    _snowballScore += 15;
                    [self addPopup:@"+15 ⛄️ Crumbling!" at:CGPointMake(pt.x, pt.y - 16)];
                    [self burstSnowAt:pt count:24 physics:physics windowID:sm.windowID];
                } else {
                    _snowballScore += 25;
                    [self addPopup:@"+25 💥 Timber!" at:CGPointMake(pt.x, pt.y - 16)];
                    [self burstSnowAt:CGPointMake(sm.x, sm.baseY - sm.r1) count:34 physics:physics windowID:sm.windowID];
                    if (_activeSculptSnowman == sm) _activeSculptSnowman = nil;
                    [_snowmen removeObjectAtIndex:(NSUInteger)idx];
                }
                break;
            }
        }
    }

    // 3. Snowplow hit
    if (!scored) {
        for (SnowPlow *p in _plows) {
            if (fabs(pt.x - p.x) < 34.0 && pt.y <= p.baseY + 6.0 && pt.y >= p.baseY - 34.0) {
                _snowballScore += 15;
                _snowballHits += 1;
                scored = YES;
                [self addPopup:@"+15 🚜 Honk!" at:CGPointMake(pt.x, pt.y - 18)];
                p.bladeSnowLoad = MIN(14.0, p.bladeSnowLoad + 6.0);
                break;
            }
        }
    }

    // 4. Christmas Tree hit
    if (!scored && _isPrimaryScreen && settings.showTree) {
        if (fabs(pt.x - _treeX) < 62.0 && pt.y <= _treeBaseY && pt.y >= _treeBaseY - _treeHeight) {
            _snowballScore += 5;
            _snowballHits += 1;
            scored = YES;
            _treeSparkle = 1.0;
            [self addPopup:@"+5 🎄" at:CGPointMake(pt.x, pt.y - 16)];
            [self burstSnowAt:pt count:14 physics:physics windowID:0];
        }
    }

    if (scored) {
        NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
        if (_snowballScore > [d integerForKey:@"solstice_snowball_best_score"]) {
            [d setInteger:_snowballScore forKey:@"solstice_snowball_best_score"];
        }
    }

    // 5. Add a little snow if hitting near a window edge
    for (NSNumber *idNum in physics.orderedWindowIDs) {
        SnowDrift *drift = physics.windowDrifts[idNum];
        if (!drift) continue;
        if (pt.x >= drift.originX && pt.x <= drift.originX + drift.width && fabs(pt.y - drift.baseY) < 28.0) {
            [drift addSnowAtScreenX:pt.x amount:8.0 maxHeight:(CGFloat)settings.maxDriftHeight];
            break;
        }
    }
}

#pragma mark - Helpers

- (void)burstSnowAt:(CGPoint)pos count:(NSInteger)count physics:(SnowPhysics *)physics windowID:(NSInteger)winID {
    for (NSInteger i = 0; i < count; i++) {
        CGFloat vx = wsRandRange(-115.0, 115.0);
        CGFloat vy = wsRandRange(-160.0, -30.0);
        CGFloat r = wsRandRange(2.4, 5.2);
        [physics spawnClumpAt:CGPointMake(pos.x + wsRandRange(-12, 12), pos.y + wsRandRange(-12, 8))
                     velocity:CGVectorMake(vx, vy)
                         size:r
               ignoreWindowID:winID];
    }
}

#pragma mark - Main Step

- (void)stepWithDeltaTime:(CGFloat)dt
                  physics:(SnowPhysics *)physics
                  tracked:(NSArray<TrackedWindow *> *)tracked
               mouseLocal:(CGPoint)mouseLocal
                 hasMouse:(BOOL)hasMouse
                 settings:(SnowSettings *)settings {
    CGFloat clampedDt = MIN(0.05, MAX(0.001, dt));
    _time += clampedDt;
    _lastMouseLocal = mouseLocal;
    _hasLastMouse = hasMouse;
    if (_treeSparkle > 0.0) {
        _treeSparkle = MAX(0.0, _treeSparkle - clampedDt * 1.4);
    }

    NSMutableDictionary<NSNumber *, TrackedWindow *> *trackedMap = [NSMutableDictionary dictionaryWithCapacity:tracked.count];
    for (TrackedWindow *tw in tracked) {
        trackedMap[@(tw.windowID)] = tw;
    }

    // 1. Update cat & treats (primary screen only)
    if (_isPrimaryScreen && settings.showCat) {
        [self stepTreatsWithDt:clampedDt physics:physics trackedMap:trackedMap];
        [self stepCatWithDt:clampedDt physics:physics trackedMap:trackedMap mouseLocal:mouseLocal hasMouse:hasMouse settings:settings];
        if (_fishGameActive) {
            [self stepFishArcadeWithDt:clampedDt mouseLocal:mouseLocal hasMouse:hasMouse physics:physics trackedMap:trackedMap];
        }
    }

    // 2. Update snowplows
    for (NSInteger i = (NSInteger)_plows.count - 1; i >= 0; i--) {
        SnowPlow *p = _plows[(NSUInteger)i];
        p.wheelPhase += p.dir * p.speed * clampedDt * 0.25;
        p.beaconPhase += clampedDt * 9.0;

        SnowDrift *targetDrift = nil;
        if (p.windowID == 0) {
            targetDrift = physics.bottomDrift;
            p.minX = 0.0;
            p.maxX = _bounds.width;
            p.baseY = _bounds.height;
            p.offsetX += p.dir * p.speed * clampedDt;
            p.x = p.offsetX;
        } else {
            targetDrift = physics.windowDrifts[@(p.windowID)];
            if (!targetDrift) {
                p.finished = YES;
            } else {
                p.minX = targetDrift.originX;
                p.maxX = targetDrift.originX + targetDrift.width;
                p.baseY = targetDrift.baseY;
                p.offsetX += p.dir * p.speed * clampedDt;
                p.x = targetDrift.originX + p.offsetX;
            }
        }

        if (!p.finished && targetDrift) {
            CGFloat aheadX = p.x + p.dir * (34.0 + (p.bladeScale - 1.0) * 8.0);
            CGFloat snowDepth = MAX([targetDrift heightAtScreenX:aheadX], [targetDrift maxCurrentHeight] * 0.78);
            CGFloat targetScale = 1.0 + MIN(1.0, MAX(0.0, (snowDepth - 12.0) / 80.0));
            if (p.bladeScale < 1.0) p.bladeScale = 1.0;
            p.bladeScale += (targetScale - p.bladeScale) * MIN(1.0, clampedDt * 4.5);
            p.bladeScale = MAX(1.0, MIN(2.0, p.bladeScale));

            CGFloat bladeX = p.x + p.dir * (30.0 + (p.bladeScale - 1.0) * 7.5);
            CGFloat cleared = [physics plowDrift:targetDrift atX:bladeX width:24.0 * p.bladeScale direction:p.dir windowID:p.windowID];
            // Accumulate pushed snow into a steadily growing rolling snowball in front of the blade!
            if (cleared > 0.05) {
                p.bladeSnowLoad = MIN(26.0, p.bladeSnowLoad + cleared * 0.16);
            }
        }

        if ((p.dir > 0 && p.x > p.maxX + 42.0) || (p.dir < 0 && p.x < p.minX - 42.0)) {
            if (p.bladeSnowLoad > 2.0) {
                [self burstSnowAt:CGPointMake(p.x + p.dir * 26.0, p.baseY - 12.0)
                            count:MIN(32, (NSInteger)(p.bladeSnowLoad * 1.4))
                          physics:physics
                         windowID:p.windowID];
            }
            p.finished = YES;
        }

        if (p.finished) {
            [_plows removeObjectAtIndex:(NSUInteger)i];
        }
    }

    // 2.5. Update winter rescue helicopters sweeping over the Dock!
    SnowDrift *dockDrift = physics.windowDrifts[@(kDockWindowID)];
    for (NSInteger i = (NSInteger)_helicopters.count - 1; i >= 0; i--) {
        SnowHelicopter *h = _helicopters[(NSUInteger)i];
        h.rotorPhase += clampedDt * 42.0;
        h.bobPhase += clampedDt * 4.5;
        h.beaconPhase += clampedDt * 10.0;

        if (dockDrift) {
            h.dockMinX = dockDrift.originX;
            h.dockMaxX = dockDrift.originX + dockDrift.width;
            h.hoverY = MAX(55.0, dockDrift.baseY - 76.0);
        }

        BOOL overDockZone = (h.x >= h.dockMinX - 85.0 && h.x <= h.dockMaxX + 85.0);
        CGFloat targetSpd = overDockZone ? 145.0 : 215.0;
        h.speed += (targetSpd - h.speed) * MIN(1.0, clampedDt * 4.0);
        h.x += h.dir * h.speed * clampedDt;

        CGFloat goalY = overDockZone ? (h.hoverY + sin(h.bobPhase) * 3.5) : h.cruiseY;
        h.y += (goalY - h.y) * MIN(1.0, clampedDt * 4.2);

        CGFloat targetWash = (h.x >= h.dockMinX - 24.0 && h.x <= h.dockMaxX + 24.0) ? 1.0 : 0.0;
        h.downwashStrength += (targetWash - h.downwashStrength) * MIN(1.0, clampedDt * 6.0);

        if (dockDrift && h.downwashStrength > 0.30) {
            [physics plowDrift:dockDrift atX:h.x width:72.0 direction:h.dir windowID:kDockWindowID];
        }

        if ((h.dir > 0 && h.x > _bounds.width + 190.0) || (h.dir < 0 && h.x < -190.0)) {
            [_helicopters removeObjectAtIndex:(NSUInteger)i];
        }
    }

    // 3. Update snowmen
    for (NSInteger i = (NSInteger)_snowmen.count - 1; i >= 0; i--) {
        Snowman *sm = _snowmen[(NSUInteger)i];
        if (sm.destroyedByForce) {
            if (_activeSculptSnowman == sm) _activeSculptSnowman = nil;
            [_snowmen removeObjectAtIndex:(NSUInteger)i];
            continue;
        }
        if (sm.bounce > 0.0) {
            sm.bounce = MAX(0.0, sm.bounce - clampedDt * 3.5);
        }
        if (sm.windowID != 0) {
            SnowDrift *drift = physics.windowDrifts[@(sm.windowID)];
            if (!drift) {
                [self burstSnowAt:CGPointMake(sm.x, sm.baseY - 24.0) count:20 physics:physics windowID:0];
                if (_activeSculptSnowman == sm) _activeSculptSnowman = nil;
                [_snowmen removeObjectAtIndex:(NSUInteger)i];
                continue;
            }
            sm.x = drift.originX + MIN(drift.width - 18.0, MAX(18.0, sm.offsetX));
            sm.baseY = drift.baseY;

            TrackedWindow *tw = trackedMap[@(sm.windowID)];
            if (tw && tw.shakeImpulse > 0.45) {
                [self burstSnowAt:CGPointMake(sm.x, sm.baseY - 24.0) count:24 physics:physics windowID:sm.windowID];
                if (_activeSculptSnowman == sm) _activeSculptSnowman = nil;
                [_snowmen removeObjectAtIndex:(NSUInteger)i];
                continue;
            }
        } else {
            sm.baseY = _bounds.height;
        }
    }

    // 4. Update thrown snowballs
    for (NSInteger i = (NSInteger)_thrownBalls.count - 1; i >= 0; i--) {
        ThrownSnowball *tb = _thrownBalls[(NSUInteger)i];
        tb.progress += clampedDt / MAX(0.1, tb.duration);
        if (tb.progress >= 1.0) {
            CGPoint target = tb.target;
            [_thrownBalls removeObjectAtIndex:(NSUInteger)i];
            [self handleSnowballImpactAt:target physics:physics settings:settings];
        }
    }

    // 5. Update splats
    for (NSInteger i = (NSInteger)_splats.count - 1; i >= 0; i--) {
        SnowSplat *sp = _splats[(NSUInteger)i];
        sp.age += clampedDt;
        if (sp.age >= sp.maxAge) {
            [_splats removeObjectAtIndex:(NSUInteger)i];
        }
    }

    // 6. Update floating popups
    for (NSInteger i = (NSInteger)_popups.count - 1; i >= 0; i--) {
        FloatingPopup *p = _popups[(NSUInteger)i];
        p.age += clampedDt;
        p.y -= 36.0 * clampedDt;
        if (p.age >= 1.2) {
            [_popups removeObjectAtIndex:(NSUInteger)i];
        }
    }

    // 7. Update garlands (presets: TopBar, AllWindows, TopAndWindows, Frame, Off + custom garlands)
    CGFloat sagMult = (CGFloat)settings.garlandSag;
    BOOL showTop = (settings.garlandPreset == GarlandPresetTopBar ||
                    settings.garlandPreset == GarlandPresetTopAndWindows ||
                    settings.garlandPreset == GarlandPresetFrame);
    BOOL showWinGarlands = (settings.garlandPreset == GarlandPresetAllWindows ||
                            settings.garlandPreset == GarlandPresetTopAndWindows);

    _hasActiveGarlandMotion = (_grabbedGarland != nil);
    if (showTop && _menuBarGarland) {
        _menuBarGarland.startPoint = CGPointMake(8.0, _menuBarHeight);
        _menuBarGarland.endPoint = CGPointMake(_bounds.width - 8.0, _menuBarHeight);
        if (!_menuBarGarland.isBeingPulled) {
            _menuBarGarland.sag = MAX(4.0, _menuBarGarland.baseSag * sagMult + _menuBarGarland.userStretch + _menuBarGarland.springOffset);
        }
        [self stepGarland:_menuBarGarland dt:clampedDt mouseLocal:mouseLocal hasMouse:hasMouse];
    }

    if (settings.garlandPreset == GarlandPresetFrame) {
        for (GarlandString *fg in _frameGarlands) {
            if (!fg.isBeingPulled) {
                fg.sag = fg.baseSag + fg.userStretch + fg.springOffset;
            }
            [self stepGarland:fg dt:clampedDt mouseLocal:mouseLocal hasMouse:hasMouse];
        }
    }

    if (!showWinGarlands) {
        [_windowGarlands removeAllObjects];
    } else {
        NSArray<NSNumber *> *wgKeys = [_windowGarlands allKeys];
        for (NSNumber *k in wgKeys) {
            if (!trackedMap[k]) [_windowGarlands removeObjectForKey:k];
        }
        for (TrackedWindow *tw in tracked) {
            if (tw.isDock) continue;
            NSNumber *k = @(tw.windowID);
            if (tw.visibleTopSpans.count == 0 || tw.rect.size.width < 120.0) {
                [_windowGarlands removeObjectForKey:k];
                continue;
            }
            GarlandString *wg = _windowGarlands[k];
            CGPoint sPt = CGPointMake(tw.rect.origin.x + 14.0, tw.rect.origin.y + 1.0);
            CGPoint ePt = CGPointMake(CGRectGetMaxX(tw.rect) - 14.0, tw.rect.origin.y + 1.0);
            CGFloat wSpan = MAX(40.0, ePt.x - sPt.x);
            NSInteger targetBulbs = MAX(5, MIN(28, (NSInteger)(wSpan / 38.0)));
            if (!wg) {
                wg = [[GarlandString alloc] init];
                wg.windowID = tw.windowID;
                wg.bulbs = [NSMutableArray array];
                _windowGarlands[k] = wg;
            }
            wg.startPoint = sPt;
            wg.endPoint = ePt;
            wg.baseSag = MIN(42.0, MAX(12.0, wSpan * 0.065));
            if (!wg.isBeingPulled) {
                wg.sag = MAX(4.0, wg.baseSag * sagMult + wg.userStretch + wg.springOffset);
            }
            if ((NSInteger)wg.bulbs.count != targetBulbs) {
                [wg.bulbs removeAllObjects];
                for (NSInteger bIdx = 0; bIdx < targetBulbs; bIdx++) {
                    GarlandBulb *b = [[GarlandBulb alloc] init];
                    b.u = ((CGFloat)bIdx + 0.5) / (CGFloat)targetBulbs;
                    b.colorIndex = bIdx % 5;
                    [wg.bulbs addObject:b];
                }
            }
            [self stepGarland:wg dt:clampedDt mouseLocal:mouseLocal hasMouse:hasMouse];
        }
    }

    for (NSInteger i = (NSInteger)_customGarlands.count - 1; i >= 0; i--) {
        GarlandString *g = _customGarlands[(NSUInteger)i];
        if (g.windowID != 0) {
            SnowDrift *d = physics.windowDrifts[@(g.windowID)];
            if (!d) {
                [_customGarlands removeObjectAtIndex:(NSUInteger)i];
                continue;
            }
            g.startPoint = CGPointMake(d.originX + g.startOffset.x, d.baseY + g.startOffset.y);
            g.endPoint = CGPointMake(d.originX + g.endOffset.x, d.baseY + g.endOffset.y);
        }
        if (!g.isBeingPulled) {
            g.sag = MAX(4.0, g.baseSag * sagMult + g.userStretch + g.springOffset);
        }
        [self stepGarland:g dt:clampedDt mouseLocal:mouseLocal hasMouse:hasMouse];
    }

    // 8. Update corner frost warm-cursor melt
    if (settings.showCornerFrost) {
        CGFloat corners[4][2] = {
            { 0.0, 0.0 },
            { _bounds.width, 0.0 },
            { 0.0, _bounds.height },
            { _bounds.width, _bounds.height }
        };
        CGFloat *melts[4] = { &_frostMeltTL, &_frostMeltTR, &_frostMeltBL, &_frostMeltBR };
        for (int k = 0; k < 4; k++) {
            BOOL nearCorner = hasMouse && hypot(mouseLocal.x - corners[k][0], mouseLocal.y - corners[k][1]) < 210.0;
            if (nearCorner) {
                *melts[k] = MIN(1.0, *melts[k] + clampedDt * 1.4);
            } else {
                *melts[k] = MAX(0.0, *melts[k] - clampedDt * 0.16);
            }
        }
    }

    // 10. Update Snow Tornado & Snow Explosion shockwave
    if (_tornado.active) {
        _tornado.age += clampedDt;
        _tornado.x += _tornado.vx * clampedDt;
        _tornado.spinPhase += clampedDt * 16.0;
        [physics applyTornadoAtX:_tornado.x radius:_tornado.radius dt:clampedDt];
        if (_tornado.age >= _tornado.duration) {
            _tornado.active = NO;
        }
    }
    if (_explosionProgress > 0.0) {
        _explosionProgress += clampedDt * 1.65;
        if (_explosionProgress >= 1.0) {
            _explosionProgress = 0.0;
        }
    }

    // 11. Labs Experimental: Patrick dives & Grumpy Squidward
    for (NSInteger i = (NSInteger)_patricks.count - 1; i >= 0; i--) {
        PatrickDive *p = _patricks[(NSUInteger)i];
        if (p.caughtInTornado) continue;
        SnowDrift *targetDrift = (p.windowID == 0) ? physics.bottomDrift : physics.windowDrifts[@(p.windowID)];
        if (p.windowID != 0 && !targetDrift) {
            p.windowID = 0;
            p.state = PatrickStateFalling;
            p.targetY = _bounds.height;
            targetDrift = physics.bottomDrift;
        }
        if (p.windowID != 0 && targetDrift) {
            p.x = targetDrift.originX + MIN(targetDrift.width - 28.0, MAX(28.0, p.offsetX));
            p.targetY = targetDrift.baseY;
        }
        if (p.state == PatrickStateFalling) {
            p.vy = MIN(820.0, p.vy + 780.0 * clampedDt);
            p.y += p.vy * clampedDt;
            p.spin += 7.5 * clampedDt;
            if (p.y >= p.targetY) {
                p.y = p.targetY;
                p.state = PatrickStateStuck;
                p.kickPhase = 0.0;
                [self burstSnowAt:CGPointMake(p.x, p.y - 10.0) count:32 physics:physics windowID:p.windowID];
                [self addPopup:@"⭐️ Whoa!!" at:CGPointMake(p.x, p.y - 44.0)];
                if (_isPrimaryScreen && settings.showSquidward && fabs(p.x - _squidward.x) < 68.0) {
                    _squidward.angryTimer = 4.2;
                    [self addPopup:@"🐙 PATRICK!!" at:CGPointMake(_squidward.x, _squidward.y - 68.0)];
                }
            }
        } else {
            p.y = p.targetY;
            p.kickPhase += clampedDt * 11.0;
            p.stuckTimer -= clampedDt;
            TrackedWindow *tw = (p.windowID != 0) ? trackedMap[@(p.windowID)] : nil;
            if ((tw && tw.shakeImpulse > 0.45) || p.stuckTimer <= 0.0) {
                [self burstSnowAt:CGPointMake(p.x, p.y - 14.0) count:20 physics:physics windowID:p.windowID];
                [_patricks removeObjectAtIndex:(NSUInteger)i];
            }
        }
    }

    if (_isPrimaryScreen && settings.showSquidward) {
        GrumpySquidward *sq = _squidward;
        if (sq.angryTimer > 0.0) sq.angryTimer = MAX(0.0, sq.angryTimer - clampedDt);
        if (!sq.caughtInTornado) {
            sq.stateTimer -= clampedDt;
            sq.grumbleCooldown -= clampedDt;

            SnowDrift *dockDrift = physics.windowDrifts[@(kDockWindowID)];
            CGFloat groundY = _bounds.height;
            if (dockDrift && sq.x >= dockDrift.originX - 8.0 && sq.x <= dockDrift.originX + dockDrift.width + 8.0) {
                groundY = dockDrift.baseY;
            }
            sq.y += (groundY - sq.y) * MIN(1.0, clampedDt * 12.0);

            if (!sq.isStopped) {
                CGFloat spd = (sq.angryTimer > 0.0) ? 34.0 : 20.0;
                sq.x += sq.dir * spd * clampedDt;
                sq.walkPhase += clampedDt * (sq.angryTimer > 0.0 ? 9.0 : 5.5);
                if (sq.x < 60.0) { sq.x = 60.0; sq.dir = 1.0; }
                else if (sq.x > _bounds.width - 60.0) { sq.x = _bounds.width - 60.0; sq.dir = -1.0; }
            }
            if (sq.stateTimer <= 0.0) {
                sq.isStopped = !sq.isStopped;
                sq.stateTimer = sq.isStopped ? wsRandRange(2.5, 5.0) : wsRandRange(4.0, 8.0);
            }
            if (sq.grumbleCooldown <= 0.0) {
                NSArray<NSString *> *grumbles = @[@"Ugh...", @"Too cold!", @"I hate snow.", @"Quiet!", @"Hmph."];
                [self addPopup:grumbles[arc4random_uniform((uint32_t)grumbles.count)] at:CGPointMake(sq.x, sq.y - 62.0)];
                sq.grumbleCooldown = wsRandRange(7.5, 14.0);
            }
        }
    }

    // Unified Environmental Force Dispatch: Tornado, Santa's Sleigh gusts & Snowplows
    // automatically affect ALL conforming <SceneInteractiveEntity> objects!
    [self dispatchEnvironmentalForcesWithDt:clampedDt physics:physics trackedMap:trackedMap settings:settings];
}

- (NSArray<id<SceneInteractiveEntity>> *)activeInteractiveEntitiesWithSettings:(SnowSettings *)settings {
    NSMutableArray<id<SceneInteractiveEntity>> *entities = [NSMutableArray array];
    if (_isPrimaryScreen && settings.showCat) {
        [entities addObject:_cat];
        [entities addObjectsFromArray:_treats];
    }
    [entities addObjectsFromArray:_snowmen];
    [entities addObjectsFromArray:_patricks];
    if (_isPrimaryScreen && settings.showSquidward) {
        [entities addObject:_squidward];
    }
    return entities;
}

- (void)dispatchEnvironmentalForcesWithDt:(CGFloat)dt
                                  physics:(SnowPhysics *)physics
                               trackedMap:(NSDictionary<NSNumber *, TrackedWindow *> *)trackedMap
                                 settings:(SnowSettings *)settings {
    NSArray<id<SceneInteractiveEntity>> *entities = [self activeInteractiveEntitiesWithSettings:settings];
    if (entities.count == 0) return;

    __weak typeof(self) weakSelf = self;
    void (^burstBlock)(CGPoint, NSInteger, NSInteger) = ^(CGPoint pos, NSInteger count, NSInteger winID) {
        [weakSelf burstSnowAt:pos count:count physics:physics windowID:winID];
    };
    void (^popupBlock)(NSString *, CGPoint) = ^(NSString *text, CGPoint pos) {
        [weakSelf addPopup:text at:pos];
    };

    // 1. Snow Tornado vortex force
    BOOL tornadoSwirling = _tornado.active && (_tornado.age < _tornado.duration - 0.65);
    if (tornadoSwirling) {
        SceneEnvironmentalForce f = {
            .kind = SceneForceTornado,
            .origin = CGPointMake(_tornado.x, _bounds.height * 0.5),
            .radius = _tornado.radius,
            .dir = (_tornado.vx >= 0.0) ? 1.0 : -1.0,
            .strength = 1.0,
            .spinPhase = _tornado.spinPhase,
            .windowID = 0
        };
        for (id<SceneInteractiveEntity> e in entities) {
            [e applyEnvironmentalForce:f dt:dt bounds:_bounds trackedMap:trackedMap onBurst:burstBlock onPopup:popupBlock];
        }
    } else {
        for (id<SceneInteractiveEntity> e in entities) {
            if (e.caughtInTornado) {
                [e releaseFromTornadoWithBounds:_bounds trackedMap:trackedMap];
            }
        }
    }

    // 2. Santa's Sleigh wind-gust force over the Dock
    for (SnowHelicopter *sleigh in _helicopters) {
        if (sleigh.downwashStrength <= 0.30) continue;
        SceneEnvironmentalForce f = {
            .kind = SceneForceSleighGust,
            .origin = CGPointMake(sleigh.x, sleigh.y),
            .radius = 65.0,
            .dir = sleigh.dir,
            .strength = sleigh.downwashStrength,
            .spinPhase = sleigh.rotorPhase,
            .windowID = kDockWindowID
        };
        for (id<SceneInteractiveEntity> e in entities) {
            [e applyEnvironmentalForce:f dt:dt bounds:_bounds trackedMap:trackedMap onBurst:burstBlock onPopup:popupBlock];
        }
    }

    // 3. Approaching Snowplow force
    for (SnowPlow *plow in _plows) {
        if (plow.finished) continue;
        SceneEnvironmentalForce f = {
            .kind = SceneForcePlowApproach,
            .origin = CGPointMake(plow.x, plow.baseY),
            .radius = 84.0,
            .dir = plow.dir,
            .strength = 1.0,
            .spinPhase = plow.wheelPhase,
            .windowID = plow.windowID
        };
        for (id<SceneInteractiveEntity> e in entities) {
            [e applyEnvironmentalForce:f dt:dt bounds:_bounds trackedMap:trackedMap onBurst:burstBlock onPopup:popupBlock];
        }
    }
}

- (void)stepGarland:(GarlandString *)g
                 dt:(CGFloat)dt
         mouseLocal:(CGPoint)mouseLocal
           hasMouse:(BOOL)hasMouse {
    if (!g.isBeingPulled) {
        if (fabs(g.springOffset) > 0.15 || fabs(g.springVel) > 0.15) {
            CGFloat acc = -75.0 * g.springOffset - 8.5 * g.springVel;
            g.springVel += acc * dt;
            g.springOffset += g.springVel * dt;
            _hasActiveGarlandMotion = YES;
        } else {
            g.springOffset = 0.0;
            g.springVel = 0.0;
        }
        if (fabs(g.pullX) > 0.15 || fabs(g.pullVelX) > 0.15) {
            CGFloat accX = -80.0 * g.pullX - 9.0 * g.pullVelX;
            g.pullVelX += accX * dt;
            g.pullX += g.pullVelX * dt;
            _hasActiveGarlandMotion = YES;
        } else {
            g.pullX = 0.0;
            g.pullVelX = 0.0;
        }
    }

    for (GarlandBulb *b in g.bulbs) {
        CGPoint pt = [g pointAtU:b.u];
        if (hasMouse) {
            CGFloat dx = mouseLocal.x - pt.x;
            CGFloat dy = mouseLocal.y - (pt.y + 8.0);
            if (dx * dx + dy * dy < 38.0 * 38.0) {
                CGFloat push = (dx >= 0 ? -1.0 : 1.0) * 14.0 * dt;
                b.swayVel = MAX(-9.0, MIN(9.0, b.swayVel + push));
                _hasActiveGarlandMotion = YES;
            }
        }
        if (fabs(b.swayAngle) > 0.005 || fabs(b.swayVel) > 0.005) {
            CGFloat acc = -30.0 * b.swayAngle - 4.0 * b.swayVel;
            b.swayVel += acc * dt;
            b.swayAngle += b.swayVel * dt;
            if (fabs(b.swayAngle) > 0.03) _hasActiveGarlandMotion = YES;
        } else {
            b.swayAngle = 0.0;
            b.swayVel = 0.0;
        }
    }
}

#pragma mark - Cat AI (Bottom + Window Walking + Play Modes!)

- (void)stepFishArcadeWithDt:(CGFloat)dt
                  mouseLocal:(CGPoint)mouseLocal
                    hasMouse:(BOOL)hasMouse
                     physics:(SnowPhysics *)physics
                  trackedMap:(NSDictionary<NSNumber *, TrackedWindow *> *)trackedMap {
    if (_fishGameFinished) return;

    _fishGameTimeLeft = MAX(0.0, _fishGameTimeLeft - dt);
    if (_fishGameTimeLeft <= 0.0) {
        _fishGameFinished = YES;
        [_fishItems removeAllObjects];
        NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
        if (_fishGameScore > [d integerForKey:@"solstice_fish_best_score"]) {
            [d setInteger:_fishGameScore forKey:@"solstice_fish_best_score"];
        }
        _cat.happyTimer = 3.0;
        _cat.bubbleText = [NSString stringWithFormat:@"Score %ld! 🐟", (long)_fishGameScore];
        _cat.bubbleTimer = 3.2;
        [[WinterAudioEngine shared] playCatPurr];
        return;
    }

    // Responsive arcade cat control following cursor X!
    SnowCat *c = _cat;
    if (hasMouse && c.state != CatStateJumpingToLedge && c.state != CatStateCarried) {
        CGFloat dx = mouseLocal.x - c.x;
        if (fabs(dx) > 6.0) {
            c.dir = (dx >= 0.0) ? 1.0 : -1.0;
            CGFloat move = MAX(-520.0 * dt, MIN(520.0 * dt, dx * 12.0 * dt));
            c.x = MAX(36.0, MIN(_bounds.width - 36.0, c.x + move));
            c.state = CatStateWalking;
            c.walkPhase += dt * 16.0;
            TrackedWindow *dockWin = trackedMap[@(kDockWindowID)];
            if (dockWin && c.x >= dockWin.rect.origin.x - 10.0 && c.x <= CGRectGetMaxX(dockWin.rect) + 10.0) {
                c.windowID = kDockWindowID;
                c.offsetX = c.x - dockWin.rect.origin.x;
                c.y = dockWin.rect.origin.y;
            } else {
                c.windowID = 0;
                c.y = _bounds.height;
            }
        }
    }

    // Spawn falling fish & snowball hazards
    _fishSpawnTimer -= dt;
    if (_fishSpawnTimer <= 0.0) {
        _fishSpawnTimer = wsRandRange(0.32, 0.52);
        FishArcadeItem *item = [[FishArcadeItem alloc] init];
        item.x = wsRandRange(70.0, MAX(120.0, _bounds.width - 70.0));
        item.y = 55.0;
        CGFloat roll = wsRandUnit();
        if (roll < 0.60) {
            item.kind = 0; // Silver fish (+10)
            item.vy = wsRandRange(210.0, 290.0);
        } else if (roll < 0.76) {
            item.kind = 1; // Golden fish (+25)
            item.vy = wsRandRange(280.0, 360.0);
        } else {
            item.kind = 2; // Icy snowball hazard (-15)
            item.vy = wsRandRange(250.0, 340.0);
        }
        item.wobblePhase = wsRandRange(0.0, 6.28);
        [_fishItems addObject:item];
    }

    // Step items & check catches!
    for (NSInteger i = (NSInteger)_fishItems.count - 1; i >= 0; i--) {
        FishArcadeItem *it = _fishItems[(NSUInteger)i];
        it.y += it.vy * dt;
        it.wobblePhase += dt * 5.0;
        it.x += sin(it.wobblePhase) * 28.0 * dt;

        if (fabs(it.x - c.x) < 46.0 && fabs(it.y - (c.y - 26.0)) < 42.0) {
            if (it.kind == 2) {
                _fishGameCombo = 0;
                _fishGameScore = MAX(0, _fishGameScore - 15);
                c.state = CatStateShaking;
                c.stateTimer = 0.35;
                [self addPopup:@"-15 ❄️" at:CGPointMake(it.x, it.y - 14.0)];
                [self burstSnowAt:CGPointMake(it.x, it.y) count:12 physics:physics windowID:c.windowID];
            } else {
                _fishGameCombo++;
                NSInteger pts = (it.kind == 1 ? 25 : 10) + MIN(15, (_fishGameCombo - 1) * 2);
                _fishGameScore += pts;
                c.fishCarryTimer = 0.9;
                c.happyTimer = 0.9;
                NSString *tag = (it.kind == 1) ? [NSString stringWithFormat:@"+%ld ✨🐟", (long)pts]
                                               : [NSString stringWithFormat:@"+%ld 🐟", (long)pts];
                [self addPopup:tag at:CGPointMake(it.x, it.y - 16.0)];
                if (it.kind == 1) [[WinterAudioEngine shared] playCatPurr];
            }
            [_fishItems removeObjectAtIndex:(NSUInteger)i];
            continue;
        }

        if (it.y > _bounds.height + 24.0) {
            [_fishItems removeObjectAtIndex:(NSUInteger)i];
        }
    }
}

- (void)stepTreatsWithDt:(CGFloat)dt
                 physics:(SnowPhysics *)physics
              trackedMap:(NSDictionary<NSNumber *, TrackedWindow *> *)trackedMap {
    for (NSInteger i = (NSInteger)_treats.count - 1; i >= 0; i--) {
        CatTreat *t = _treats[(NSUInteger)i];
        if (t.caughtInTornado) continue;
        CGFloat floorY = _bounds.height - 6.0;
        if (t.windowID != 0) {
            TrackedWindow *tw = trackedMap[@(t.windowID)];
            SnowDrift *d = physics.windowDrifts[@(t.windowID)];
            if (tw) {
                t.x = tw.rect.origin.x + MIN(tw.rect.size.width - 20.0, MAX(20.0, t.offsetX));
                floorY = tw.rect.origin.y - 4.0;
            } else if (d) {
                t.x = d.originX + MIN(d.width - 20.0, MAX(20.0, t.offsetX));
                floorY = d.baseY - 4.0;
            } else {
                t.windowID = 0;
            }
        }
        if (!t.landed) {
            t.vy += 310.0 * dt; // Gently slower fall so cat can leap up & catch mid-air!
            t.y += t.vy * dt;
            if (t.y >= floorY) {
                t.y = floorY;
                t.vy = 0.0;
                t.landed = YES;
            }
        } else {
            t.y = floorY;
        }
    }
}

- (void)stepCatWithDt:(CGFloat)dt
              physics:(SnowPhysics *)physics
           trackedMap:(NSDictionary<NSNumber *, TrackedWindow *> *)trackedMap
           mouseLocal:(CGPoint)mouseLocal
             hasMouse:(BOOL)hasMouse
             settings:(SnowSettings *)settings {
    SnowCat *c = _cat;
    CGFloat tailRate = (c.state == CatStateSleeping) ? 1.1 : ((c.state == CatStateSitting || c.state == CatStateGrooming) ? 2.4 : 4.8);
    c.tailPhase += dt * tailRate;
    c.animPhase += dt * 4.5;
    c.scarfWavePhase += dt * (c.state == CatStateWalking ? 7.0 : (2.6 + fabs((CGFloat)settings.wind) * 6.0));
    c.hopCooldown = MAX(0.0, c.hopCooldown - dt);
    c.happyTimer = MAX(0.0, c.happyTimer - dt);
    c.garlandBatCooldown = MAX(0.0, c.garlandBatCooldown - dt);
    c.heartSpawnCooldown = MAX(0.0, c.heartSpawnCooldown - dt);
    if (c.fishCarryTimer > 0.0) {
        c.fishCarryTimer = MAX(0.0, c.fishCarryTimer - dt);
        if (c.fishCarryTimer == 0.0) {
            // Finished carrying the fish -> happily eats it!
            c.happyTimer = 2.8;
            c.bubbleText = @"Yum~ 🐟❤️";
            c.bubbleTimer = 2.4;
            [[WinterAudioEngine shared] playCatPurr];
            [self addPopup:@"❤️" at:CGPointMake(c.x + wsRandRange(-10, 10), c.y - 56.0)];
        }
    }

    // Speech bubble countdown
    if (c.bubbleTimer > 0.0) {
        c.bubbleTimer = MAX(0.0, c.bubbleTimer - dt);
        if (c.bubbleTimer == 0.0) c.bubbleText = nil;
    }

    // Subtle random ear twitch!
    c.earTwitchTimer -= dt;
    if (c.earTwitchTimer <= 0.0) {
        c.earTwitch = 1.0;
        c.earTwitchTimer = wsRandRange(3.2, 8.5);
    } else if (c.earTwitch > 0.0) {
        c.earTwitch = MAX(0.0, c.earTwitch - dt * 6.5);
    }

    // Smooth live eye pupil tracking toward cursor!
    CGFloat targetLookX = 0.0, targetLookY = 0.0;
    if (hasMouse && c.state != CatStateSleeping) {
        CGFloat headWorldX = c.x + c.dir * 11.0;
        CGFloat headWorldY = c.y - 36.0;
        CGFloat dx = (mouseLocal.x - headWorldX) * c.dir; // account for flipped CTM
        CGFloat dy = mouseLocal.y - headWorldY;
        CGFloat dist = hypot(dx, dy);
        if (dist > 4.0 && dist < 380.0) {
            targetLookX = MAX(-1.5, MIN(1.5, (dx / dist) * 1.4));
            targetLookY = MAX(-1.2, MIN(1.2, (dy / dist) * 1.1));
        }
    }
    c.eyeLookX += (targetLookX - c.eyeLookX) * MIN(1.0, dt * 10.0);
    c.eyeLookY += (targetLookY - c.eyeLookY) * MIN(1.0, dt * 10.0);

    // Snow settling softly on the cat's head when snowing!
    if (settings.showSnow && settings.intensity > 40.0 && c.state != CatStateCarried && c.state != CatStateShaking) {
        CGFloat rate = 0.018 + (CGFloat)(settings.intensity / 1000.0) * 0.045;
        c.snowOnHead = MIN(1.0, c.snowOnHead + rate * dt);
    } else if (!settings.showSnow) {
        c.snowOnHead = MAX(0.0, c.snowOnHead - dt * 0.6);
    }

    // Blinking (eyes closed when sleeping or happy-squinting!)
    if (settings.catBehavior == CatBehaviorSleep || c.state == CatStateSleeping) {
        c.isBlinking = YES;
    } else {
        c.blinkTimer -= dt;
        if (c.blinkTimer <= 0.0) {
            if (c.isBlinking) {
                c.isBlinking = NO;
                c.blinkTimer = wsRandRange(2.4, 5.5);
            } else {
                c.isBlinking = YES;
                c.blinkTimer = 0.14;
            }
        }
    }

    // Carried by user's cursor -> just dangle & swing paws until released!
    if (c.state == CatStateCarried) {
        c.snowOnHead = MAX(0.0, c.snowOnHead - dt * 1.2);
        return;
    }

    // Parabolic jump between ledges / windows / bottom
    if (c.state == CatStateJumpingToLedge) {
        c.jumpProgress += dt * 1.65;
        if (c.jumpProgress >= 1.0) {
            c.jumpProgress = 1.0;
            c.windowID = c.jumpTargetWindowID;
            c.offsetX = c.jumpTargetOffsetX;
            c.x = c.jumpEnd.x;
            c.y = c.jumpEnd.y;
            c.state = CatStateWalking;
            c.stateTimer = wsRandRange(4.0, 8.0);
            c.hopCooldown = wsRandRange(6.0, 12.0);
            [self burstSnowAt:CGPointMake(c.x, c.y - 2.0) count:6 physics:physics windowID:c.windowID];
        } else {
            // Update destination if target window moved mid-jump
            if (c.jumpTargetWindowID != 0) {
                TrackedWindow *targetWin = trackedMap[@(c.jumpTargetWindowID)];
                SnowDrift *targetDrift = physics.windowDrifts[@(c.jumpTargetWindowID)];
                if (targetWin) {
                    CGFloat clampedOff = MIN(targetWin.rect.size.width - 28.0, MAX(28.0, c.jumpTargetOffsetX));
                    c.jumpTargetOffsetX = clampedOff;
                    c.jumpEnd = CGPointMake(targetWin.rect.origin.x + clampedOff, targetWin.rect.origin.y);
                } else if (targetDrift) {
                    CGFloat clampedOff = MIN(targetDrift.width - 28.0, MAX(28.0, c.jumpTargetOffsetX));
                    c.jumpTargetOffsetX = clampedOff;
                    c.jumpEnd = CGPointMake(targetDrift.originX + clampedOff, targetDrift.baseY);
                } else {
                    c.jumpTargetWindowID = 0;
                    c.jumpEnd = CGPointMake(c.jumpEnd.x, _bounds.height);
                }
            }
            CGFloat t = c.jumpProgress;
            CGFloat arcLift = 95.0 * 4.0 * t * (1.0 - t);
            c.x = c.jumpStart.x + (c.jumpEnd.x - c.jumpStart.x) * t;
            c.y = c.jumpStart.y + (c.jumpEnd.y - c.jumpStart.y) * t - arcLift;
        }
        return;
    }

    // Validate current window/Dock ledge using trackedMap (works even when Snow or Window Drifts are OFF!)
    SnowDrift *currentDrift = nil;
    CGFloat currentOriginX = 0.0;
    CGFloat minX = 52.0;
    CGFloat maxX = _bounds.width - 52.0;
    CGFloat groundY = _bounds.height;

    if (c.windowID != 0) {
        TrackedWindow *tw = trackedMap[@(c.windowID)];
        currentDrift = physics.windowDrifts[@(c.windowID)];
        NSArray<NSValue *> *spans = tw ? tw.visibleTopSpans : currentDrift.visibleSpans;
        CGFloat winOriginX = tw ? tw.rect.origin.x : currentDrift.originX;
        CGFloat winWidth = tw ? tw.rect.size.width : currentDrift.width;
        CGFloat winTopY = tw ? tw.rect.origin.y : currentDrift.baseY;
        BOOL windowGone = ((!tw && !currentDrift) || spans.count == 0);
        BOOL windowShaken = (tw && !tw.isDock && tw.shakeImpulse > 0.35);

        if (windowGone || windowShaken) {
            CGFloat landX = MAX(60.0, MIN(_bounds.width - 60.0, c.x + c.dir * 40.0));
            TrackedWindow *dockWin = trackedMap[@(kDockWindowID)];
            if (dockWin && landX >= dockWin.rect.origin.x - 10.0 && landX <= CGRectGetMaxX(dockWin.rect) + 10.0) {
                CGFloat destX = MAX(dockWin.rect.origin.x + 26.0, MIN(CGRectGetMaxX(dockWin.rect) - 26.0, landX));
                [self startCatJumpToWindowID:kDockWindowID offsetX:(destX - dockWin.rect.origin.x) targetPoint:CGPointMake(destX, dockWin.rect.origin.y)];
            } else {
                [self startCatJumpToWindowID:0 offsetX:landX targetPoint:CGPointMake(landX, _bounds.height)];
            }
            return;
        }

        // Find the visible span containing the cat (or widest span)
        HorizontalSpan activeSpan = { winOriginX + 24.0, winOriginX + winWidth - 24.0 };
        CGFloat widest = -1.0;
        for (NSValue *val in spans) {
            HorizontalSpan s;
            [val getValue:&s];
            CGFloat w = s.endX - s.startX;
            if (c.x >= s.startX - 8.0 && c.x <= s.endX + 8.0 && w > 48.0) {
                activeSpan = s;
                break;
            }
            if (w > widest) {
                widest = w;
                activeSpan = s;
            }
        }
        minX = activeSpan.startX + 22.0;
        maxX = activeSpan.endX - 22.0;
        if (maxX <= minX) {
            CGFloat landX = MAX(60.0, MIN(_bounds.width - 60.0, c.x));
            [self startCatJumpToWindowID:0 offsetX:landX targetPoint:CGPointMake(landX, _bounds.height)];
            return;
        }
        currentOriginX = winOriginX;
        c.x = winOriginX + c.offsetX;
        groundY = winTopY;
    } else {
        currentDrift = physics.bottomDrift;
    }

    CGFloat snowH = currentDrift ? [currentDrift heightAtScreenX:c.x] : 0.0;
    CGFloat surfaceY = groundY - MIN(16.0, snowH * 0.45);

    if (c.caughtInTornado) return;

    // NEVER walk or sleep in front of the macOS Dock! Always check Dock BEFORE Sleep mode and even when Snow is OFF!
    if (c.windowID == 0) {
        TrackedWindow *dockWin = trackedMap[@(kDockWindowID)];
        if (dockWin && c.x >= dockWin.rect.origin.x - 16.0 && c.x <= CGRectGetMaxX(dockWin.rect) + 16.0) {
            CGFloat destX = MAX(dockWin.rect.origin.x + 28.0, MIN(CGRectGetMaxX(dockWin.rect) - 28.0, c.x + c.dir * 20.0));
            [self startCatJumpToWindowID:kDockWindowID
                                 offsetX:(destX - dockWin.rect.origin.x)
                             targetPoint:CGPointMake(destX, dockWin.rect.origin.y)];
            return;
        }
    }

    // Sleep mode: curl up into a cozy breathing ball (on top of the Dock or floor)!
    if (settings.catBehavior == CatBehaviorSleep && c.state != CatStatePouncing) {
        c.state = CatStateSleeping;
        c.y = surfaceY;
        return;
    }

    // Bottom-only mode: jump down if currently on a regular window (Dock is fine!)
    if (settings.catBehavior == CatBehaviorBottomOnly && c.windowID != 0 && c.windowID != kDockWindowID) {
        CGFloat landX = MAX(60.0, MIN(_bounds.width - 60.0, c.x));
        TrackedWindow *dockWin = trackedMap[@(kDockWindowID)];
        if (dockWin && landX >= dockWin.rect.origin.x - 12.0 && landX <= CGRectGetMaxX(dockWin.rect) + 12.0) {
            CGFloat destX = MAX(dockWin.rect.origin.x + 28.0, MIN(CGRectGetMaxX(dockWin.rect) - 28.0, landX));
            [self startCatJumpToWindowID:kDockWindowID offsetX:(destX - dockWin.rect.origin.x) targetPoint:CGPointMake(destX, dockWin.rect.origin.y)];
        } else {
            [self startCatJumpToWindowID:0 offsetX:landX targetPoint:CGPointMake(landX, _bounds.height)];
        }
        return;
    }

    // Check for dropped fish treats on the same surface -> leap to catch mid-air or snatch up & carry in mouth!
    CatTreat *nearestTreat = nil;
    for (CatTreat *t in _treats) {
        if (t.windowID == c.windowID) {
            nearestTreat = t;
            break;
        }
    }
    if (nearestTreat) {
        CGFloat dx = nearestTreat.x - c.x;
        BOOL catchMidAir = (!nearestTreat.landed && fabs(dx) < 38.0 && nearestTreat.y >= c.y - 86.0 && nearestTreat.y <= c.y + 10.0);
        BOOL catchOnGround = (nearestTreat.landed && fabs(dx) < 26.0);
        if (catchMidAir || catchOnGround) {
            [_treats removeObject:nearestTreat];
            [[WinterAudioEngine shared] playCatPurr];
            c.fishCarryTimer = 7.5;
            c.happyTimer = 1.6;
            if (catchMidAir) {
                c.bubbleText = @"Caught! 🐟";
                c.bubbleTimer = 2.2;
                c.state = CatStatePouncing;
                c.vy = -155.0;
                c.stateTimer = 0.6;
            } else {
                c.bubbleText = @"Mine! 🐟";
                c.bubbleTimer = 2.2;
                c.state = CatStateWalking;
                c.stateTimer = 7.5;
            }
            return;
        } else if (c.state != CatStatePouncing) {
            c.state = CatStateWalking;
            c.dir = (dx >= 0.0) ? 1.0 : -1.0;
            c.x = MIN(maxX, MAX(minX, c.x + c.dir * 86.0 * dt));
            c.y = surfaceY;
            c.walkPhase += dt * 12.0;
            if (c.windowID != 0) c.offsetX = c.x - currentOriginX;
            return;
        }
    }

    // Laser pointer / Follow Cursor active chase!
    BOOL chasingCursor = hasMouse && (settings.catLaserActive || settings.catBehavior == CatBehaviorFollowCursor);
    if (chasingCursor && c.state != CatStatePouncing) {
        CGFloat dx = mouseLocal.x - c.x;
        CGFloat dy = mouseLocal.y - (c.y - 16.0);
        c.lookingAtCursor = YES;
        c.lookAngle = atan2(dy, dx);

        // If cursor is hovering near another window's top edge, leap over to it!
        if (c.hopCooldown <= 0.0 && settings.catBehavior != CatBehaviorBottomOnly && fabs(dy) > 70.0) {
            for (NSNumber *idNum in physics.orderedWindowIDs) {
                if (idNum.integerValue == c.windowID) continue;
                SnowDrift *d = physics.windowDrifts[idNum];
                if (!d) continue;
                if (mouseLocal.x >= d.originX + 24.0 && mouseLocal.x <= d.originX + d.width - 24.0 &&
                    fabs(mouseLocal.y - d.baseY) < 46.0 && [d isVisibleAtScreenX:mouseLocal.x]) {
                    [self startCatJumpToWindowID:idNum.integerValue
                                         offsetX:(mouseLocal.x - d.originX)
                                     targetPoint:CGPointMake(mouseLocal.x, d.baseY)];
                    return;
                }
            }
            if (c.windowID != 0 && mouseLocal.y > _bounds.height - 90.0) {
                CGFloat destX = MAX(60.0, MIN(_bounds.width - 60.0, mouseLocal.x));
                [self startCatJumpToWindowID:0 offsetX:destX targetPoint:CGPointMake(destX, _bounds.height)];
                return;
            }
        }

        if (fabs(dx) > 16.0) {
            c.state = CatStateWalking;
            c.dir = (dx >= 0.0) ? 1.0 : -1.0;
            CGFloat chaseSpeed = settings.catLaserActive ? 96.0 : 68.0;
            c.x = MIN(maxX, MAX(minX, c.x + c.dir * chaseSpeed * dt));
            c.y = surfaceY;
            c.walkPhase += dt * (settings.catLaserActive ? 13.0 : 9.5);
            if (c.windowID != 0 && currentDrift) c.offsetX = c.x - currentDrift.originX;
        } else {
            c.state = CatStateSitting;
            c.y = surfaceY;
            if (settings.catLaserActive && mouseLocal.y < c.y - 22.0 && wsRandUnit() < 0.08) {
                c.state = CatStatePouncing;
                c.vy = -180.0;
                c.stateTimer = 0.6;
            }
        }
        return;
    }

    // Shake off accumulated snow from head!
    if (c.snowOnHead >= 0.88 &&
        (c.state == CatStateSitting || c.state == CatStateWalking || c.state == CatStateGrooming)) {
        c.state = CatStateShaking;
        c.stateTimer = 0.72;
        c.bubbleText = @"Brrr~ ❄️";
        c.bubbleTimer = 1.6;
        [self burstSnowAt:CGPointMake(c.x + c.dir * 6.0, c.y - 32.0) count:12 physics:physics windowID:c.windowID];
        c.snowOnHead = 0.0;
    }

    // Autonomous meow/purr/playful snowflake pounce or batting at low-hanging garland bulbs!
    c.ambientMoodTimer -= dt;
    if (c.ambientMoodTimer <= 0.0 &&
        (c.state == CatStateSitting || c.state == CatStateWalking)) {
        c.ambientMoodTimer = wsRandRange(9.0, 17.0);
        uint32_t mood = arc4random_uniform(4);
        if (mood == 0) {
            c.bubbleText = @"Meow~";
            c.bubbleTimer = 2.3;
            [[WinterAudioEngine shared] playCatMeow];
        } else if (mood == 1) {
            c.happyTimer = 2.4;
            c.bubbleText = @"Purr~ ❤️";
            c.bubbleTimer = 2.6;
            [[WinterAudioEngine shared] playCatPurr];
        } else if (mood == 2) {
            c.state = CatStateGrooming;
            c.stateTimer = wsRandRange(2.4, 3.8);
        } else {
            c.state = CatStatePouncing;
            c.vy = -165.0;
            c.stateTimer = 0.65;
            c.bubbleText = @"❄️!";
            c.bubbleTimer = 1.8;
            [self burstSnowAt:CGPointMake(c.x + c.dir * 8.0, c.y - 6.0) count:7 physics:physics windowID:c.windowID];
        }
    }

    // Playful garland batting! If any garland bulb hangs low right above the cat, leap and swat it!
    if (c.garlandBatCooldown <= 0.0 && (c.state == CatStateWalking || c.state == CatStateSitting)) {
        NSMutableArray<GarlandString *> *garlands = [NSMutableArray array];
        BOOL showTop = (settings.garlandPreset == GarlandPresetTopBar ||
                        settings.garlandPreset == GarlandPresetTopAndWindows ||
                        settings.garlandPreset == GarlandPresetFrame);
        if (showTop && _menuBarGarland) [garlands addObject:_menuBarGarland];
        [garlands addObjectsFromArray:_customGarlands];
        [garlands addObjectsFromArray:_windowGarlands.allValues];

        for (GarlandString *g in garlands) {
            BOOL swatted = NO;
            for (GarlandBulb *b in g.bulbs) {
                CGPoint bp = [g pointAtU:b.u];
                CGFloat dx = bp.x - c.x;
                CGFloat dy = c.y - bp.y; // positive when bulb is above cat
                if (fabs(dx) < 34.0 && dy > 22.0 && dy < 108.0) {
                    c.dir = (dx >= 0.0) ? 1.0 : -1.0;
                    c.state = CatStatePouncing;
                    c.vy = -MIN(215.0, 125.0 + dy * 0.9);
                    c.stateTimer = 0.7;
                    c.garlandBatCooldown = wsRandRange(5.5, 11.0);
                    c.bubbleText = @"✨!";
                    c.bubbleTimer = 1.5;
                    b.swayVel = MAX(-10.0, MIN(10.0, b.swayVel + c.dir * 9.0));
                    g.springVel -= 48.0;
                    _hasActiveGarlandMotion = YES;
                    swatted = YES;
                    break;
                }
            }
            if (swatted) break;
        }
    }

    // Normal cursor awareness + smooth cursor petting (without clicking!) -> happy ^_^ eyes, hearts & purring!
    _catPurrCooldown = MAX(0.0, _catPurrCooldown - dt);
    c.lookingAtCursor = NO;
    CGFloat cursorDist = 9999.0;
    if (hasMouse) {
        CGFloat dx = mouseLocal.x - c.x;
        CGFloat dy = mouseLocal.y - (c.y - 26.0);
        cursorDist = hypot(dx, dy);
        CGFloat cursorMoveSpeed = _hasCatLastMouse ? (hypot(mouseLocal.x - _catLastMouseForPet.x, mouseLocal.y - _catLastMouseForPet.y) / MAX(0.005, dt)) : 0.0;
        _catLastMouseForPet = mouseLocal;
        _hasCatLastMouse = YES;

        if (cursorDist < 46.0) {
            if (cursorMoveSpeed > 22.0 && cursorMoveSpeed < 650.0) {
                // Active gentle stroking!
                _catPetTimer += dt * 1.8;
                c.happyTimer = MAX(c.happyTimer, 1.4);
                if (c.heartSpawnCooldown <= 0.0) {
                    [self addPopup:@"❤️" at:CGPointMake(c.x + wsRandRange(-16, 16), c.y - 58.0)];
                    c.heartSpawnCooldown = 0.65;
                }
            } else {
                _catPetTimer += dt * 0.6;
            }
            if (_catPetTimer >= 0.35 && _catPurrCooldown <= 0.0) {
                _catPetTimer = 0.0;
                _catPurrCooldown = 3.5;
                c.happyTimer = 2.8;
                [[WinterAudioEngine shared] playCatPurr];
                c.bubbleText = @"Purr~ ❤️";
                c.bubbleTimer = 2.5;
            }
        } else {
            _catPetTimer = MAX(0.0, _catPetTimer - dt * 2.0);
        }
        if (cursorDist < 170.0 && c.state != CatStateSleeping) {
            c.lookingAtCursor = YES;
            c.lookAngle = atan2(dy, dx);
            if (fabs(dx) > 10.0 && c.state != CatStateStretching) {
                c.dir = (dx >= 0.0) ? 1.0 : -1.0;
            }
            if (cursorDist < 75.0 && mouseLocal.y < c.y - 26.0 &&
                (c.state == CatStateSitting || c.state == CatStateWalking) && wsRandUnit() < 0.025) {
                c.state = CatStatePouncing;
                c.vy = -170.0;
                c.stateTimer = 0.7;
                [self burstSnowAt:CGPointMake(c.x, c.y - 4.0) count:6 physics:physics windowID:c.windowID];
            }
        }
    } else {
        _hasCatLastMouse = NO;
    }

    c.stateTimer -= dt;

    if (c.state == CatStatePouncing) {
        c.vy += 460.0 * dt;
        c.y += c.vy * dt;
        c.x = MIN(maxX, MAX(minX, c.x + c.dir * 45.0 * dt));
        if (c.windowID != 0) c.offsetX = c.x - currentOriginX;
        if (c.y >= surfaceY) {
            c.y = surfaceY;
            c.vy = 0.0;
            c.state = (c.fishCarryTimer > 0.0) ? CatStateWalking : CatStateSitting;
            c.stateTimer = (c.fishCarryTimer > 0.0) ? c.fishCarryTimer : wsRandRange(1.5, 3.0);
            [self burstSnowAt:CGPointMake(c.x, c.y - 2.0) count:5 physics:physics windowID:c.windowID];
        }
    } else if (c.state == CatStateShaking) {
        c.y = surfaceY;
        if (c.stateTimer <= 0.0) {
            c.state = CatStateSitting;
            c.stateTimer = wsRandRange(1.5, 3.0);
        }
    } else if (c.state == CatStateGrooming) {
        c.y = surfaceY;
        if (c.stateTimer <= 0.0) {
            c.state = (wsRandUnit() < 0.40) ? CatStateSleeping : CatStateWalking;
            c.stateTimer = (c.state == CatStateSleeping) ? wsRandRange(7.5, 13.0) : wsRandRange(4.0, 8.0);
        }
    } else if (c.state == CatStateSleeping) {
        c.y = surfaceY;
        if (c.stateTimer <= 0.0) {
            // Wake up with a big cozy stretch!
            c.state = CatStateStretching;
            c.stateTimer = 2.1;
            c.bubbleText = @"Yawn~";
            c.bubbleTimer = 1.6;
        }
    } else if (c.state == CatStateStretching) {
        c.y = surfaceY;
        if (c.stateTimer <= 0.0) {
            c.state = CatStateWalking;
            c.stateTimer = wsRandRange(4.5, 8.5);
            if (wsRandUnit() < 0.35) c.dir = -c.dir;
        }
    } else if (c.state == CatStateWalking) {
        c.y = surfaceY;
        CGFloat walkSpeed = (cursorDist < 160.0) ? 46.0 : 34.0;
        c.x += c.dir * walkSpeed * dt;
        c.walkPhase += dt * 7.5;

        if (c.x < minX) {
            c.x = minX;
            c.dir = 1.0;
        } else if (c.x > maxX) {
            c.x = maxX;
            c.dir = -1.0;
        }
        if (c.windowID != 0) {
            c.offsetX = c.x - currentOriginX;
        }

        if (snowH > 4.0 && wsRandUnit() < 0.06) {
            [physics spawnClumpAt:CGPointMake(c.x - c.dir * 10.0, c.y - 2.0)
                         velocity:CGVectorMake(-c.dir * wsRandRange(15, 45), -wsRandRange(25, 55))
                             size:wsRandRange(1.6, 2.8)
                   ignoreWindowID:c.windowID];
        }

        if (c.stateTimer <= 0.0) {
            if (c.hopCooldown <= 0.0 && wsRandUnit() < 0.55) {
                if ([self tryCatHopToAnotherSurfaceWithPhysics:physics]) {
                    return;
                }
            }
            c.state = CatStateSitting;
            c.stateTimer = wsRandRange(2.5, 5.5);
        }
    } else {
        // Sitting -> naturally transition into grooming, napping, stretching, hopping, or walking
        c.y = surfaceY;
        if (c.fishCarryTimer > 0.0) {
            c.state = CatStateWalking;
            c.stateTimer = c.fishCarryTimer;
        } else if (c.stateTimer <= 0.0) {
            CGFloat roll = wsRandUnit();
            if (roll < 0.22) {
                c.state = CatStateGrooming;
                c.stateTimer = wsRandRange(2.2, 3.6);
            } else if (roll < 0.38) {
                c.state = CatStateSleeping;
                c.stateTimer = wsRandRange(7.0, 12.5);
            } else if (roll < 0.50) {
                c.state = CatStateStretching;
                c.stateTimer = 2.0;
            } else {
                if (c.hopCooldown <= 0.0 && wsRandUnit() < 0.50) {
                    if ([self tryCatHopToAnotherSurfaceWithPhysics:physics]) {
                        return;
                    }
                }
                c.state = CatStateWalking;
                c.stateTimer = wsRandRange(4.0, 8.0);
                if (wsRandUnit() < 0.4) c.dir = -c.dir;
            }
        }
    }
}

- (BOOL)tryCatHopToAnotherSurfaceWithPhysics:(SnowPhysics *)physics {
    // Collect candidate visible windows with enough space
    NSMutableArray<NSNumber *> *candidates = [NSMutableArray array];
    for (NSNumber *idNum in physics.orderedWindowIDs) {
        if (idNum.integerValue == _cat.windowID) continue;
        SnowDrift *d = physics.windowDrifts[idNum];
        if (!d || d.visibleSpans.count == 0) continue;
        // Prefer windows not too close to the very top of screen
        if (d.baseY < 60.0) continue;
        for (NSValue *v in d.visibleSpans) {
            HorizontalSpan s;
            [v getValue:&s];
            if (s.endX - s.startX >= 100.0) {
                [candidates addObject:idNum];
                break;
            }
        }
    }

    // If cat is currently on a window, 35% chance to hop down to bottom
    if (_cat.windowID != 0 && (candidates.count == 0 || wsRandUnit() < 0.35)) {
        CGFloat destX = MAX(70.0, MIN(_bounds.width - 70.0, _cat.x + wsRandRange(-140.0, 140.0)));
        [self startCatJumpToWindowID:0 offsetX:destX targetPoint:CGPointMake(destX, _bounds.height)];
        return YES;
    }

    if (candidates.count == 0) return NO;

    NSNumber *chosenID = candidates[arc4random_uniform((uint32_t)candidates.count)];
    SnowDrift *drift = physics.windowDrifts[chosenID];
    if (!drift) return NO;

    // Pick a wide visible span on that window
    HorizontalSpan bestSpan = { drift.originX + 30.0, drift.originX + drift.width - 30.0 };
    CGFloat bestW = 0;
    for (NSValue *v in drift.visibleSpans) {
        HorizontalSpan s;
        [v getValue:&s];
        if (s.endX - s.startX > bestW) {
            bestW = s.endX - s.startX;
            bestSpan = s;
        }
    }
    CGFloat destX = wsRandRange(bestSpan.startX + 28.0, bestSpan.endX - 28.0);
    [self startCatJumpToWindowID:chosenID.integerValue
                         offsetX:(destX - drift.originX)
                     targetPoint:CGPointMake(destX, drift.baseY)];
    return YES;
}

- (void)startCatJumpToWindowID:(NSInteger)winID offsetX:(CGFloat)offsetX targetPoint:(CGPoint)targetPt {
    _cat.state = CatStateJumpingToLedge;
    _cat.jumpStart = CGPointMake(_cat.x, _cat.y);
    _cat.jumpEnd = targetPt;
    _cat.jumpTargetWindowID = winID;
    _cat.jumpTargetOffsetX = offsetX;
    _cat.jumpProgress = 0.0;
    if (fabs(targetPt.x - _cat.x) > 1.0) {
        _cat.dir = (targetPt.x >= _cat.x) ? 1.0 : -1.0;
    }
}

@end
