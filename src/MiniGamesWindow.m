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

#pragma mark - Floating Mini-Games Panel Controller

@interface MiniGamesWindowController () <NSWindowDelegate>
@end

@implementation MiniGamesWindowController {
    NSPanel *_panel;
    NSSegmentedControl *_gameSwitch;
    NSView *_tttContainer;
    NSView *_memContainer;
    NSView *_fishContainer;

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

    _gameSwitch = [NSSegmentedControl segmentedControlWithLabels:@[@"❄️ Tic-Tac-Toe", @"🃏 Memory", @"🐟 Catch Fish"]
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
    if (_panel && _panel.isVisible) {
        [_panel orderOut:nil];
    }
}

- (void)windowWillClose:(NSNotification *)notification {
    [_fishArena stopRound];
}

- (void)gameSwitchChanged:(id)sender {
    [self applySelectedGameTab];
}

- (void)applySelectedGameTab {
    NSInteger sel = _gameSwitch.selectedSegment;
    _tttContainer.hidden = (sel != 0);
    _memContainer.hidden = (sel != 1);
    _fishContainer.hidden = (sel != 2);
    if (sel != 2) {
        [_fishArena stopRound];
    }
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
