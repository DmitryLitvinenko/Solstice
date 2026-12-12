#import "MiniGamesWindow.h"
#import "WinterAudioEngine.h"
#import <QuartzCore/QuartzCore.h>
#import <stdlib.h>
#import <math.h>

#pragma mark - Catch the Fish Mini-Arena View (Cozy Snowy Cat Houses!)

typedef struct {
    CGFloat x, y, vy, wobble;
    int kind; // 0 = silver fish (+10), 1 = gold fish (+25), 2 = ice snowball (-15)
} ArenaDrop;

typedef struct {
    CGFloat x, y, age;
    int pts;
} ArenaPop;

@interface CatchFishArenaView : NSView
@property (nonatomic, copy) void (^onHUDUpdate)(NSInteger score, NSInteger combo, CGFloat timeLeft, BOOL running, BOOL finished);
@property (nonatomic, copy) void (^onRoundFinished)(NSInteger score);
- (void)startRound;
- (void)stopRound;
@end

@implementation CatchFishArenaView {
    NSTimer *_timer;
    CFTimeInterval _lastTime;
    NSTrackingArea *_trackingArea;

    BOOL _running;
    BOOL _finished;
    CGFloat _timeLeft;
    NSInteger _score;
    NSInteger _combo;

    CGFloat _catX;
    CGFloat _targetX;
    CGFloat _catDir;
    CGFloat _walkPhase;
    CGFloat _fishMouthTimer;
    CGFloat _happyTimer;
    CGFloat _shakeTimer;

    ArenaDrop _drops[32];
    NSInteger _dropCount;
    CGFloat _spawnTimer;

    ArenaPop _pops[16];
    NSInteger _popCount;
}

- (BOOL)isFlipped { return YES; }

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.wantsLayer = YES;
        self.layer.cornerRadius = 12.0;
        self.layer.masksToBounds = YES;
        self.layer.borderColor = [NSColor colorWithCalibratedRed:0.65 green:0.86 blue:1.0 alpha:0.35].CGColor;
        self.layer.borderWidth = 1.2;
        _catX = frame.size.width * 0.5;
        _targetX = _catX;
        _catDir = 1.0;
        _timeLeft = 30.0;
    }
    return self;
}

- (void)dealloc {
    [self stopRound];
}

- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    if (_trackingArea) [self removeTrackingArea:_trackingArea];
    _trackingArea = [[NSTrackingArea alloc] initWithRect:self.bounds
                                                 options:(NSTrackingMouseMoved | NSTrackingActiveAlways | NSTrackingInVisibleRect)
                                                   owner:self
                                                userInfo:nil];
    [self addTrackingArea:_trackingArea];
}

- (void)mouseMoved:(NSEvent *)event {
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    _targetX = MAX(32.0, MIN(self.bounds.size.width - 32.0, p.x));
}

- (void)mouseDragged:(NSEvent *)event {
    [self mouseMoved:event];
}

- (void)mouseDown:(NSEvent *)event {
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    _targetX = MAX(32.0, MIN(self.bounds.size.width - 32.0, p.x));
    if (!_running) {
        [self startRound];
    }
}

- (void)startRound {
    [self stopRound];
    _running = YES;
    _finished = NO;
    _timeLeft = 30.0;
    _score = 0;
    _combo = 0;
    _dropCount = 0;
    _popCount = 0;
    _spawnTimer = 0.2;
    _fishMouthTimer = 0.0;
    _happyTimer = 0.0;
    _shakeTimer = 0.0;
    _catX = self.bounds.size.width * 0.5;
    _targetX = _catX;
    _lastTime = CACurrentMediaTime();

    _timer = [NSTimer timerWithTimeInterval:(1.0 / 60.0)
                                     target:self
                                   selector:@selector(tick)
                                   userInfo:nil
                                    repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:_timer forMode:NSRunLoopCommonModes];
    if (self.onHUDUpdate) self.onHUDUpdate(_score, _combo, _timeLeft, YES, NO);
    self.needsDisplay = YES;
}

- (void)stopRound {
    if (_timer) {
        [_timer invalidate];
        _timer = nil;
    }
    _running = NO;
}

- (void)addPop:(int)pts atX:(CGFloat)x y:(CGFloat)y {
    if (_popCount >= 16) return;
    _pops[_popCount++] = (ArenaPop){ x, y, 0.0, pts };
}

- (void)tick {
    CFTimeInterval now = CACurrentMediaTime();
    CGFloat dt = MIN(0.05, MAX(0.001, (CGFloat)(now - _lastTime)));
    _lastTime = now;

    if (!_running) return;

    _timeLeft = MAX(0.0, _timeLeft - dt);
    _fishMouthTimer = MAX(0.0, _fishMouthTimer - dt);
    _happyTimer = MAX(0.0, _happyTimer - dt);
    _shakeTimer = MAX(0.0, _shakeTimer - dt);

    // Responsive cat movement following mouse X inside the arena
    CGFloat dx = _targetX - _catX;
    if (fabs(dx) > 2.5) {
        _catDir = (dx >= 0.0) ? 1.0 : -1.0;
        CGFloat step = MAX(-340.0 * dt, MIN(340.0 * dt, dx * 14.0 * dt));
        _catX = MAX(32.0, MIN(self.bounds.size.width - 32.0, _catX + step));
        _walkPhase += dt * 15.0;
    }

    // Spawn falling fish & snowball hazards
    _spawnTimer -= dt;
    if (_spawnTimer <= 0.0 && _dropCount < 32) {
        _spawnTimer = 0.34 + ((CGFloat)arc4random() / (CGFloat)UINT32_MAX) * 0.24;
        CGFloat rx = 24.0 + ((CGFloat)arc4random() / (CGFloat)UINT32_MAX) * (self.bounds.size.width - 48.0);
        uint32_t roll = arc4random_uniform(100);
        int kind = (roll < 58) ? 0 : ((roll < 76) ? 1 : 2);
        CGFloat vy = (kind == 1) ? 165.0 : ((kind == 2) ? 150.0 : 125.0);
        vy += ((CGFloat)arc4random() / (CGFloat)UINT32_MAX) * 35.0;
        _drops[_dropCount++] = (ArenaDrop){ rx, -12.0, vy, ((CGFloat)arc4random() / (CGFloat)UINT32_MAX) * 6.28, kind };
    }

    CGFloat groundY = self.bounds.size.height - 20.0;
    for (NSInteger i = _dropCount - 1; i >= 0; i--) {
        _drops[i].y += _drops[i].vy * dt;
        _drops[i].wobble += dt * 5.0;
        _drops[i].x += sin(_drops[i].wobble) * 18.0 * dt;

        if (fabs(_drops[i].x - _catX) < 30.0 && fabs(_drops[i].y - (groundY - 18.0)) < 26.0) {
            if (_drops[i].kind == 2) {
                _combo = 0;
                _score = MAX(0, _score - 15);
                _shakeTimer = 0.4;
                [self addPop:-15 atX:_drops[i].x y:_drops[i].y - 10.0];
            } else {
                _combo++;
                int pts = (_drops[i].kind == 1 ? 25 : 10) + (int)MIN(10, (_combo - 1) * 2);
                _score += pts;
                _fishMouthTimer = 0.85;
                _happyTimer = 0.85;
                [self addPop:pts atX:_drops[i].x y:_drops[i].y - 12.0];
                if (_drops[i].kind == 1) [[WinterAudioEngine shared] playCatPurr];
            }
            _drops[i] = _drops[--_dropCount];
            continue;
        }
        if (_drops[i].y > self.bounds.size.height + 16.0) {
            _drops[i] = _drops[--_dropCount];
        }
    }

    for (NSInteger i = _popCount - 1; i >= 0; i--) {
        _pops[i].age += dt;
        _pops[i].y -= 36.0 * dt;
        if (_pops[i].age > 0.75) {
            _pops[i] = _pops[--_popCount];
        }
    }

    if (_timeLeft <= 0.0) {
        [self stopRound];
        _finished = YES;
        _dropCount = 0;
        [[WinterAudioEngine shared] playCatPurr];
        if (self.onRoundFinished) self.onRoundFinished(_score);
    }

    if (self.onHUDUpdate) self.onHUDUpdate(_score, _combo, _timeLeft, _running, _finished);
    self.needsDisplay = YES;
}

- (void)drawCatHouseAtX:(CGFloat)x baseY:(CGFloat)baseY scale:(CGFloat)s inContext:(CGContextRef)ctx {
    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx, x, baseY);
    CGContextScaleCTM(ctx, s, s);

    // Warm cozy wooden cabin walls
    CGContextSetRGBFillColor(ctx, 0.42, 0.27, 0.17, 1.0);
    CGContextFillRect(ctx, CGRectMake(-24, -36, 48, 36));
    // Subtle wood planks
    CGContextSetRGBStrokeColor(ctx, 0.30, 0.18, 0.10, 0.55);
    CGContextSetLineWidth(ctx, 1.0);
    for (int p = 1; p <= 3; p++) {
        CGContextMoveToPoint(ctx, -24, -p * 9.0);
        CGContextAddLineToPoint(ctx, 24, -p * 9.0);
    }
    CGContextStrokePath(ctx);

    // Cute cat-ear arched doorway (dark warm interior)
    CGContextSetRGBFillColor(ctx, 0.14, 0.10, 0.08, 0.92);
    CGContextFillEllipseInRect(ctx, CGRectMake(-10, -21, 20, 22));
    CGContextFillRect(ctx, CGRectMake(-10, -10, 20, 10));
    // Tiny cat-ear cutouts on doorway arch
    CGMutablePathRef ears = CGPathCreateMutable();
    CGPathMoveToPoint(ears, NULL, -9, -17); CGPathAddLineToPoint(ears, NULL, -10, -24); CGPathAddLineToPoint(ears, NULL, -3, -20); CGPathCloseSubpath(ears);
    CGPathMoveToPoint(ears, NULL, 9, -17);  CGPathAddLineToPoint(ears, NULL, 10, -24);  CGPathAddLineToPoint(ears, NULL, 3, -20);  CGPathCloseSubpath(ears);
    CGContextAddPath(ctx, ears);
    CGContextFillPath(ctx);
    CGPathRelease(ears);

    // Warm glowing round attic window
    CGContextSetRGBFillColor(ctx, 1.0, 0.84, 0.36, 0.92);
    CGContextFillEllipseInRect(ctx, CGRectMake(-5.5, -45, 11, 11));
    CGContextSetRGBStrokeColor(ctx, 0.34, 0.20, 0.12, 0.9);
    CGContextSetLineWidth(ctx, 1.1);
    CGContextStrokeEllipseInRect(ctx, CGRectMake(-5.5, -45, 11, 11));

    // Pitched snowy roof
    CGMutablePathRef roof = CGPathCreateMutable();
    CGPathMoveToPoint(roof, NULL, -30, -34);
    CGPathAddLineToPoint(roof, NULL, 0, -58);
    CGPathAddLineToPoint(roof, NULL, 30, -34);
    CGPathCloseSubpath(roof);
    CGContextSetRGBFillColor(ctx, 0.54, 0.22, 0.20, 1.0);
    CGContextAddPath(ctx, roof);
    CGContextFillPath(ctx);
    CGPathRelease(roof);

    // Thick white snow blanket on roof
    CGContextSetRGBStrokeColor(ctx, 0.96, 0.99, 1.0, 0.98);
    CGContextSetLineWidth(ctx, 5.2);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextSetLineJoin(ctx, kCGLineJoinRound);
    CGContextMoveToPoint(ctx, -30, -34);
    CGContextAddLineToPoint(ctx, 0, -58);
    CGContextAddLineToPoint(ctx, 30, -34);
    CGContextStrokePath(ctx);

    CGContextRestoreGState(ctx);
}

- (void)drawArenaBengalAtX:(CGFloat)cx y:(CGFloat)cy inContext:(CGContextRef)ctx {
    CGContextSaveGState(ctx);
    CGFloat bob = fabs(sin(_walkPhase)) * 2.0;
    CGFloat shake = (_shakeTimer > 0.0) ? sin(_shakeTimer * 45.0) * 3.5 : 0.0;
    CGContextTranslateCTM(ctx, cx + shake, cy - bob);
    CGContextScaleCTM(ctx, _catDir * 1.12, 1.12);

    // Contact shadow
    CGContextSetRGBFillColor(ctx, 0.15, 0.25, 0.38, 0.25);
    CGContextFillEllipseInRect(ctx, CGRectMake(-12, -2.5, 24, 5));

    // Tail with dark rings
    CGContextSetRGBStrokeColor(ctx, 0.60, 0.63, 0.68, 1.0);
    CGContextSetLineWidth(ctx, 4.0);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextMoveToPoint(ctx, -10, -11);
    CGContextAddCurveToPoint(ctx, -19, -13, -20, -25, -13 + sin(_walkPhase * 0.6) * 3.0, -29);
    CGContextStrokePath(ctx);

    // Silver-gray Bengal body
    CGContextSetRGBFillColor(ctx, 0.70, 0.73, 0.77, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(-13, -20, 24, 15));
    // White chest
    CGContextSetRGBFillColor(ctx, 0.98, 0.99, 1.0, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(2, -16, 7.5, 9));
    // Charcoal rosettes
    CGContextSetRGBFillColor(ctx, 0.16, 0.18, 0.22, 0.9);
    CGContextFillEllipseInRect(ctx, CGRectMake(-9.5, -16.5, 5.2, 4.2));
    CGContextFillEllipseInRect(ctx, CGRectMake(-2.5, -17.5, 5.0, 4.0));
    CGContextFillEllipseInRect(ctx, CGRectMake(-5.0, -11.5, 4.6, 3.8));
    CGContextSetRGBFillColor(ctx, 0.44, 0.47, 0.52, 0.9);
    CGContextFillEllipseInRect(ctx, CGRectMake(-8.3, -15.6, 2.8, 2.2));
    CGContextFillEllipseInRect(ctx, CGRectMake(-1.4, -16.6, 2.6, 2.0));

    // White paws running!
    CGFloat stride = sin(_walkPhase) * 4.0;
    CGContextSetRGBFillColor(ctx, 0.98, 0.99, 1.0, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(-10 - stride, -5.5, 6, 5));
    CGContextFillEllipseInRect(ctx, CGRectMake(-3 + stride, -5.5, 6, 5));
    CGContextFillEllipseInRect(ctx, CGRectMake(3 - stride, -5.5, 6, 5));
    CGContextFillEllipseInRect(ctx, CGRectMake(8 + stride, -5.5, 6, 5));

    // Head
    CGFloat hx = 9.0, hy = -23.0;
    CGContextSetRGBFillColor(ctx, 0.70, 0.73, 0.77, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(hx - 8.5, hy - 8.0, 17.0, 16.0));
    CGMutablePathRef ears = CGPathCreateMutable();
    CGPathMoveToPoint(ears, NULL, hx - 7, hy - 3); CGPathAddLineToPoint(ears, NULL, hx - 8, hy - 13); CGPathAddLineToPoint(ears, NULL, hx - 1, hy - 6); CGPathCloseSubpath(ears);
    CGPathMoveToPoint(ears, NULL, hx + 1, hy - 6); CGPathAddLineToPoint(ears, NULL, hx + 7, hy - 13); CGPathAddLineToPoint(ears, NULL, hx + 8, hy - 3); CGPathCloseSubpath(ears);
    CGContextAddPath(ctx, ears); CGContextFillPath(ctx); CGPathRelease(ears);

    // Emerald eyes (or happy ^_^ when catching fish!)
    if (_happyTimer > 0.0) {
        CGContextSetRGBStrokeColor(ctx, 0.12, 0.14, 0.16, 1.0);
        CGContextSetLineWidth(ctx, 1.5);
        CGContextAddArc(ctx, hx - 2.0, hy, 2.1, M_PI + 0.2, 2.0 * M_PI - 0.2, 0);
        CGContextStrokePath(ctx);
        CGContextAddArc(ctx, hx + 4.0, hy, 2.1, M_PI + 0.2, 2.0 * M_PI - 0.2, 0);
        CGContextStrokePath(ctx);
    } else {
        CGContextSetRGBFillColor(ctx, 0.22, 0.80, 0.44, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(hx - 3.6, hy - 2.6, 3.4, 3.6));
        CGContextFillEllipseInRect(ctx, CGRectMake(hx + 2.4, hy - 2.6, 3.4, 3.6));
        CGContextSetRGBFillColor(ctx, 0.08, 0.10, 0.12, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(hx - 2.7, hy - 1.9, 1.7, 2.2));
        CGContextFillEllipseInRect(ctx, CGRectMake(hx + 3.3, hy - 1.9, 1.7, 2.2));
    }

    // Pink nose & crisp white whiskers on both cheeks!
    CGContextSetRGBFillColor(ctx, 0.84, 0.54, 0.58, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(hx + 0.2, hy + 0.7, 2.6, 2.0));

    CGContextSetRGBStrokeColor(ctx, 1.0, 1.0, 1.0, 0.96);
    CGContextSetLineWidth(ctx, 1.2);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    // Front whiskers
    CGContextMoveToPoint(ctx, hx + 4.8, hy + 0.9); CGContextAddLineToPoint(ctx, hx + 12.5, hy - 0.6);
    CGContextMoveToPoint(ctx, hx + 5.0, hy + 2.1); CGContextAddLineToPoint(ctx, hx + 13.0, hy + 2.1);
    CGContextMoveToPoint(ctx, hx + 4.8, hy + 3.3); CGContextAddLineToPoint(ctx, hx + 12.2, hy + 4.8);
    // Back whiskers
    CGContextMoveToPoint(ctx, hx - 3.4, hy + 0.9); CGContextAddLineToPoint(ctx, hx - 10.5, hy - 0.5);
    CGContextMoveToPoint(ctx, hx - 3.6, hy + 2.1); CGContextAddLineToPoint(ctx, hx - 11.0, hy + 2.1);
    CGContextMoveToPoint(ctx, hx - 3.4, hy + 3.3); CGContextAddLineToPoint(ctx, hx - 10.2, hy + 4.6);
    CGContextStrokePath(ctx);

    // Fish in mouth right after a catch!
    if (_fishMouthTimer > 0.0) {
        CGContextSetRGBFillColor(ctx, 0.54, 0.82, 0.98, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(hx + 4.5, hy + 1.0, 10.0, 5.0));
        CGContextSetRGBFillColor(ctx, 0.34, 0.62, 0.88, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(hx + 12.5, hy + 0.5, 4.0, 6.0));
    }

    CGContextRestoreGState(ctx);
}

- (void)drawRect:(NSRect)dirtyRect {
    CGContextRef ctx = [[NSGraphicsContext currentContext] CGContext];
    if (!ctx) return;
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;

    // 1. Cozy winter night sky gradient
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat skyComps[8] = { 0.07, 0.12, 0.24, 1.0, 0.16, 0.26, 0.44, 1.0 };
    CGFloat locs[2] = { 0.0, 1.0 };
    CGGradientRef sky = CGGradientCreateWithColorComponents(cs, skyComps, locs, 2);
    CGContextDrawLinearGradient(ctx, sky, CGPointMake(0, 0), CGPointMake(0, h), 0);
    CGGradientRelease(sky);
    CGColorSpaceRelease(cs);

    // 2. Twinkling stars & crescent moon
    CGContextSetRGBFillColor(ctx, 1.0, 0.98, 0.86, 0.78);
    const CGFloat stars[9][2] = {
        {0.08, 22}, {0.20, 42}, {0.33, 18}, {0.48, 36},
        {0.62, 24}, {0.75, 48}, {0.86, 62}, {0.14, 68}, {0.56, 60}
    };
    for (int i = 0; i < 9; i++) {
        CGContextFillEllipseInRect(ctx, CGRectMake(stars[i][0] * w, stars[i][1], 2.2, 2.2));
    }
    CGContextSetRGBFillColor(ctx, 1.0, 0.95, 0.76, 0.92);
    CGContextFillEllipseInRect(ctx, CGRectMake(w - 52, 16, 22, 22));
    CGContextSetRGBFillColor(ctx, 0.09, 0.15, 0.28, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(w - 45, 14, 20, 20));

    // 3. Distant snowy pine tree + two cozy cat houses!
    CGFloat groundY = h - 24.0;
    // Mini pine tree in center-back
    CGContextSetRGBFillColor(ctx, 0.10, 0.32, 0.24, 0.95);
    for (int tier = 0; tier < 3; tier++) {
        CGFloat ty = groundY - 68.0 + tier * 17.0;
        CGFloat hw = 12.0 + tier * 8.0;
        CGMutablePathRef tr = CGPathCreateMutable();
        CGPathMoveToPoint(tr, NULL, w * 0.5, ty);
        CGPathAddLineToPoint(tr, NULL, w * 0.5 - hw, ty + 23.0);
        CGPathAddLineToPoint(tr, NULL, w * 0.5 + hw, ty + 23.0);
        CGPathCloseSubpath(tr);
        CGContextAddPath(ctx, tr); CGContextFillPath(ctx); CGPathRelease(tr);
    }
    [self drawCatHouseAtX:54.0 baseY:groundY + 2.0 scale:0.98 inContext:ctx];
    [self drawCatHouseAtX:w - 54.0 baseY:groundY + 2.0 scale:0.98 inContext:ctx];

    // 4. Solid snowy ground hill
    CGMutablePathRef hill = CGPathCreateMutable();
    CGPathMoveToPoint(hill, NULL, 0, groundY + 2);
    CGPathAddQuadCurveToPoint(hill, NULL, w * 0.5, groundY - 8, w, groundY + 2);
    CGPathAddLineToPoint(hill, NULL, w, h);
    CGPathAddLineToPoint(hill, NULL, 0, h);
    CGPathCloseSubpath(hill);
    CGContextSetRGBFillColor(ctx, 0.95, 0.98, 1.0, 1.0);
    CGContextAddPath(ctx, hill);
    CGContextFillPath(ctx);
    CGPathRelease(hill);

    // 5. Falling fish & ice snowballs
    for (NSInteger i = 0; i < _dropCount; i++) {
        ArenaDrop d = _drops[i];
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx, d.x, d.y);
        if (d.kind == 2) {
            // Icy snowball hazard
            CGContextSetRGBFillColor(ctx, 0.45, 0.80, 1.0, 0.35);
            CGContextFillEllipseInRect(ctx, CGRectMake(-12, -12, 24, 24));
            CGContextSetRGBFillColor(ctx, 0.92, 0.97, 1.0, 1.0);
            CGContextFillEllipseInRect(ctx, CGRectMake(-8, -8, 16, 16));
            CGContextSetRGBStrokeColor(ctx, 0.28, 0.65, 0.98, 0.95);
            CGContextSetLineWidth(ctx, 1.4);
            CGContextStrokeEllipseInRect(ctx, CGRectMake(-8, -8, 16, 16));
        } else {
            BOOL gold = (d.kind == 1);
            CGContextRotateCTM(ctx, M_PI * 0.48 + sin(d.wobble) * 0.2);
            if (gold) {
                CGContextSetRGBFillColor(ctx, 1.0, 0.84, 0.24, 0.35);
                CGContextFillEllipseInRect(ctx, CGRectMake(-13, -10, 26, 20));
                CGContextSetRGBFillColor(ctx, 1.0, 0.78, 0.16, 1.0);
            } else {
                CGContextSetRGBFillColor(ctx, 0.48, 0.78, 0.98, 1.0);
            }
            CGContextFillEllipseInRect(ctx, CGRectMake(-8.5, -5.0, 16.0, 10.0));
            CGMutablePathRef fin = CGPathCreateMutable();
            CGPathMoveToPoint(fin, NULL, 7.0, 0); CGPathAddLineToPoint(fin, NULL, 12.5, -5.0);
            CGPathAddLineToPoint(fin, NULL, 11.0, 0); CGPathAddLineToPoint(fin, NULL, 12.5, 5.0);
            CGPathCloseSubpath(fin);
            CGContextAddPath(ctx, fin); CGContextFillPath(ctx); CGPathRelease(fin);
            CGContextSetRGBFillColor(ctx, 0.10, 0.12, 0.16, 1.0);
            CGContextFillEllipseInRect(ctx, CGRectMake(-5.5, -2.0, 2.0, 2.0));
        }
        CGContextRestoreGState(ctx);
    }

    // 6. Silver Bengal cat running between the cat houses!
    [self drawArenaBengalAtX:_catX y:groundY inContext:ctx];

    // 7. Score popups
    for (NSInteger i = 0; i < _popCount; i++) {
        ArenaPop p = _pops[i];
        CGFloat a = MAX(0.0, 1.0 - p.age / 0.75);
        NSString *txt = (p.pts > 0) ? [NSString stringWithFormat:@"+%d 🐟", p.pts] : @"-15 ❄️";
        NSColor *col = (p.pts >= 25) ? [NSColor colorWithCalibratedRed:1.0 green:0.88 blue:0.30 alpha:a]
                     : (p.pts > 0)   ? [NSColor colorWithCalibratedRed:0.65 green:0.98 blue:0.82 alpha:a]
                                     : [NSColor colorWithCalibratedRed:1.0 green:0.52 blue:0.52 alpha:a];
        NSDictionary *attrs = @{ NSFontAttributeName: [NSFont boldSystemFontOfSize:11], NSForegroundColorAttributeName: col };
        [txt drawAtPoint:NSMakePoint(p.x - 16, p.y) withAttributes:attrs];
    }

    // 8. Start / Time's Up overlay banner inside arena
    if (!_running) {
        CGContextSetRGBFillColor(ctx, 0.05, 0.09, 0.16, 0.56);
        CGContextFillRect(ctx, CGRectMake(24, h * 0.30, w - 48, 72));
        NSString *head = _finished ? [NSString stringWithFormat:@"🏆 Score: %ld", (long)_score] : @"🐟 Catch the Fish!";
        NSString *sub  = _finished ? @"Click inside arena to play again" : @"Click to start • Move mouse to catch 🐟 & dodge ❄️";
        NSDictionary *hAttrs = @{ NSFontAttributeName: [NSFont boldSystemFontOfSize:15], NSForegroundColorAttributeName: [NSColor whiteColor] };
        NSDictionary *sAttrs = @{ NSFontAttributeName: [NSFont systemFontOfSize:10.5 weight:NSFontWeightMedium],
                                  NSForegroundColorAttributeName: [NSColor colorWithCalibratedRed:0.84 green:0.94 blue:1.0 alpha:0.95] };
        NSSize hSz = [head sizeWithAttributes:hAttrs];
        NSSize sSz = [sub sizeWithAttributes:sAttrs];
        [head drawAtPoint:NSMakePoint((w - hSz.width) * 0.5, h * 0.30 + 14) withAttributes:hAttrs];
        [sub drawAtPoint:NSMakePoint((w - sSz.width) * 0.5, h * 0.30 + 40) withAttributes:sAttrs];
    }
}

@end

#pragma mark - Snowball Breaker View (Cozy Winter Arkanoid!)

typedef struct {
    CGFloat x, y, vx, vy;
    BOOL active;
} BreakerBall;

typedef struct {
    int hp;
    int maxHP;
    int colorIdx;
} BreakerBrick;

typedef struct {
    CGFloat x, y, vy;
    int kind; // 0 = Wide Paddle, 1 = Multi-Ball, 2 = Extra Life
    BOOL active;
} BreakerPower;

typedef struct {
    CGFloat x, y, vx, vy, age;
    int colorIdx;
} BreakerSpark;

static const int kBrkRows = 5;
static const int kBrkCols = 8;

@interface SnowballBreakerView : NSView
@property (nonatomic, copy) void (^onHUDUpdate)(NSInteger score, NSInteger lives, NSInteger level);
@property (nonatomic, copy) void (^onGameOver)(NSInteger score, NSInteger level);
- (void)startNewGame;
- (void)stopGame;
@end

@implementation SnowballBreakerView {
    NSTimer *_timer;
    CFTimeInterval _lastTime;
    NSTrackingArea *_trackingArea;

    BOOL _running;
    BOOL _gameOver;
    BOOL _ballStuck;
    NSInteger _score;
    NSInteger _lives;
    NSInteger _level;

    CGFloat _paddleX;
    CGFloat _targetX;
    CGFloat _wideTimer;

    BreakerBall _balls[3];
    BreakerBrick _bricks[kBrkRows][kBrkCols];
    BreakerPower _powers[8];
    BreakerSpark _sparks[36];
    NSInteger _sparkCount;
}

- (BOOL)isFlipped { return YES; }

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.wantsLayer = YES;
        self.layer.cornerRadius = 12.0;
        self.layer.masksToBounds = YES;
        self.layer.borderColor = [NSColor colorWithCalibratedRed:0.65 green:0.86 blue:1.0 alpha:0.35].CGColor;
        self.layer.borderWidth = 1.2;
        _paddleX = frame.size.width * 0.5;
        _targetX = _paddleX;
        _lives = 3;
        _level = 1;
        [self buildLevel:1];
        [self resetBallOnPaddle];
    }
    return self;
}

- (void)dealloc {
    [self stopGame];
}

- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    if (_trackingArea) [self removeTrackingArea:_trackingArea];
    _trackingArea = [[NSTrackingArea alloc] initWithRect:self.bounds
                                                 options:(NSTrackingMouseMoved | NSTrackingActiveAlways | NSTrackingInVisibleRect)
                                                   owner:self
                                                userInfo:nil];
    [self addTrackingArea:_trackingArea];
}

- (CGFloat)currentPaddleWidth {
    return (_wideTimer > 0.0) ? 104.0 : 68.0;
}

- (void)mouseMoved:(NSEvent *)event {
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    CGFloat half = [self currentPaddleWidth] * 0.5 + 4.0;
    _targetX = MAX(half, MIN(self.bounds.size.width - half, p.x));
}

- (void)mouseDragged:(NSEvent *)event {
    [self mouseMoved:event];
}

- (void)mouseDown:(NSEvent *)event {
    [self mouseMoved:event];
    if (!_running) {
        [self startNewGame];
    } else if (_ballStuck) {
        [self launchStuckBall];
    }
}

- (void)buildLevel:(NSInteger)lvl {
    for (int r = 0; r < kBrkRows; r++) {
        for (int c = 0; c < kBrkCols; c++) {
            int hp = (r == 0 || (lvl >= 2 && r == 1 && ((c + (int)lvl) % 2 == 0))) ? 2 : 1;
            _bricks[r][c].hp = hp;
            _bricks[r][c].maxHP = hp;
            _bricks[r][c].colorIdx = r;
        }
    }
    for (int i = 0; i < 8; i++) _powers[i].active = NO;
}

- (void)resetBallOnPaddle {
    for (int i = 0; i < 3; i++) _balls[i].active = NO;
    CGFloat padY = self.bounds.size.height - 24.0;
    _balls[0].x = _paddleX;
    _balls[0].y = padY - 10.0;
    _balls[0].vx = 0.0;
    _balls[0].vy = 0.0;
    _balls[0].active = YES;
    _ballStuck = YES;
}

- (void)launchStuckBall {
    _ballStuck = NO;
    CGFloat spd = MIN(310.0, 225.0 + (_level - 1) * 20.0);
    CGFloat ang = -M_PI * 0.5 + (((CGFloat)arc4random_uniform(100) / 100.0) - 0.5) * 0.65;
    _balls[0].vx = cos(ang) * spd;
    _balls[0].vy = sin(ang) * spd;
}

- (void)startNewGame {
    [self stopGame];
    _running = YES;
    _gameOver = NO;
    _score = 0;
    _lives = 3;
    _level = 1;
    _wideTimer = 0.0;
    _sparkCount = 0;
    _paddleX = self.bounds.size.width * 0.5;
    _targetX = _paddleX;
    [self buildLevel:1];
    [self resetBallOnPaddle];
    [self launchStuckBall];

    _lastTime = CACurrentMediaTime();
    _timer = [NSTimer timerWithTimeInterval:(1.0 / 60.0)
                                     target:self
                                   selector:@selector(tick)
                                   userInfo:nil
                                    repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:_timer forMode:NSRunLoopCommonModes];
    if (self.onHUDUpdate) self.onHUDUpdate(_score, _lives, _level);
    [self setNeedsDisplay:YES];
}

- (void)stopGame {
    if (_timer) {
        [_timer invalidate];
        _timer = nil;
    }
    _running = NO;
    [self setNeedsDisplay:YES];
}

- (void)spawnSparksAtX:(CGFloat)x y:(CGFloat)y colorIdx:(int)cIdx {
    for (int k = 0; k < 5; k++) {
        if (_sparkCount >= 36) break;
        BreakerSpark sp;
        sp.x = x;
        sp.y = y;
        CGFloat ang = ((CGFloat)arc4random_uniform(628)) * 0.01;
        CGFloat spd = 45.0 + (CGFloat)arc4random_uniform(85);
        sp.vx = cos(ang) * spd;
        sp.vy = sin(ang) * spd;
        sp.age = 0.0;
        sp.colorIdx = cIdx;
        _sparks[_sparkCount++] = sp;
    }
}

- (void)maybeSpawnPowerAtX:(CGFloat)x y:(CGFloat)y {
    if (arc4random_uniform(100) >= 20) return;
    for (int i = 0; i < 8; i++) {
        if (!_powers[i].active) {
            _powers[i].active = YES;
            _powers[i].x = x;
            _powers[i].y = y;
            _powers[i].vy = 92.0;
            uint32_t roll = arc4random_uniform(100);
            _powers[i].kind = (roll < 48) ? 0 : (roll < 88 ? 1 : 2);
            break;
        }
    }
}

- (void)spawnExtraBall {
    int srcIdx = -1;
    for (int i = 0; i < 3; i++) {
        if (_balls[i].active) { srcIdx = i; break; }
    }
    if (srcIdx < 0) return;
    for (int i = 0; i < 3; i++) {
        if (!_balls[i].active) {
            _balls[i] = _balls[srcIdx];
            _balls[i].vx = -_balls[srcIdx].vx * 0.92 + ((i == 1) ? 35.0 : -35.0);
            _balls[i].vy = -fabs(_balls[srcIdx].vy);
            if (fabs(_balls[i].vy) < 120.0) _balls[i].vy = -190.0;
            _balls[i].active = YES;
            break;
        }
    }
}

- (void)tick {
    if (!_running) return;
    CFTimeInterval now = CACurrentMediaTime();
    CGFloat dt = (CGFloat)MIN(0.04, MAX(0.004, now - _lastTime));
    _lastTime = now;

    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    CGFloat padW = [self currentPaddleWidth];
    CGFloat padH = 11.0;
    CGFloat padY = h - 24.0;
    CGFloat rBall = 5.5;

    if (_wideTimer > 0.0) _wideTimer = MAX(0.0, _wideTimer - dt);

    // Smooth paddle tracking
    CGFloat dx = _targetX - _paddleX;
    _paddleX += dx * MIN(1.0, dt * 22.0);
    _paddleX = MAX(padW * 0.5 + 4.0, MIN(w - padW * 0.5 - 4.0, _paddleX));

    // Brick geometry
    CGFloat marginX = 14.0;
    CGFloat topOffset = 22.0;
    CGFloat gap = 4.0;
    CGFloat bw = (w - marginX * 2.0 - gap * (kBrkCols - 1)) / (CGFloat)kBrkCols;
    CGFloat bh = 16.0;

    if (_ballStuck) {
        _balls[0].x = _paddleX;
        _balls[0].y = padY - rBall - 1.5;
    } else {
        int activeCount = 0;
        for (int b = 0; b < 3; b++) {
            if (!_balls[b].active) continue;
            BreakerBall *ball = &_balls[b];
            ball->x += ball->vx * dt;
            ball->y += ball->vy * dt;

            // Wall bounces
            if (ball->x < rBall + 2.0) { ball->x = rBall + 2.0; ball->vx = fabs(ball->vx); }
            if (ball->x > w - rBall - 2.0) { ball->x = w - rBall - 2.0; ball->vx = -fabs(ball->vx); }
            if (ball->y < rBall + 2.0) { ball->y = rBall + 2.0; ball->vy = fabs(ball->vy); }

            // Paddle bounce
            if (ball->vy > 0.0 &&
                ball->y + rBall >= padY &&
                ball->y - rBall <= padY + padH &&
                ball->x >= _paddleX - padW * 0.5 - rBall &&
                ball->x <= _paddleX + padW * 0.5 + rBall) {
                CGFloat rel = (ball->x - _paddleX) / (padW * 0.5);
                rel = MAX(-0.92, MIN(0.92, rel));
                CGFloat spd = hypot(ball->vx, ball->vy);
                spd = MIN(340.0, MAX(220.0, spd * 1.012));
                CGFloat ang = -M_PI * 0.5 + rel * 1.05;
                ball->vx = cos(ang) * spd;
                ball->vy = sin(ang) * spd;
                ball->y = padY - rBall - 0.5;
            }

            // Brick collisions
            BOOL hitBrick = NO;
            for (int r = 0; r < kBrkRows && !hitBrick; r++) {
                for (int c = 0; c < kBrkCols && !hitBrick; c++) {
                    if (_bricks[r][c].hp <= 0) continue;
                    CGFloat bx = marginX + c * (bw + gap);
                    CGFloat by = topOffset + r * (bh + gap);
                    if (ball->x + rBall >= bx && ball->x - rBall <= bx + bw &&
                        ball->y + rBall >= by && ball->y - rBall <= by + bh) {
                        hitBrick = YES;
                        CGFloat overlapL = (ball->x + rBall) - bx;
                        CGFloat overlapR = (bx + bw) - (ball->x - rBall);
                        CGFloat overlapT = (ball->y + rBall) - by;
                        CGFloat overlapB = (by + bh) - (ball->y - rBall);
                        CGFloat minX = MIN(overlapL, overlapR);
                        CGFloat minY = MIN(overlapT, overlapB);
                        if (minX < minY) ball->vx = -ball->vx;
                        else             ball->vy = -ball->vy;

                        _bricks[r][c].hp--;
                        if (_bricks[r][c].hp <= 0) {
                            _score += (r == 0 ? 25 : 10);
                            [self spawnSparksAtX:(bx + bw * 0.5) y:(by + bh * 0.5) colorIdx:_bricks[r][c].colorIdx];
                            [self maybeSpawnPowerAtX:(bx + bw * 0.5) y:(by + bh * 0.5)];
                        } else {
                            _score += 5;
                            [self spawnSparksAtX:(bx + bw * 0.5) y:(by + bh * 0.5) colorIdx:0];
                        }
                    }
                }
            }

            // Bottom miss
            if (ball->y > h + 12.0) {
                ball->active = NO;
            } else {
                activeCount++;
            }
        }

        if (activeCount == 0) {
            _lives--;
            if (_lives <= 0) {
                _lives = 0;
                _gameOver = YES;
                [self stopGame];
                if (self.onHUDUpdate) self.onHUDUpdate(_score, _lives, _level);
                if (self.onGameOver) self.onGameOver(_score, _level);
                return;
            } else {
                [self resetBallOnPaddle];
            }
        }
    }

    // Check if level cleared
    BOOL anyLeft = NO;
    for (int r = 0; r < kBrkRows && !anyLeft; r++) {
        for (int c = 0; c < kBrkCols && !anyLeft; c++) {
            if (_bricks[r][c].hp > 0) anyLeft = YES;
        }
    }
    if (!anyLeft) {
        _level++;
        _score += 100;
        [[WinterAudioEngine shared] playCatPurr];
        [self buildLevel:_level];
        [self resetBallOnPaddle];
        [self launchStuckBall];
    }

    // Power-ups update
    for (int i = 0; i < 8; i++) {
        if (!_powers[i].active) continue;
        _powers[i].y += _powers[i].vy * dt;
        if (_powers[i].y >= padY - 8.0 && _powers[i].y <= padY + padH + 6.0 &&
            fabs(_powers[i].x - _paddleX) <= padW * 0.5 + 10.0) {
            int k = _powers[i].kind;
            _powers[i].active = NO;
            _score += 15;
            if (k == 0) {
                _wideTimer = 10.0;
            } else if (k == 1) {
                [self spawnExtraBall];
            } else if (k == 2) {
                _lives = MIN(3, _lives + 1);
            }
        } else if (_powers[i].y > h + 16.0) {
            _powers[i].active = NO;
        }
    }

    // Sparks update
    for (NSInteger i = _sparkCount - 1; i >= 0; i--) {
        _sparks[i].x += _sparks[i].vx * dt;
        _sparks[i].y += _sparks[i].vy * dt;
        _sparks[i].vy += 180.0 * dt;
        _sparks[i].age += dt;
        if (_sparks[i].age > 0.45) {
            _sparks[i] = _sparks[--_sparkCount];
        }
    }

    if (self.onHUDUpdate) self.onHUDUpdate(_score, _lives, _level);
    [self setNeedsDisplay:YES];
}

- (void)drawRect:(NSRect)dirtyRect {
    CGContextRef ctx = [[NSGraphicsContext currentContext] CGContext];
    if (!ctx) return;
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;

    // 1. Deep winter sky backdrop
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat skyComps[8] = { 0.06, 0.11, 0.22, 1.0, 0.12, 0.20, 0.36, 1.0 };
    CGFloat locs[2] = { 0.0, 1.0 };
    CGGradientRef sky = CGGradientCreateWithColorComponents(cs, skyComps, locs, 2);
    CGContextDrawLinearGradient(ctx, sky, CGPointMake(0, 0), CGPointMake(0, h), 0);
    CGGradientRelease(sky);
    CGColorSpaceRelease(cs);

    // Subtle stars
    CGContextSetRGBFillColor(ctx, 1.0, 0.98, 0.90, 0.45);
    const CGFloat bgStars[7][2] = { {0.10, 0.56}, {0.26, 0.72}, {0.44, 0.62}, {0.63, 0.76}, {0.82, 0.58}, {0.91, 0.78}, {0.35, 0.84} };
    for (int i = 0; i < 7; i++) {
        CGContextFillEllipseInRect(ctx, CGRectMake(bgStars[i][0] * w, bgStars[i][1] * h, 2.0, 2.0));
    }

    // 2. Frosted ice bricks
    static const CGFloat rowColors[5][3] = {
        { 0.60, 0.88, 1.00 }, // Row 0: Glacial crystal (2 HP)
        { 0.34, 0.72, 0.98 }, // Row 1: Ice blue
        { 0.92, 0.40, 0.42 }, // Row 2: Festive cranberry
        { 0.96, 0.74, 0.30 }, // Row 3: Warm gold
        { 0.34, 0.82, 0.58 }  // Row 4: Winter pine mint
    };
    CGFloat marginX = 14.0;
    CGFloat topOffset = 22.0;
    CGFloat gap = 4.0;
    CGFloat bw = (w - marginX * 2.0 - gap * (kBrkCols - 1)) / (CGFloat)kBrkCols;
    CGFloat bh = 16.0;

    for (int r = 0; r < kBrkRows; r++) {
        for (int c = 0; c < kBrkCols; c++) {
            BreakerBrick br = _bricks[r][c];
            if (br.hp <= 0) continue;
            CGFloat bx = marginX + c * (bw + gap);
            CGFloat by = topOffset + r * (bh + gap);
            const CGFloat *rgb = rowColors[br.colorIdx % 5];

            CGPathRef bp = CGPathCreateWithRoundedRect(CGRectMake(bx, by, bw, bh), 4.0, 4.0, NULL);
            CGContextSetRGBFillColor(ctx, rgb[0], rgb[1], rgb[2], (br.hp == 2) ? 0.96 : 0.86);
            CGContextAddPath(ctx, bp);
            CGContextFillPath(ctx);
            CGPathRelease(bp);

            // Snow highlight along top edge of each brick
            CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, 0.42);
            CGContextFillRect(ctx, CGRectMake(bx + 2.5, by + 1.5, bw - 5.0, 3.0));

            // Crack line if a 2-HP crystal brick has been chipped
            if (br.maxHP == 2 && br.hp == 1) {
                CGContextSetRGBStrokeColor(ctx, 0.10, 0.24, 0.42, 0.85);
                CGContextSetLineWidth(ctx, 1.2);
                CGContextMoveToPoint(ctx, bx + bw * 0.35, by + 2.0);
                CGContextAddLineToPoint(ctx, bx + bw * 0.52, by + bh * 0.55);
                CGContextAddLineToPoint(ctx, bx + bw * 0.68, by + bh - 2.0);
                CGContextStrokePath(ctx);
            }
        }
    }

    // 3. Falling power-up capsules
    for (int i = 0; i < 8; i++) {
        if (!_powers[i].active) continue;
        BreakerPower p = _powers[i];
        CGFloat pw = 24.0, ph = 13.0;
        CGPathRef cp = CGPathCreateWithRoundedRect(CGRectMake(p.x - pw * 0.5, p.y - ph * 0.5, pw, ph), 6.5, 6.5, NULL);
        if (p.kind == 0)      CGContextSetRGBFillColor(ctx, 0.98, 0.78, 0.24, 0.96);
        else if (p.kind == 1) CGContextSetRGBFillColor(ctx, 0.40, 0.85, 1.00, 0.96);
        else                  CGContextSetRGBFillColor(ctx, 0.96, 0.36, 0.44, 0.96);
        CGContextAddPath(ctx, cp);
        CGContextFillPath(ctx);
        CGPathRelease(cp);

        NSString *sym = (p.kind == 0) ? @"↔" : (p.kind == 1 ? @"×2" : @"♥");
        NSDictionary *pa = @{ NSFontAttributeName: [NSFont boldSystemFontOfSize:9.5], NSForegroundColorAttributeName: [NSColor colorWithCalibratedWhite:0.08 alpha:1.0] };
        NSSize sz = [sym sizeWithAttributes:pa];
        [sym drawAtPoint:NSMakePoint(p.x - sz.width * 0.5, p.y - sz.height * 0.5) withAttributes:pa];
    }

    // 4. Snow-sled paddle
    CGFloat padW = [self currentPaddleWidth];
    CGFloat padH = 11.0;
    CGFloat padY = h - 24.0;
    CGPathRef pp = CGPathCreateWithRoundedRect(CGRectMake(_paddleX - padW * 0.5, padY, padW, padH), 5.5, 5.5, NULL);
    if (_wideTimer > 0.0) {
        CGContextSetRGBFillColor(ctx, 1.0, 0.80, 0.30, 1.0);
    } else {
        CGContextSetRGBFillColor(ctx, 0.88, 0.26, 0.26, 1.0);
    }
    CGContextAddPath(ctx, pp);
    CGContextFillPath(ctx);
    CGPathRelease(pp);
    // Snowy top cap on paddle
    CGPathRef cap = CGPathCreateWithRoundedRect(CGRectMake(_paddleX - padW * 0.5 + 2.0, padY + 1.0, padW - 4.0, 4.0), 2.0, 2.0, NULL);
    CGContextSetRGBFillColor(ctx, 0.96, 0.99, 1.0, 0.95);
    CGContextAddPath(ctx, cap);
    CGContextFillPath(ctx);
    CGPathRelease(cap);

    // 5. Snowballs
    for (int b = 0; b < 3; b++) {
        if (!_balls[b].active) continue;
        BreakerBall ball = _balls[b];
        CGContextSetRGBFillColor(ctx, 0.58, 0.88, 1.0, 0.35);
        CGContextFillEllipseInRect(ctx, CGRectMake(ball.x - 8.5, ball.y - 8.5, 17.0, 17.0));
        CGContextSetRGBFillColor(ctx, 0.98, 0.99, 1.0, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(ball.x - 5.5, ball.y - 5.5, 11.0, 11.0));
    }

    // 6. Ice shatter sparks
    for (NSInteger i = 0; i < _sparkCount; i++) {
        BreakerSpark sp = _sparks[i];
        CGFloat a = MAX(0.0, 1.0 - sp.age / 0.45);
        const CGFloat *rgb = rowColors[sp.colorIdx % 5];
        CGContextSetRGBFillColor(ctx, rgb[0], rgb[1], rgb[2], a);
        CGContextFillRect(ctx, CGRectMake(sp.x - 2.0, sp.y - 2.0, 4.0, 4.0));
    }

    // 7. Start / Game Over / Launch hint overlay
    if (!_running) {
        CGContextSetRGBFillColor(ctx, 0.05, 0.09, 0.16, 0.62);
        CGPathRef box = CGPathCreateWithRoundedRect(CGRectMake(24, h * 0.42, w - 48, 72), 10.0, 10.0, NULL);
        CGContextAddPath(ctx, box); CGContextFillPath(ctx); CGPathRelease(box);

        NSString *head = _gameOver ? [NSString stringWithFormat:@"🏆 Score: %ld (Lvl %ld)", (long)_score, (long)_level] : @"🧱 Snowball Breaker!";
        NSString *sub  = _gameOver ? @"Click inside arena to play again" : @"Click to start • Move mouse to bounce snowball";
        NSDictionary *hAttrs = @{ NSFontAttributeName: [NSFont boldSystemFontOfSize:15], NSForegroundColorAttributeName: [NSColor whiteColor] };
        NSDictionary *sAttrs = @{ NSFontAttributeName: [NSFont systemFontOfSize:10.5 weight:NSFontWeightMedium],
                                  NSForegroundColorAttributeName: [NSColor colorWithCalibratedRed:0.84 green:0.94 blue:1.0 alpha:0.95] };
        NSSize hSz = [head sizeWithAttributes:hAttrs];
        NSSize sSz = [sub sizeWithAttributes:sAttrs];
        [head drawAtPoint:NSMakePoint((w - hSz.width) * 0.5, h * 0.42 + 14) withAttributes:hAttrs];
        [sub drawAtPoint:NSMakePoint((w - sSz.width) * 0.5, h * 0.42 + 40) withAttributes:sAttrs];
    } else if (_ballStuck) {
        NSString *hint = @"Click to launch snowball ❄️";
        NSDictionary *ha = @{ NSFontAttributeName: [NSFont systemFontOfSize:11 weight:NSFontWeightSemibold],
                              NSForegroundColorAttributeName: [NSColor colorWithCalibratedRed:0.86 green:0.96 blue:1.0 alpha:0.92] };
        NSSize sz = [hint sizeWithAttributes:ha];
        [hint drawAtPoint:NSMakePoint((w - sz.width) * 0.5, h * 0.62) withAttributes:ha];
    }
}

@end

#pragma mark - Floating Mini-Games Panel Controller

@interface MiniGamesWindowController () <NSWindowDelegate>
@end

@implementation MiniGamesWindowController {
    NSPanel *_panel;
    NSSegmentedControl *_gameSwitch;
    NSView *_tttContainer;
    NSView *_memContainer;
    NSView *_fishContainer;
    NSView *_breakerContainer;

    // Tic-Tac-Toe state
    NSSegmentedControl *_tttModeControl;
    NSTextField *_tttStatusLabel;
    NSTextField *_tttScoreLabel;
    NSMutableArray<NSButton *> *_tttButtons;
    int _board[9];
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

    // Catch the Fish Arena state
    NSTextField *_fishHUDLabel;
    CatchFishArenaView *_fishArena;

    // Snowball Breaker state
    NSTextField *_breakerHUDLabel;
    SnowballBreakerView *_breakerView;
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

    NSRect frame = NSMakeRect(0, 0, 400, 456);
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
    // Above snow overlay (NSStatusWindowLevel - 1) so falling snow & drifts NEVER cover the game board!
    _panel.level = NSStatusWindowLevel;
    _panel.hidesOnDeactivate = NO;
    _panel.releasedWhenClosed = NO;
    _panel.backgroundColor = [NSColor clearColor];
    _panel.opaque = NO;
    _panel.collectionBehavior = (NSWindowCollectionBehaviorCanJoinAllSpaces |
                                 NSWindowCollectionBehaviorFullScreenAuxiliary);
    _panel.delegate = self;

    NSVisualEffectView *bg = [[NSVisualEffectView alloc] initWithFrame:frame];
    bg.material = NSVisualEffectMaterialHUDWindow;
    bg.blendingMode = NSVisualEffectBlendingModeBehindWindow;
    bg.state = NSVisualEffectStateActive;
    bg.wantsLayer = YES;
    bg.layer.cornerRadius = 14.0;
    bg.layer.masksToBounds = YES;
    _panel.contentView = bg;

    NSTextField *title = [NSTextField labelWithString:@"🎮 Winter Mini-Games"];
    title.font = [NSFont boldSystemFontOfSize:14];
    title.textColor = [NSColor whiteColor];
    title.alignment = NSTextAlignmentCenter;
    title.frame = NSMakeRect(40, 424, 320, 22);
    [bg addSubview:title];

    _gameSwitch = [NSSegmentedControl segmentedControlWithLabels:@[@"❄️ Tic-Tac-Toe", @"🃏 Memory", @"🐟 Catch Fish", @"🧱 Breaker"]
                                                    trackingMode:NSSegmentSwitchTrackingSelectOne
                                                          target:self
                                                          action:@selector(gameSwitchChanged:)];
    _gameSwitch.controlSize = NSControlSizeSmall;
    _gameSwitch.segmentDistribution = NSSegmentDistributionFillEqually;
    _gameSwitch.selectedSegment = 0;
    _gameSwitch.frame = NSMakeRect(16, 390, 368, 24);
    [bg addSubview:_gameSwitch];

    [self buildTicTacToeViewInParent:bg];
    [self buildMemoryViewInParent:bg];
    [self buildFishArenaViewInParent:bg];
    [self buildBreakerViewInParent:bg];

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
    [_fishArena stopRound];
    [_breakerView stopGame];
    if (_panel && _panel.isVisible) {
        [_panel orderOut:nil];
    }
}

- (void)windowWillClose:(NSNotification *)notification {
    [_fishArena stopRound];
    [_breakerView stopGame];
}

- (void)gameSwitchChanged:(id)sender {
    [self applySelectedGameTab];
}

- (void)applySelectedGameTab {
    NSInteger sel = _gameSwitch.selectedSegment;
    _tttContainer.hidden = (sel != 0);
    _memContainer.hidden = (sel != 1);
    _fishContainer.hidden = (sel != 2);
    _breakerContainer.hidden = (sel != 3);
    if (sel != 2) {
        [_fishArena stopRound];
    }
    if (sel != 3) {
        [_breakerView stopGame];
    }
}

#pragma mark - Snowball Breaker Tab

- (void)buildBreakerViewInParent:(NSView *)parent {
    _breakerContainer = [[NSView alloc] initWithFrame:NSMakeRect(16, 12, 368, 370)];
    _breakerContainer.hidden = YES;
    [parent addSubview:_breakerContainer];

    NSInteger best = [[NSUserDefaults standardUserDefaults] integerForKey:@"solstice_breaker_best_score"];
    _breakerHUDLabel = [NSTextField labelWithString:[NSString stringWithFormat:@"❤️❤️❤️  •  Lvl 1  •  Score: 0  •  Best: %ld", (long)best]];
    _breakerHUDLabel.font = [NSFont monospacedDigitSystemFontOfSize:11.5 weight:NSFontWeightSemibold];
    _breakerHUDLabel.textColor = [NSColor colorWithCalibratedRed:0.84 green:0.95 blue:1.0 alpha:1.0];
    _breakerHUDLabel.alignment = NSTextAlignmentCenter;
    _breakerHUDLabel.frame = NSMakeRect(0, 346, 368, 18);
    [_breakerContainer addSubview:_breakerHUDLabel];

    _breakerView = [[SnowballBreakerView alloc] initWithFrame:NSMakeRect(0, 40, 368, 298)];
    __weak typeof(self) weakSelf = self;
    _breakerView.onHUDUpdate = ^(NSInteger score, NSInteger lives, NSInteger level) {
        MiniGamesWindowController *s = weakSelf;
        if (!s) return;
        NSInteger bestNow = MAX(score, [[NSUserDefaults standardUserDefaults] integerForKey:@"solstice_breaker_best_score"]);
        NSMutableString *hearts = [NSMutableString string];
        for (NSInteger i = 0; i < lives; i++) [hearts appendString:@"❤️"];
        if (lives == 0) [hearts appendString:@"💔"];
        s->_breakerHUDLabel.stringValue = [NSString stringWithFormat:@"%@  •  Lvl %ld  •  Score: %ld  •  Best: %ld",
                                           hearts, (long)level, (long)score, (long)bestNow];
    };
    _breakerView.onGameOver = ^(NSInteger score, NSInteger level) {
        MiniGamesWindowController *s = weakSelf;
        if (!s) return;
        NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
        if (score > [d integerForKey:@"solstice_breaker_best_score"]) {
            [d setInteger:score forKey:@"solstice_breaker_best_score"];
        }
        if (s.onScoresUpdated) s.onScoresUpdated();
        if (s.onCatReaction) s.onCatReaction([NSString stringWithFormat:@"Nice! %ld pts (Lvl %ld) 🧱", (long)score, (long)level], YES);
    };
    [_breakerContainer addSubview:_breakerView];

    NSButton *playBtn = [NSButton buttonWithTitle:@"▶ Play / Restart" target:_breakerView action:@selector(startNewGame)];
    playBtn.bezelStyle = NSBezelStyleRounded;
    playBtn.frame = NSMakeRect(104, 4, 160, 28);
    [_breakerContainer addSubview:playBtn];
}

#pragma mark - Catch the Fish Tab

- (void)buildFishArenaViewInParent:(NSView *)parent {
    _fishContainer = [[NSView alloc] initWithFrame:NSMakeRect(16, 12, 368, 370)];
    _fishContainer.hidden = YES;
    [parent addSubview:_fishContainer];

    NSInteger best = [[NSUserDefaults standardUserDefaults] integerForKey:@"solstice_fish_best_score"];
    _fishHUDLabel = [NSTextField labelWithString:[NSString stringWithFormat:@"Time: 30s  •  Score: 0  •  Best: %ld", (long)best]];
    _fishHUDLabel.font = [NSFont monospacedDigitSystemFontOfSize:12 weight:NSFontWeightSemibold];
    _fishHUDLabel.textColor = [NSColor colorWithCalibratedRed:0.84 green:0.95 blue:1.0 alpha:1.0];
    _fishHUDLabel.alignment = NSTextAlignmentCenter;
    _fishHUDLabel.frame = NSMakeRect(0, 346, 368, 18);
    [_fishContainer addSubview:_fishHUDLabel];

    _fishArena = [[CatchFishArenaView alloc] initWithFrame:NSMakeRect(0, 40, 368, 298)];
    __weak typeof(self) weakSelf = self;
    _fishArena.onHUDUpdate = ^(NSInteger score, NSInteger combo, CGFloat timeLeft, BOOL running, BOOL finished) {
        MiniGamesWindowController *s = weakSelf;
        if (!s) return;
        NSInteger bestNow = MAX(score, [[NSUserDefaults standardUserDefaults] integerForKey:@"solstice_fish_best_score"]);
        s->_fishHUDLabel.stringValue = [NSString stringWithFormat:@"Time: %ds  •  Score: %ld (x%ld)  •  Best: %ld",
                                        (int)ceil(timeLeft), (long)score, (long)MAX(1, combo), (long)bestNow];
    };
    _fishArena.onRoundFinished = ^(NSInteger score) {
        MiniGamesWindowController *s = weakSelf;
        if (!s) return;
        NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
        if (score > [d integerForKey:@"solstice_fish_best_score"]) {
            [d setInteger:score forKey:@"solstice_fish_best_score"];
        }
        if (s.onScoresUpdated) s.onScoresUpdated();
        if (s.onCatReaction) s.onCatReaction([NSString stringWithFormat:@"Yum! %ld pts 🐟", (long)score], YES);
    };
    [_fishContainer addSubview:_fishArena];

    NSButton *playBtn = [NSButton buttonWithTitle:@"▶ Play / Restart (30s)" target:_fishArena action:@selector(startRound)];
    playBtn.bezelStyle = NSBezelStyleRounded;
    playBtn.frame = NSMakeRect(94, 4, 180, 28);
    [_fishContainer addSubview:playBtn];
}

#pragma mark - Tic-Tac-Toe (❄️ vs 🐾)

- (void)buildTicTacToeViewInParent:(NSView *)parent {
    _tttContainer = [[NSView alloc] initWithFrame:NSMakeRect(16, 12, 368, 370)];
    [parent addSubview:_tttContainer];

    _tttModeControl = [NSSegmentedControl segmentedControlWithLabels:@[@"Easy Cat", @"Smart Cat", @"2 Players"]
                                                        trackingMode:NSSegmentSwitchTrackingSelectOne
                                                              target:self
                                                              action:@selector(tttModeChanged:)];
    _tttModeControl.controlSize = NSControlSizeSmall;
    _tttModeControl.segmentDistribution = NSSegmentDistributionFillEqually;
    _tttModeControl.selectedSegment = 1;
    _tttModeControl.frame = NSMakeRect(0, 342, 368, 24);
    [_tttContainer addSubview:_tttModeControl];

    _tttStatusLabel = [NSTextField labelWithString:@"Your turn (❄️)"];
    _tttStatusLabel.font = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
    _tttStatusLabel.textColor = [NSColor colorWithCalibratedRed:0.84 green:0.94 blue:1.0 alpha:1.0];
    _tttStatusLabel.alignment = NSTextAlignmentCenter;
    _tttStatusLabel.frame = NSMakeRect(0, 314, 368, 20);
    [_tttContainer addSubview:_tttStatusLabel];

    _tttButtons = [NSMutableArray arrayWithCapacity:9];
    CGFloat cell = 76.0;
    CGFloat gap = 10.0;
    CGFloat gridW = cell * 3.0 + gap * 2.0;
    CGFloat startX = (368.0 - gridW) * 0.5;
    CGFloat topY = 306.0 - cell;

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
        btn.layer.cornerRadius = 12.0;
        btn.layer.backgroundColor = [NSColor colorWithCalibratedWhite:1.0 alpha:0.12].CGColor;
        btn.layer.borderColor = [NSColor colorWithCalibratedRed:0.70 green:0.86 blue:1.0 alpha:0.28].CGColor;
        btn.layer.borderWidth = 1.0;
        btn.font = [NSFont systemFontOfSize:32];
        btn.target = self;
        btn.action = @selector(tttCellClicked:);
        [_tttContainer addSubview:btn];
        [_tttButtons addObject:btn];
    }

    _tttScoreLabel = [NSTextField labelWithString:@"❄️ 0  •  Draw 0  •  🐾 0"];
    _tttScoreLabel.font = [NSFont monospacedDigitSystemFontOfSize:11.5 weight:NSFontWeightMedium];
    _tttScoreLabel.textColor = [NSColor secondaryLabelColor];
    _tttScoreLabel.alignment = NSTextAlignmentCenter;
    _tttScoreLabel.frame = NSMakeRect(0, 36, 368, 16);
    [_tttContainer addSubview:_tttScoreLabel];

    NSButton *newBtn = [NSButton buttonWithTitle:@"↻ New Round" target:self action:@selector(resetTicTacToe)];
    newBtn.bezelStyle = NSBezelStyleRounded;
    newBtn.frame = NSMakeRect(114, 4, 140, 28);
    [_tttContainer addSubview:newBtn];
}

- (void)tttModeChanged:(id)sender { [self resetTicTacToe]; }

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
    _memContainer = [[NSView alloc] initWithFrame:NSMakeRect(16, 12, 368, 370)];
    _memContainer.hidden = YES;
    [parent addSubview:_memContainer];

    _memStatusLabel = [NSTextField labelWithString:@"Moves: 0  •  Pairs: 0/6"];
    _memStatusLabel.font = [NSFont monospacedDigitSystemFontOfSize:13 weight:NSFontWeightSemibold];
    _memStatusLabel.textColor = [NSColor colorWithCalibratedRed:0.84 green:0.94 blue:1.0 alpha:1.0];
    _memStatusLabel.alignment = NSTextAlignmentCenter;
    _memStatusLabel.frame = NSMakeRect(0, 344, 368, 20);
    [_memContainer addSubview:_memStatusLabel];

    _memButtons = [NSMutableArray arrayWithCapacity:12];
    CGFloat cw = 78.0, ch = 82.0, gap = 10.0;
    CGFloat gridW = cw * 4.0 + gap * 3.0;
    CGFloat startX = (368.0 - gridW) * 0.5;
    CGFloat topY = 328.0 - ch;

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
        btn.layer.cornerRadius = 11.0;
        btn.layer.backgroundColor = [NSColor colorWithCalibratedRed:0.20 green:0.32 blue:0.46 alpha:0.48].CGColor;
        btn.layer.borderColor = [NSColor colorWithCalibratedRed:0.70 green:0.86 blue:1.0 alpha:0.32].CGColor;
        btn.layer.borderWidth = 1.0;
        btn.font = [NSFont systemFontOfSize:28];
        btn.target = self;
        btn.action = @selector(memCardClicked:);
        [_memContainer addSubview:btn];
        [_memButtons addObject:btn];
    }

    NSButton *newBtn = [NSButton buttonWithTitle:@"↻ New Shuffle" target:self action:@selector(resetMemory)];
    newBtn.bezelStyle = NSBezelStyleRounded;
    newBtn.frame = NSMakeRect(114, 4, 140, 28);
    [_memContainer addSubview:newBtn];
}

- (void)resetMemory {
    for (int i = 0; i < 12; i++) {
        _memDeck[i] = i / 2;
        _memMatched[i] = NO;
        _memRevealed[i] = NO;
    }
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
