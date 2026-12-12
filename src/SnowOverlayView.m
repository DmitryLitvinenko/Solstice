#import "SnowOverlayView.h"
#import "MetalSnowRenderer.h"
#import <math.h>

@interface SnowOverlayView ()
- (void)drawStaticLayerInContext:(CGContextRef)ctx bounds:(CGRect)bounds;
- (void)drawDynamicLayerInContext:(CGContextRef)ctx dirtyRect:(CGRect)dirtyRect;
@end

@interface SolsticeStaticLayerView : NSView
@property (nonatomic, weak) SnowOverlayView *owner;
@end

@implementation SolsticeStaticLayerView
- (BOOL)isFlipped { return YES; }
- (BOOL)isOpaque { return NO; }
- (NSView *)hitTest:(NSPoint)point { return nil; }
- (void)drawRect:(NSRect)dirtyRect {
    CGContextRef ctx = [[NSGraphicsContext currentContext] CGContext];
    if (!ctx) return;
    [self.owner drawStaticLayerInContext:ctx bounds:self.bounds];
}
@end

@interface SolsticeDynamicLayerView : NSView
@property (nonatomic, weak) SnowOverlayView *owner;
@end

@implementation SolsticeDynamicLayerView
- (BOOL)isFlipped { return YES; }
- (BOOL)isOpaque { return NO; }
- (NSView *)hitTest:(NSPoint)point { return nil; }
- (void)drawRect:(NSRect)dirtyRect {
    CGContextRef ctx = [[NSGraphicsContext currentContext] CGContext];
    if (!ctx) return;
    [self.owner drawDynamicLayerInContext:ctx dirtyRect:dirtyRect];
}
@end

@implementation SnowOverlayView {
    SolsticeStaticLayerView *_staticView;
    SolsticeDynamicLayerView *_dynamicView;
    MetalSnowView *_metalSnowView;

    uint64_t _lastRenderedDriftVersion;
    NSUInteger _lastStaticSignature;
    CFTimeInterval _lastStaticDrawTime;
    BOOL _forceStaticRedraw;
    BOOL _dynamicIsClear;
    CGRect _lastDynamicDirtyRect;
    CGRect _exitModeBtnRect;

    CGImageRef _flakeSprite;
    CGImageRef _tuftSprite;
    CGImageRef _crystalSprites[8];
    CGImageRef _clodSprites[6][8];
    CGImageRef _bulbSprites[8][5];
    double _cachedCustomR;
    double _cachedCustomG;
    double _cachedCustomB;
    CGImageRef _frostSprite;
    CGImageRef _warmGlowSprite;
    CGGradientRef _driftGradient;
    CGColorRef _shadowColor;
    CGColorRef _snowFillColor;
    CGColorRef _dropShadowColor;
}

- (BOOL)isFlipped { return YES; }
- (BOOL)isOpaque { return NO; }
- (BOOL)acceptsFirstResponder { return self.interactionMode != OverlayModeNone; }

- (instancetype)initWithFrame:(NSRect)frame
                      physics:(SnowPhysics *)physics
                        scene:(WinterScene *)scene {
    self = [super initWithFrame:frame];
    if (self) {
        _physics = physics;
        _scene = scene;
        self.wantsLayer = YES;
        self.layer.backgroundColor = [NSColor clearColor].CGColor;

        // 3-layer composited hierarchy:
        // 1. Static layer (drifts, frost, garlands, tree) — redrawn on change / <=15 Hz
        // 2. Dynamic layer (cat, snowmen, snowplows, effects, HUD) — sleeps at 0% CPU when empty
        // 3. Metal GPU layer (all falling snow particles in 1 instanced draw call)
        _staticView = [[SolsticeStaticLayerView alloc] initWithFrame:self.bounds];
        _staticView.owner = self;
        _staticView.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
        _staticView.wantsLayer = YES;
        _staticView.layer.backgroundColor = [NSColor clearColor].CGColor;
        [self addSubview:_staticView];

        _dynamicView = [[SolsticeDynamicLayerView alloc] initWithFrame:self.bounds];
        _dynamicView.owner = self;
        _dynamicView.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
        _dynamicView.wantsLayer = YES;
        _dynamicView.layer.backgroundColor = [NSColor clearColor].CGColor;
        [self addSubview:_dynamicView];

        _metalSnowView = [[MetalSnowView alloc] initWithFrame:self.bounds];
        if (_metalSnowView.metalAvailable) {
            [self addSubview:_metalSnowView];
        }

        _flakeSprite = [self createFlakeSpriteOfSize:24];
        if (!_metalSnowView.metalAvailable) {
            _tuftSprite = [self createTuftSpriteOfSize:28];
            for (int r = 0; r < 8; r++) {
                CGFloat ang = (CGFloat)r * (CGFloat)(M_PI * 2.0 / 8.0);
                _crystalSprites[r] = [self createCrystalSpriteOfSize:24 rotation:ang];
                for (int v = 0; v < 6; v++) {
                    _clodSprites[v][r] = [self createClodSpriteOfSize:32 variant:v rotation:ang];
                }
            }
        }
        [self buildGarlandBulbSprites];
        _frostSprite = [self createRadialSpriteOfSize:64 r:0.86 g:0.94 b:1.0 a:1.0];
        _warmGlowSprite = [self createRadialSpriteOfSize:64 r:1.0 g:0.78 b:0.36 a:1.0];

        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGFloat gradComps[8] = {
            1.0, 1.0, 1.0, 1.0,
            0.90, 0.95, 1.0, 1.0
        };
        CGFloat locs[2] = { 0.0, 1.0 };
        _driftGradient = CGGradientCreateWithColorComponents(cs, gradComps, locs, 2);

        CGFloat shadowComps[4] = { 0.50, 0.64, 0.80, 0.42 };
        _shadowColor = CGColorCreate(cs, shadowComps);

        CGFloat fillComps[4] = { 0.97, 0.99, 1.0, 1.0 };
        _snowFillColor = CGColorCreate(cs, fillComps);

        CGFloat dropComps[4] = { 0.0, 0.0, 0.0, 0.28 };
        _dropShadowColor = CGColorCreate(cs, dropComps);

        CGColorSpaceRelease(cs);

        _forceStaticRedraw = YES;
        _dynamicIsClear = NO;
        _lastDynamicDirtyRect = CGRectNull;
    }
    return self;
}

- (void)dealloc {
    if (_flakeSprite) CGImageRelease(_flakeSprite);
    if (_tuftSprite) CGImageRelease(_tuftSprite);
    for (int r = 0; r < 8; r++) {
        if (_crystalSprites[r]) CGImageRelease(_crystalSprites[r]);
        for (int v = 0; v < 6; v++) {
            if (_clodSprites[v][r]) CGImageRelease(_clodSprites[v][r]);
        }
    }
    for (int p = 0; p < 8; p++) {
        for (int c = 0; c < 5; c++) {
            if (_bulbSprites[p][c]) CGImageRelease(_bulbSprites[p][c]);
        }
    }
    if (_frostSprite) CGImageRelease(_frostSprite);
    if (_warmGlowSprite) CGImageRelease(_warmGlowSprite);
    if (_driftGradient) CGGradientRelease(_driftGradient);
    if (_shadowColor) CGColorRelease(_shadowColor);
    if (_snowFillColor) CGColorRelease(_snowFillColor);
    if (_dropShadowColor) CGColorRelease(_dropShadowColor);
}

- (void)invalidateStaticLayer {
    _forceStaticRedraw = YES;
}

- (NSUInteger)computeStaticSignatureWithSettings:(SnowSettings *)settings {
    NSUInteger h = (NSUInteger)settings.isEnabled;
    h = h * 31 + (NSUInteger)settings.showCornerFrost;
    h = h * 31 + (NSUInteger)(_scene.isPrimaryScreen && settings.showTree);
    h = h * 31 + (NSUInteger)settings.garlandPreset;
    h = h * 31 + (NSUInteger)settings.garlandPattern;
    h = h * 31 + (NSUInteger)settings.garlandPalette;
    h = h * 31 + (NSUInteger)llround(settings.garlandSag * 100.0);
    h = h * 31 + (NSUInteger)llround(settings.garlandSpeed * 100.0);
    h = h * 31 + (NSUInteger)llround(settings.garlandBrightness * 100.0);
    h = h * 31 + (NSUInteger)llround(settings.garlandBulbSize * 100.0);
    h = h * 31 + (NSUInteger)llround(settings.garlandCustomR * 255.0);
    h = h * 31 + (NSUInteger)llround(settings.garlandCustomG * 255.0);
    h = h * 31 + (NSUInteger)llround(settings.garlandCustomB * 255.0);
    h = h * 31 + _scene.customGarlands.count;
    h = h * 31 + _scene.windowGarlands.count;
    h = h * 31 + _scene.frameGarlands.count;
    h = h * 31 + (_scene.menuBarGarland != nil ? 1 : 0);
    return h;
}

- (BOOL)hasAnimatedStaticElementsWithSettings:(SnowSettings *)settings {
    if (_scene.isPrimaryScreen && settings.showTree) return YES;
    // Steady lights require 0 static redraws/sec when not being moved or pulled (0% CPU!)
    if (settings.garlandPattern == GarlandPatternSteady) return NO;
    if (settings.garlandPreset != GarlandPresetOff) return YES;
    if (_scene.customGarlands.count > 0 || _scene.windowGarlands.count > 0) return YES;
    return NO;
}

- (CGRect)computeDynamicDirtyRectWithSettings:(SnowSettings *)settings {
    if (!settings.isEnabled) return CGRectNull;
    if (!_metalSnowView.metalAvailable && _physics.flakeCount > 0) return self.bounds;
    if (self.interactionMode != OverlayModeNone) return self.bounds;
    if (_scene.tornado.active || _scene.explosionProgress > 0.0 ||
        _scene.splats.count > 0 ||
        _scene.thrownBalls.count > 0 || _scene.previewGarland != nil) {
        return self.bounds;
    }

    CGRect r = CGRectNull;
    if (_scene.isPrimaryScreen && settings.showCat) {
        SnowCat *c = _scene.cat;
        r = CGRectUnion(r, CGRectMake(c.x - 125.0, c.y - 150.0, 250.0, 185.0));
        for (CatTreat *t in _scene.treats) {
            r = CGRectUnion(r, CGRectMake(t.x - 22.0, t.y - 22.0, 44.0, 44.0));
        }
        if (settings.catLaserActive && _scene.hasLastMouse) {
            r = CGRectUnion(r, CGRectMake(_scene.lastMouseLocal.x - 22.0, _scene.lastMouseLocal.y - 22.0, 44.0, 44.0));
        }
    }
    if (_scene.isPrimaryScreen && settings.showSquidward) {
        GrumpySquidward *sq = _scene.squidward;
        r = CGRectUnion(r, CGRectMake(sq.x - 55.0, sq.y - 100.0, 110.0, 120.0));
    }
    for (Snowman *sm in _scene.snowmen) {
        r = CGRectUnion(r, CGRectMake(sm.x - 65.0, sm.baseY - 145.0, 130.0, 160.0));
    }
    for (SnowPlow *p in _scene.plows) {
        r = CGRectUnion(r, CGRectMake(p.x - 120.0, p.baseY - 105.0, 240.0, 125.0));
    }
    for (SnowHelicopter *h in _scene.helicopters) {
        r = CGRectUnion(r, CGRectMake(h.x - 145.0, h.y - 60.0, 345.0, 175.0));
    }
    for (PatrickDive *pat in _scene.patricks) {
        r = CGRectUnion(r, CGRectMake(pat.x - 65.0, pat.y - 65.0, 130.0, 130.0));
    }
    if (_scene.rollingBall.active) {
        CGFloat pad = _scene.rollingBall.radius + 22.0;
        r = CGRectUnion(r, CGRectMake(_scene.rollingBall.x - pad, _scene.rollingBall.y - pad, pad * 2.0, pad * 2.0));
    }
    for (FloatingPopup *pop in _scene.popups) {
        r = CGRectUnion(r, CGRectMake(pop.x - 115.0, pop.y - 32.0, 230.0, 64.0));
    }
    if (!CGRectIsNull(r)) {
        r = CGRectIntersection(CGRectIntegral(r), self.bounds);
    }
    return r;
}

- (void)renderFrameAtTime:(CFTimeInterval)now {
    SnowSettings *settings = [SnowSettings shared];

    // 1. Static layer: redraw immediately on urgent changes (window move/shake/plow/settings/garland pull),
    //    otherwise throttle to 15-20 Hz for animated garlands/tree or 10 Hz for slow drift growth,
    //    and skip completely (0 Hz!) when lights are Steady and nothing changed!
    NSUInteger sig = [self computeStaticSignatureWithSettings:settings];
    BOOL sigChanged = (sig != _lastStaticSignature);
    BOOL urgent = _forceStaticRedraw || sigChanged || _physics.urgentStaticDirty || _scene.hasActiveGarlandMotion;
    BOOL driftChanged = (_physics.driftVersion != _lastRenderedDriftVersion);
    BOOL hasAnimStatic = settings.isEnabled && [self hasAnimatedStaticElementsWithSettings:settings];
    CFTimeInterval animInterval = (settings.garlandSpeed > 1.75) ? (1.0 / 20.0) : (1.0 / 15.0);

    BOOL shouldDrawStatic = NO;
    if (urgent) {
        shouldDrawStatic = YES;
    } else if (hasAnimStatic && (now - _lastStaticDrawTime) >= animInterval) {
        shouldDrawStatic = YES;
    } else if (driftChanged && (now - _lastStaticDrawTime) >= (1.0 / 10.0)) {
        shouldDrawStatic = YES;
    }

    if (shouldDrawStatic) {
        _lastStaticSignature = sig;
        _lastRenderedDriftVersion = _physics.driftVersion;
        _lastStaticDrawTime = now;
        _forceStaticRedraw = NO;
        [_physics consumeUrgentStaticDirty];
        _staticView.needsDisplay = YES;
    }

    // 2. Dynamic layer: tight dirty-rect redraw when entities are present, and 0% CPU sleep when empty!
    CGRect curDirty = [self computeDynamicDirtyRectWithSettings:settings];
    if (!CGRectIsNull(curDirty) && !CGRectIsEmpty(curDirty)) {
        CGRect updateRect = CGRectIsNull(_lastDynamicDirtyRect)
            ? curDirty
            : CGRectIntersection(CGRectUnion(_lastDynamicDirtyRect, curDirty), self.bounds);
        _lastDynamicDirtyRect = curDirty;
        _dynamicIsClear = NO;
        if (CGRectEqualToRect(updateRect, self.bounds)) {
            _dynamicView.needsDisplay = YES;
        } else {
            [_dynamicView setNeedsDisplayInRect:updateRect];
        }
    } else if (!_dynamicIsClear) {
        CGRect clearRect = CGRectIsNull(_lastDynamicDirtyRect) ? self.bounds : _lastDynamicDirtyRect;
        _lastDynamicDirtyRect = CGRectNull;
        _dynamicIsClear = YES;
        [_dynamicView setNeedsDisplayInRect:clearRect];
    }

    // 3. GPU Metal snow particle layer (1 instanced draw call; skips entirely when empty & clear)
    if (_metalSnowView.metalAvailable) {
        if (settings.isEnabled && _physics.flakeCount > 0) {
            [_metalSnowView renderFlakes:_physics.flakes count:_physics.flakeCount];
        } else {
            [_metalSnowView clearIfNeeded];
        }
    }
}

#pragma mark - Interactive Input (Sculpting & Snowball Fight)

- (void)mouseDown:(NSEvent *)event {
    if (self.interactionMode == OverlayModeNone) {
        [super mouseDown:event];
        return;
    }
    NSPoint pt = [self convertPoint:event.locationInWindow fromView:nil];
    if (!CGRectIsEmpty(_exitModeBtnRect) && CGRectContainsPoint(CGRectInset(_exitModeBtnRect, -6.0, -6.0), pt)) {
        if (self.onExitMode) self.onExitMode();
        return;
    }
    if (self.interactionMode == OverlayModeSculptSnowman) {
        if (self.onRollBegin) self.onRollBegin(pt);
    } else if (self.interactionMode == OverlayModeSnowballFight) {
        if (self.onThrowSnowball) self.onThrowSnowball(pt);
    } else if (self.interactionMode == OverlayModeHangGarland) {
        if (self.onGarlandBegin) self.onGarlandBegin(pt);
    } else if (self.interactionMode == OverlayModeCatchFish) {
        if (_scene.fishGameFinished) {
            [_scene startCatchFishGame];
        }
    }
}

- (void)mouseDragged:(NSEvent *)event {
    if (self.interactionMode == OverlayModeSculptSnowman) {
        NSPoint pt = [self convertPoint:event.locationInWindow fromView:nil];
        if (self.onRollMove) self.onRollMove(pt);
        return;
    } else if (self.interactionMode == OverlayModeHangGarland) {
        NSPoint pt = [self convertPoint:event.locationInWindow fromView:nil];
        if (self.onGarlandMove) self.onGarlandMove(pt);
        return;
    }
    [super mouseDragged:event];
}

- (void)mouseUp:(NSEvent *)event {
    if (self.interactionMode == OverlayModeSculptSnowman) {
        NSPoint pt = [self convertPoint:event.locationInWindow fromView:nil];
        if (self.onRollEnd) self.onRollEnd(pt);
        return;
    } else if (self.interactionMode == OverlayModeHangGarland) {
        NSPoint pt = [self convertPoint:event.locationInWindow fromView:nil];
        if (self.onGarlandEnd) self.onGarlandEnd(pt);
        return;
    }
    [super mouseUp:event];
}

- (void)rightMouseDown:(NSEvent *)event {
    if (self.interactionMode != OverlayModeNone && self.onExitMode) {
        self.onExitMode();
        return;
    }
    [super rightMouseDown:event];
}

- (void)keyDown:(NSEvent *)event {
    if (self.interactionMode != OverlayModeNone && event.keyCode == 53) { // Esc
        if (self.onExitMode) self.onExitMode();
        return;
    }
    [super keyDown:event];
}

#pragma mark - Flake Sprite

- (CGImageRef)createFlakeSpriteOfSize:(int)size {
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(
        NULL, (size_t)size, (size_t)size, 8, 0, cs, kCGImageAlphaPremultipliedLast
    );
    if (!ctx) {
        CGColorSpaceRelease(cs);
        return NULL;
    }

    CGFloat comps[12] = {
        1.0, 1.0, 1.0, 1.0,
        0.94, 0.97, 1.0, 0.85,
        0.88, 0.95, 1.0, 0.0
    };
    CGFloat locs[3] = { 0.0, 0.45, 1.0 };
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, comps, locs, 3);
    CGPoint center = CGPointMake(size * 0.5, size * 0.5);
    CGContextDrawRadialGradient(ctx, grad, center, 0, center, size * 0.5, 0);

    CGImageRef img = CGBitmapContextCreateImage(ctx);
    CGGradientRelease(grad);
    CGContextRelease(ctx);
    CGColorSpaceRelease(cs);
    return img;
}

- (CGImageRef)createTuftSpriteOfSize:(int)size {
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(NULL, (size_t)size, (size_t)size, 8, 0, cs, kCGImageAlphaPremultipliedLast);
    if (!ctx) { CGColorSpaceRelease(cs); return NULL; }
    CGFloat s = (CGFloat)size;
    // Irregular 4-lobe fluffy snow tuft (organic, non-circular!)
    CGContextSetRGBFillColor(ctx, 0.96, 0.98, 1.0, 0.88);
    CGContextFillEllipseInRect(ctx, CGRectMake(s * 0.22, s * 0.20, s * 0.44, s * 0.42));
    CGContextFillEllipseInRect(ctx, CGRectMake(s * 0.36, s * 0.32, s * 0.44, s * 0.40));
    CGContextFillEllipseInRect(ctx, CGRectMake(s * 0.16, s * 0.38, s * 0.38, s * 0.38));
    CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, 0.96);
    CGContextFillEllipseInRect(ctx, CGRectMake(s * 0.28, s * 0.26, s * 0.40, s * 0.38));
    CGImageRef img = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx);
    CGColorSpaceRelease(cs);
    return img;
}

- (CGImageRef)createCrystalSpriteOfSize:(int)size rotation:(CGFloat)rotation {
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(NULL, (size_t)size, (size_t)size, 8, 0, cs, kCGImageAlphaPremultipliedLast);
    if (!ctx) { CGColorSpaceRelease(cs); return NULL; }
    CGFloat c = size * 0.5;
    CGFloat arm = size * 0.42;

    CGContextTranslateCTM(ctx, c, c);
    CGContextRotateCTM(ctx, rotation);
    CGContextTranslateCTM(ctx, -c, -c);

    // Soft center glow
    CGContextSetRGBFillColor(ctx, 0.92, 0.97, 1.0, 0.45);
    CGContextFillEllipseInRect(ctx, CGRectMake(c - arm * 0.45, c - arm * 0.45, arm * 0.9, arm * 0.9));

    // Crisp 6-pointed dendrite crystal arms with tiny side branches
    CGContextSetRGBStrokeColor(ctx, 1.0, 1.0, 1.0, 0.96);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    for (int i = 0; i < 6; i++) {
        CGFloat ang = i * (M_PI / 3.0);
        CGFloat dx = cos(ang);
        CGFloat dy = sin(ang);
        CGContextSetLineWidth(ctx, 1.45);
        CGContextMoveToPoint(ctx, c, c);
        CGContextAddLineToPoint(ctx, c + dx * arm, c + dy * arm);
        CGContextStrokePath(ctx);

        // Little V-shaped crystal branches at 60% along each arm
        CGFloat bx = c + dx * arm * 0.62;
        CGFloat by = c + dy * arm * 0.62;
        CGFloat bLen = arm * 0.30;
        CGContextSetLineWidth(ctx, 1.1);
        CGContextMoveToPoint(ctx, bx, by);
        CGContextAddLineToPoint(ctx, bx + cos(ang + 0.72) * bLen, by + sin(ang + 0.72) * bLen);
        CGContextMoveToPoint(ctx, bx, by);
        CGContextAddLineToPoint(ctx, bx + cos(ang - 0.72) * bLen, by + sin(ang - 0.72) * bLen);
        CGContextStrokePath(ctx);
    }

    CGImageRef img = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx);
    CGColorSpaceRelease(cs);
    return img;
}

- (CGImageRef)createClodSpriteOfSize:(int)size variant:(int)variant rotation:(CGFloat)rotation {
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(NULL, (size_t)size, (size_t)size, 8, 0, cs, kCGImageAlphaPremultipliedLast);
    if (!ctx) { CGColorSpaceRelease(cs); return NULL; }
    CGFloat s = (CGFloat)size;
    CGContextTranslateCTM(ctx, s * 0.5, s * 0.5);
    CGContextRotateCTM(ctx, rotation);
    CGContextTranslateCTM(ctx, -s * 0.5, -s * 0.5);
    CGMutablePathRef path = CGPathCreateMutable();

    switch (variant % 6) {
        case 0: // Wide broken roof-snow slab (elongated & jagged)
            CGPathMoveToPoint(path, NULL, s * 0.06, s * 0.56);
            CGPathAddLineToPoint(path, NULL, s * 0.20, s * 0.32);
            CGPathAddLineToPoint(path, NULL, s * 0.52, s * 0.28);
            CGPathAddLineToPoint(path, NULL, s * 0.78, s * 0.34);
            CGPathAddLineToPoint(path, NULL, s * 0.94, s * 0.50);
            CGPathAddLineToPoint(path, NULL, s * 0.84, s * 0.68);
            CGPathAddLineToPoint(path, NULL, s * 0.56, s * 0.72);
            CGPathAddLineToPoint(path, NULL, s * 0.28, s * 0.66);
            CGPathAddLineToPoint(path, NULL, s * 0.10, s * 0.68);
            break;
        case 1: // Angular fractured snow wedge
            CGPathMoveToPoint(path, NULL, s * 0.14, s * 0.76);
            CGPathAddLineToPoint(path, NULL, s * 0.34, s * 0.16);
            CGPathAddLineToPoint(path, NULL, s * 0.62, s * 0.24);
            CGPathAddLineToPoint(path, NULL, s * 0.88, s * 0.62);
            CGPathAddLineToPoint(path, NULL, s * 0.64, s * 0.82);
            CGPathAddLineToPoint(path, NULL, s * 0.36, s * 0.70);
            break;
        case 2: // Long broken snow shelf strip
            CGPathMoveToPoint(path, NULL, s * 0.05, s * 0.44);
            CGPathAddLineToPoint(path, NULL, s * 0.30, s * 0.36);
            CGPathAddLineToPoint(path, NULL, s * 0.68, s * 0.32);
            CGPathAddLineToPoint(path, NULL, s * 0.95, s * 0.40);
            CGPathAddLineToPoint(path, NULL, s * 0.90, s * 0.58);
            CGPathAddLineToPoint(path, NULL, s * 0.60, s * 0.56);
            CGPathAddLineToPoint(path, NULL, s * 0.36, s * 0.64);
            CGPathAddLineToPoint(path, NULL, s * 0.08, s * 0.58);
            break;
        case 3: // Asymmetric bumpy drift chunk
            CGPathMoveToPoint(path, NULL, s * 0.12, s * 0.52);
            CGPathAddLineToPoint(path, NULL, s * 0.24, s * 0.22);
            CGPathAddLineToPoint(path, NULL, s * 0.48, s * 0.14);
            CGPathAddLineToPoint(path, NULL, s * 0.70, s * 0.28);
            CGPathAddLineToPoint(path, NULL, s * 0.90, s * 0.46);
            CGPathAddLineToPoint(path, NULL, s * 0.78, s * 0.74);
            CGPathAddLineToPoint(path, NULL, s * 0.52, s * 0.84);
            CGPathAddLineToPoint(path, NULL, s * 0.26, s * 0.78);
            break;
        case 4: // L-shaped broken snow crust
            CGPathMoveToPoint(path, NULL, s * 0.14, s * 0.22);
            CGPathAddLineToPoint(path, NULL, s * 0.44, s * 0.16);
            CGPathAddLineToPoint(path, NULL, s * 0.52, s * 0.48);
            CGPathAddLineToPoint(path, NULL, s * 0.88, s * 0.52);
            CGPathAddLineToPoint(path, NULL, s * 0.82, s * 0.78);
            CGPathAddLineToPoint(path, NULL, s * 0.24, s * 0.76);
            CGPathAddLineToPoint(path, NULL, s * 0.12, s * 0.54);
            break;
        default: // Ragged crumbling cluster of ragged snow bits
            CGPathMoveToPoint(path, NULL, s * 0.10, s * 0.42);
            CGPathAddLineToPoint(path, NULL, s * 0.30, s * 0.24);
            CGPathAddLineToPoint(path, NULL, s * 0.46, s * 0.34);
            CGPathAddLineToPoint(path, NULL, s * 0.68, s * 0.18);
            CGPathAddLineToPoint(path, NULL, s * 0.88, s * 0.38);
            CGPathAddLineToPoint(path, NULL, s * 0.72, s * 0.60);
            CGPathAddLineToPoint(path, NULL, s * 0.82, s * 0.76);
            CGPathAddLineToPoint(path, NULL, s * 0.48, s * 0.72);
            CGPathAddLineToPoint(path, NULL, s * 0.22, s * 0.82);
            CGPathAddLineToPoint(path, NULL, s * 0.16, s * 0.58);
            break;
    }
    CGPathCloseSubpath(path);

    // Main bright snow body
    CGContextSetRGBFillColor(ctx, 0.95, 0.98, 1.0, 0.96);
    CGContextAddPath(ctx, path);
    CGContextFillPath(ctx);

    // Subtle cool icy shading along the bottom edge (clipped to the chunk silhouette)
    CGContextSaveGState(ctx);
    CGContextAddPath(ctx, path);
    CGContextClip(ctx);
    CGContextSetRGBFillColor(ctx, 0.78, 0.88, 0.98, 0.52);
    CGContextFillRect(ctx, CGRectMake(0, s * 0.56, s, s * 0.44));
    CGContextRestoreGState(ctx);

    // Crisp sunlit snow edge
    CGContextSetRGBStrokeColor(ctx, 1.0, 1.0, 1.0, 0.92);
    CGContextSetLineWidth(ctx, 1.2);
    CGContextSetLineJoin(ctx, kCGLineJoinRound);
    CGContextAddPath(ctx, path);
    CGContextStrokePath(ctx);
    CGPathRelease(path);

    CGImageRef img = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx);
    CGColorSpaceRelease(cs);
    return img;
}

- (CGImageRef)createRadialSpriteOfSize:(int)size r:(CGFloat)r g:(CGFloat)g b:(CGFloat)b a:(CGFloat)a {
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(NULL, (size_t)size, (size_t)size, 8, 0, cs, kCGImageAlphaPremultipliedLast);
    if (!ctx) { CGColorSpaceRelease(cs); return NULL; }
    CGFloat comps[8] = { r, g, b, a, r, g, b, 0.0 };
    CGFloat locs[2] = { 0.0, 1.0 };
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, comps, locs, 2);
    CGPoint center = CGPointMake(size * 0.5, size * 0.5);
    CGContextDrawRadialGradient(ctx, grad, center, 0, center, size * 0.5, 0);
    CGImageRef img = CGBitmapContextCreateImage(ctx);
    CGGradientRelease(grad);
    CGContextRelease(ctx);
    CGColorSpaceRelease(cs);
    return img;
}

#pragma mark - Main Draw

- (void)buildGarlandBulbSprites {
    const CGFloat palettes[7][5][3] = {
        { // 0: Classic
            { 1.00, 0.30, 0.28 }, { 1.00, 0.82, 0.24 }, { 0.32, 0.84, 1.00 },
            { 0.38, 0.94, 0.52 }, { 1.00, 0.52, 0.84 }
        },
        { // 1: Warm Gold
            { 1.00, 0.86, 0.50 }, { 1.00, 0.80, 0.40 }, { 1.00, 0.90, 0.62 },
            { 1.00, 0.82, 0.44 }, { 1.00, 0.88, 0.54 }
        },
        { // 2: Ice Blue
            { 0.35, 0.82, 1.00 }, { 0.78, 0.94, 1.00 }, { 0.45, 0.65, 1.00 },
            { 0.92, 0.98, 1.00 }, { 0.30, 0.90, 0.95 }
        },
        { // 3: Candy
            { 1.00, 0.20, 0.24 }, { 1.00, 0.96, 0.96 }, { 1.00, 0.24, 0.30 },
            { 1.00, 0.92, 0.92 }, { 0.95, 0.16, 0.22 }
        },
        { // 4: Aurora (Northern Lights)
            { 0.18, 0.96, 0.68 }, { 0.22, 0.82, 1.00 }, { 0.62, 0.44, 1.00 },
            { 0.30, 1.00, 0.52 }, { 0.78, 0.36, 0.96 }
        },
        { // 5: Sunset
            { 1.00, 0.42, 0.28 }, { 1.00, 0.72, 0.24 }, { 1.00, 0.34, 0.58 },
            { 1.00, 0.56, 0.36 }, { 0.94, 0.28, 0.72 }
        },
        { // 6: Neon Cyberpunk
            { 0.08, 0.96, 1.00 }, { 1.00, 0.14, 0.74 }, { 0.66, 1.00, 0.16 },
            { 0.68, 0.22, 1.00 }, { 1.00, 0.88, 0.12 }
        }
    };
    for (int p = 0; p < 7; p++) {
        for (int c = 0; c < 5; c++) {
            _bulbSprites[p][c] = [self createBulbSpriteOfSize:36
                                                            r:palettes[p][c][0]
                                                            g:palettes[p][c][1]
                                                            b:palettes[p][c][2]];
        }
    }
    _cachedCustomR = -1.0;
    [self ensureCustomBulbSpritesWithSettings:[SnowSettings shared]];
}

- (void)ensureCustomBulbSpritesWithSettings:(SnowSettings *)settings {
    if (fabs(settings.garlandCustomR - _cachedCustomR) < 0.005 &&
        fabs(settings.garlandCustomG - _cachedCustomG) < 0.005 &&
        fabs(settings.garlandCustomB - _cachedCustomB) < 0.005) {
        return;
    }
    _cachedCustomR = settings.garlandCustomR;
    _cachedCustomG = settings.garlandCustomG;
    _cachedCustomB = settings.garlandCustomB;

    // Generate 5 subtle tonal variations around the user's chosen custom color for organic depth
    const CGFloat shift[5] = { 0.0, 0.14, -0.08, 0.22, -0.04 };
    for (int c = 0; c < 5; c++) {
        if (_bulbSprites[7][c]) {
            CGImageRelease(_bulbSprites[7][c]);
            _bulbSprites[7][c] = NULL;
        }
        CGFloat t = shift[c];
        CGFloat r = MAX(0.05, MIN(1.0, (t >= 0) ? (_cachedCustomR + (1.0 - _cachedCustomR) * t) : (_cachedCustomR * (1.0 + t))));
        CGFloat g = MAX(0.05, MIN(1.0, (t >= 0) ? (_cachedCustomG + (1.0 - _cachedCustomG) * t) : (_cachedCustomG * (1.0 + t))));
        CGFloat b = MAX(0.05, MIN(1.0, (t >= 0) ? (_cachedCustomB + (1.0 - _cachedCustomB) * t) : (_cachedCustomB * (1.0 + t))));
        _bulbSprites[7][c] = [self createBulbSpriteOfSize:36 r:r g:g b:b];
    }
}

- (CGImageRef)createBulbSpriteOfSize:(int)size r:(CGFloat)r g:(CGFloat)g b:(CGFloat)b {
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(NULL, (size_t)size, (size_t)size, 8, 0, cs, kCGImageAlphaPremultipliedLast);
    if (!ctx) { CGColorSpaceRelease(cs); return NULL; }
    CGFloat s = (CGFloat)size;
    // Note: drawn in unflipped bitmap coords so when blitted via CGContextDrawImage in a flipped NSView,
    // y=0 maps to the top (wire) and y=s maps to the bottom (hanging bulb).
    CGFloat cx = s * 0.5;
    CGFloat wireY = s * 0.25; // 9px from top of 36px sprite

    // Soft radial glowing halo centered on the bulb
    CGFloat comps[12] = {
        r, g, b, 0.42,
        r, g, b, 0.16,
        r, g, b, 0.0
    };
    CGFloat locs[3] = { 0.0, 0.45, 1.0 };
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, comps, locs, 3);
    CGPoint glowCenter = CGPointMake(cx, wireY + 7.5);
    CGContextDrawRadialGradient(ctx, grad, glowCenter, 0, glowCenter, s * 0.46, 0);
    CGGradientRelease(grad);

    // Socket cap
    CGContextSetRGBFillColor(ctx, 0.18, 0.22, 0.20, 0.94);
    CGContextFillRect(ctx, CGRectMake(cx - 2.0, wireY - 0.5, 4.0, 3.2));

    // Glass teardrop bulb
    CGContextSetRGBFillColor(ctx, r, g, b, 0.96);
    CGContextFillEllipseInRect(ctx, CGRectMake(cx - 3.4, wireY + 2.5, 6.8, 9.5));

    // Specular highlight
    CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, 0.80);
    CGContextFillEllipseInRect(ctx, CGRectMake(cx - 1.4, wireY + 4.2, 2.2, 3.4));

    CGImageRef img = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx);
    CGColorSpaceRelease(cs);
    return img;
}

#pragma mark - Split Layer Rendering (Static vs Dynamic)

- (void)drawStaticLayerInContext:(CGContextRef)ctx bounds:(CGRect)bounds {
    CGContextClearRect(ctx, bounds);
    SnowSettings *settings = [SnowSettings shared];
    if (!settings.isEnabled) return;

    // 0. Subtle corner frost vignette
    if (settings.showCornerFrost) {
        [self drawCornerFrostInContext:ctx];
    }

    // 1. Window snowdrifts back-to-front
    NSArray<NSNumber *> *ordered = _physics.orderedWindowIDs;
    for (NSInteger i = (NSInteger)ordered.count - 1; i >= 0; i--) {
        NSNumber *idNum = ordered[(NSUInteger)i];
        SnowDrift *drift = _physics.windowDrifts[idNum];
        if (drift && [drift maxCurrentHeight] > 0.6) {
            [self drawDrift:drift inContext:ctx];
        }
    }

    // 1b. Garlands (presets: Top Bar, All Windows, Top + Windows, Frame + custom)
    BOOL showTop = (settings.garlandPreset == GarlandPresetTopBar ||
                    settings.garlandPreset == GarlandPresetTopAndWindows ||
                    settings.garlandPreset == GarlandPresetFrame);
    if (showTop && _scene.menuBarGarland) {
        [self drawGarland:_scene.menuBarGarland pattern:settings.garlandPattern palette:settings.garlandPalette inContext:ctx];
    }
    if (settings.garlandPreset == GarlandPresetFrame) {
        for (GarlandString *fg in _scene.frameGarlands) {
            [self drawGarland:fg pattern:settings.garlandPattern palette:settings.garlandPalette inContext:ctx];
        }
    }
    for (NSInteger i = (NSInteger)ordered.count - 1; i >= 0; i--) {
        NSNumber *idNum = ordered[(NSUInteger)i];
        GarlandString *wg = _scene.windowGarlands[idNum];
        if (wg) {
            SnowDrift *drift = _physics.windowDrifts[idNum];
            CGContextSaveGState(ctx);
            if ([self clipContext:ctx toVisibleSpansOfDrift:drift]) {
                [self drawGarland:wg pattern:settings.garlandPattern palette:settings.garlandPalette inContext:ctx];
            }
            CGContextRestoreGState(ctx);
        }
    }
    for (GarlandString *g in _scene.customGarlands) {
        CGContextSaveGState(ctx);
        if (g.windowID == 0 || [self clipContext:ctx toVisibleSpansOfDrift:_physics.windowDrifts[@(g.windowID)]]) {
            [self drawGarland:g pattern:settings.garlandPattern palette:settings.garlandPalette inContext:ctx];
        }
        CGContextRestoreGState(ctx);
    }

    // 2. Realistic Christmas tree with garland (primary screen)
    if (_scene.isPrimaryScreen && settings.showTree) {
        [self drawRealisticTreeInContext:ctx];
    }

    // 3. Bottom-of-screen snowdrift
    if ([_physics.bottomDrift maxCurrentHeight] > 0.6) {
        [self drawDrift:_physics.bottomDrift inContext:ctx];
    }
}

- (void)drawDynamicLayerInContext:(CGContextRef)ctx dirtyRect:(CGRect)dirtyRect {
    CGContextClearRect(ctx, dirtyRect);
    SnowSettings *settings = [SnowSettings shared];
    if (!settings.isEnabled) return;

    // Live dragging preview garland
    if (_scene.previewGarland) {
        [self drawGarland:_scene.previewGarland pattern:settings.garlandPattern palette:settings.garlandPalette inContext:ctx];
    }

    // Snowmen (clipped to visible window spans so rear snowmen hide behind front windows!)
    for (Snowman *sm in _scene.snowmen) {
        CGContextSaveGState(ctx);
        if (sm.windowID == 0 || [self clipContext:ctx toVisibleSpansOfDrift:_physics.windowDrifts[@(sm.windowID)]]) {
            [self drawSnowman:sm inContext:ctx];
        }
        CGContextRestoreGState(ctx);
    }

    // Desktop cat, treats, laser dot & Labs characters
    for (PatrickDive *pat in _scene.patricks) {
        [self drawPatrick:pat inContext:ctx];
    }
    if (_scene.isPrimaryScreen && settings.showSquidward) {
        [self drawSquidward:_scene.squidward inContext:ctx];
    }
    if (_scene.isPrimaryScreen && settings.showCat) {
        for (CatTreat *treat in _scene.treats) {
            [self drawCatTreat:treat inContext:ctx];
        }
        [self drawCat:_scene.cat settings:settings inContext:ctx];
        if (settings.catLaserActive && _scene.hasLastMouse) {
            [self drawLaserDotAt:_scene.lastMouseLocal inContext:ctx];
        }
    }

    // Snowplow trucks (clipped to visible window spans so plows drive BEHIND overlapping front windows!)
    for (SnowPlow *plow in _scene.plows) {
        CGContextSaveGState(ctx);
        if (plow.windowID == 0 || [self clipContext:ctx toVisibleSpansOfDrift:_physics.windowDrifts[@(plow.windowID)]]) {
            [self drawSnowPlow:plow inContext:ctx];
        }
        CGContextRestoreGState(ctx);
    }

    // Santa's sleigh & galloping reindeer swooping over the Dock to blow snow away!
    for (SnowHelicopter *sleigh in _scene.helicopters) {
        [self drawSantaSleigh:sleigh inContext:ctx];
    }

    // Rolling snowball under cursor (sculpting mode)
    if (_scene.rollingBall.active) {
        [self drawRollingBall:_scene.rollingBall inContext:ctx];
    }

    // Snowball fight splats, flying snowballs, Catch-the-Fish arcade items, tornado & explosion
    for (FishArcadeItem *fi in _scene.fishItems) {
        [self drawFishArcadeItem:fi inContext:ctx];
    }
    for (SnowSplat *sp in _scene.splats) {
        [self drawSplat:sp inContext:ctx];
    }
    for (ThrownSnowball *tb in _scene.thrownBalls) {
        [self drawThrownSnowball:tb inContext:ctx];
    }
    if (_scene.tornado.active) {
        [self drawTornado:_scene.tornado inContext:ctx];
    }
    if (_scene.explosionProgress > 0.0) {
        [self drawExplosion:_scene.explosionProgress inContext:ctx];
    }

    // CPU fallback for snow particles ONLY if Metal is unavailable
    if (!_metalSnowView.metalAvailable && _flakeSprite) {
        SnowFlake *flakes = _physics.flakes;
        NSInteger count = _physics.flakeCount;
        CGContextSetInterpolationQuality(ctx, kCGInterpolationNone);
        const CGFloat invStep = 8.0 / (CGFloat)(M_PI * 2.0);
        CGFloat lastAlpha = -1.0;
        for (NSInteger i = 0; i < count; i++) {
            SnowFlake f = flakes[i];
            CGImageRef sprite = _flakeSprite;
            CGFloat scaleMul = 2.4;
            if (f.kind == FlakeKindCrystal) {
                int rot = ((int)floor(f.angle * invStep)) & 7;
                if (_crystalSprites[rot]) sprite = _crystalSprites[rot];
                scaleMul = 2.8;
            } else if (f.kind == FlakeKindTuft || f.kind == FlakeKindPowder) {
                if (_tuftSprite) sprite = _tuftSprite;
                scaleMul = 2.4;
            } else if (f.kind == FlakeKindClod) {
                int rot = ((int)floor(f.angle * invStep)) & 7;
                CGImageRef clod = _clodSprites[f.variant % 6][rot];
                if (clod) sprite = clod;
                scaleMul = 2.9;
            }

            if (fabs(f.alpha - lastAlpha) > 0.08) {
                CGContextSetAlpha(ctx, f.alpha);
                lastAlpha = f.alpha;
            }
            CGFloat d = f.radius * scaleMul;
            CGContextDrawImage(ctx, CGRectMake(f.x - d * 0.5, f.y - d * 0.5, d, d), sprite);
        }
        CGContextSetAlpha(ctx, 1.0);
        CGContextSetInterpolationQuality(ctx, kCGInterpolationLow);
    }

    // Score popups & HUD banner
    for (FloatingPopup *pop in _scene.popups) {
        [self drawFloatingPopup:pop];
    }
    if (self.interactionMode != OverlayModeNone && _scene.isPrimaryScreen) {
        [self drawModeBanner];
    }
}

#pragma mark - Occlusion Clipping

- (BOOL)clipContext:(CGContextRef)ctx toVisibleSpansOfDrift:(SnowDrift *)drift {
    if (!drift || !drift.isWindowDrift) return YES;
    NSArray<NSValue *> *spans = drift.visibleSpans;
    if (spans.count == 0) return NO;

    CGRect rects[16];
    NSUInteger count = MIN((NSUInteger)16, spans.count);
    for (NSUInteger i = 0; i < count; i++) {
        HorizontalSpan s;
        [spans[i] getValue:&s];
        rects[i] = CGRectMake(s.startX, 0.0, MAX(0.0, s.endX - s.startX), self.bounds.size.height);
    }
    CGContextClipToRects(ctx, rects, count);
    return YES;
}

#pragma mark - Snowdrifts

- (void)drawDrift:(SnowDrift *)drift inContext:(CGContextRef)ctx {
    NSArray<NSValue *> *spans = drift.visibleSpans;
    if (!drift.isWindowDrift) {
        HorizontalSpan full = { drift.originX, drift.originX + drift.width };
        spans = @[ [NSValue valueWithBytes:&full objCType:@encode(HorizontalSpan)] ];
    }
    if (spans.count == 0) return;

    CGFloat *heights = drift.heights;
    NSInteger binCount = drift.binCount;
    CGFloat binW = drift.binWidth;
    CGFloat baseY = drift.baseY;
    CGFloat maxH = [drift maxCurrentHeight];
    const CGFloat minVisibleH = 0.45;

    for (NSValue *val in spans) {
        HorizontalSpan span;
        [val getValue:&span];

        NSInteger startIdx = MAX(0, (NSInteger)floor((span.startX - drift.originX) / binW));
        NSInteger endIdx = MIN(binCount - 1, (NSInteger)ceil((span.endX - drift.originX) / binW));
        if (endIdx - startIdx < 1) continue;

        NSInteger i = startIdx;
        while (i <= endIdx) {
            while (i <= endIdx && heights[i] < minVisibleH) i++;
            if (i > endIdx) break;
            NSInteger runStart = MAX(startIdx, i - 1);
            while (i <= endIdx && heights[i] >= minVisibleH) i++;
            NSInteger runEnd = MIN(endIdx, i);
            if (runEnd - runStart < 1) continue;

            CGMutablePathRef path = CGPathCreateMutable();
            CGFloat firstX = MAX(span.startX, drift.originX + (CGFloat)runStart * binW);
            CGFloat lastX = MIN(span.endX, drift.originX + (CGFloat)runEnd * binW);

            CGPathMoveToPoint(path, NULL, firstX, baseY);
            CGFloat startH = (heights[runStart] < minVisibleH) ? 0.0 : heights[runStart];
            CGPoint prevPt = CGPointMake(firstX, baseY - startH);
            CGPathAddLineToPoint(path, NULL, prevPt.x, prevPt.y);

            for (NSInteger j = runStart + 1; j <= runEnd; j++) {
                CGFloat x = MIN(span.endX, drift.originX + (CGFloat)j * binW);
                CGFloat h = (heights[j] < minVisibleH) ? 0.0 : heights[j];
                CGPoint pt = CGPointMake(x, baseY - h);
                CGPoint mid = CGPointMake((prevPt.x + pt.x) * 0.5, (prevPt.y + pt.y) * 0.5);
                CGPathAddQuadCurveToPoint(path, NULL, prevPt.x, prevPt.y, mid.x, mid.y);
                prevPt = pt;
            }
            CGPathAddLineToPoint(path, NULL, prevPt.x, prevPt.y);
            CGPathAddLineToPoint(path, NULL, lastX, baseY);
            CGPathCloseSubpath(path);

            // Fast hardware-friendly fill + crisp icy rim (replaces expensive per-frame CPU Gaussian shadow blur!)
            CGContextSaveGState(ctx);
            CGContextAddPath(ctx, path);
            CGContextClip(ctx);
            CGContextDrawLinearGradient(
                ctx, _driftGradient, CGPointMake(0, baseY - maxH), CGPointMake(0, baseY),
                kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation
            );
            CGContextRestoreGState(ctx);

            CGContextSetRGBStrokeColor(ctx, 0.72, 0.84, 0.96, 0.45);
            CGContextSetLineWidth(ctx, 1.0);
            CGContextAddPath(ctx, path);
            CGContextStrokePath(ctx);

            CGPathRelease(path);
        }
    }
}

#pragma mark - Realistic Christmas Tree

- (void)drawPineLayerAtX:(CGFloat)cx
                    topY:(CGFloat)topY
                   baseY:(CGFloat)baseY
                   halfW:(CGFloat)halfW
                 fronds:(int)fronds
                   color:(const CGFloat *)rgb
               inContext:(CGContextRef)ctx {
    CGMutablePathRef path = CGPathCreateMutable();
    CGPathMoveToPoint(path, NULL, cx, topY);

    // Right side feathered pine boughs
    for (int f = 1; f <= fronds; f++) {
        CGFloat u = (CGFloat)f / (CGFloat)fronds;
        CGFloat tipX = cx + halfW * pow(u, 0.88);
        CGFloat tipY = topY + (baseY - topY) * u + ((f == fronds) ? 4.0 : 2.0);
        CGFloat notchX = tipX - (halfW * 0.14) * (0.6 + 0.4 * u);
        CGFloat notchY = tipY - (baseY - topY) * 0.10;
        CGPathAddLineToPoint(path, NULL, tipX, tipY);
        if (f < fronds) {
            CGPathAddLineToPoint(path, NULL, notchX, notchY);
        }
    }

    // Bottom scalloped bough edge from right to left
    int bottomTufts = MAX(4, fronds + 1);
    for (int b = bottomTufts - 1; b >= 1; b--) {
        CGFloat u = (CGFloat)b / (CGFloat)bottomTufts;
        CGFloat bx = cx - halfW + (halfW * 2.0) * u;
        CGFloat sag = 5.0 * sin(u * M_PI);
        CGFloat dip = (b % 2 == 0) ? 4.5 : -2.5;
        CGPathAddLineToPoint(path, NULL, bx, baseY + sag + dip);
    }

    // Left side feathered pine boughs (bottom back to top)
    for (int f = fronds; f >= 1; f--) {
        CGFloat u = (CGFloat)f / (CGFloat)fronds;
        CGFloat tipX = cx - halfW * pow(u, 0.88);
        CGFloat tipY = topY + (baseY - topY) * u + ((f == fronds) ? 4.0 : 2.0);
        CGFloat notchX = tipX + (halfW * 0.14) * (0.6 + 0.4 * u);
        CGFloat notchY = tipY - (baseY - topY) * 0.10;
        CGPathAddLineToPoint(path, NULL, tipX, tipY);
        if (f > 1) {
            CGPathAddLineToPoint(path, NULL, notchX, notchY);
        }
    }
    CGPathCloseSubpath(path);

    CGContextSetRGBFillColor(ctx, rgb[0], rgb[1], rgb[2], 0.99);
    CGContextAddPath(ctx, path);
    CGContextFillPath(ctx);

    // Subtle organic snow frost along upper frond tips
    CGContextSaveGState(ctx);
    CGContextSetRGBStrokeColor(ctx, 0.94, 0.98, 1.0, 0.72);
    CGContextSetLineWidth(ctx, 2.2);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    for (int side = -1; side <= 1; side += 2) {
        CGFloat tipX = cx + side * halfW * 0.96;
        CGFloat tipY = baseY + 1.5;
        CGContextMoveToPoint(ctx, cx + side * halfW * 0.58, baseY - (baseY - topY) * 0.28);
        CGContextAddQuadCurveToPoint(ctx, cx + side * halfW * 0.80, baseY - 4.0, tipX, tipY);
        CGContextStrokePath(ctx);
    }
    CGContextRestoreGState(ctx);

    CGPathRelease(path);
}

- (void)drawRealisticTreeInContext:(CGContextRef)ctx {
    CGFloat cx = _scene.treeX;
    CGFloat baseY = _scene.treeBaseY;
    CGFloat t = _scene.time;
    CGFloat sparkleBoost = 1.0 + _scene.treeSparkle * 0.65;

    CGContextSaveGState(ctx);

    // Subtle warm golden holiday glow behind the tree (fast cached sprite!)
    if (_warmGlowSprite) {
        CGContextSetAlpha(ctx, 0.22);
        CGContextDrawImage(ctx, CGRectMake(cx - 125.0, baseY - 207.0, 250.0, 250.0), _warmGlowSprite);
        CGContextSetAlpha(ctx, 1.0);
    }

    // 1. Tapered textured bark trunk
    CGMutablePathRef trunk = CGPathCreateMutable();
    CGPathMoveToPoint(trunk, NULL, cx - 10, baseY - 28);
    CGPathAddLineToPoint(trunk, NULL, cx + 10, baseY - 28);
    CGPathAddLineToPoint(trunk, NULL, cx + 14, baseY);
    CGPathAddLineToPoint(trunk, NULL, cx - 14, baseY);
    CGPathCloseSubpath(trunk);
    CGContextSetRGBFillColor(ctx, 0.30, 0.18, 0.10, 1.0);
    CGContextAddPath(ctx, trunk);
    CGContextFillPath(ctx);
    CGPathRelease(trunk);

    // Subtle bark highlight
    CGContextSetRGBFillColor(ctx, 0.42, 0.27, 0.16, 0.6);
    CGContextFillRect(ctx, CGRectMake(cx - 5, baseY - 26, 4, 24));

    // 2. Six lush overlapping feathered pine tiers (dark shadow under-layer + brighter spruce front-layer)
    const CGFloat tBase[6] = { baseY - 22, baseY - 50, baseY - 78, baseY - 105, baseY - 130, baseY - 152 };
    const CGFloat tTop[6]  = { baseY - 76, baseY - 104, baseY - 130, baseY - 152, baseY - 170, baseY - 186 };
    const CGFloat tHW[6]   = { 68.0, 58.0, 48.0, 38.0, 28.0, 18.0 };
    const int tFronds[6]   = { 5, 5, 4, 4, 3, 3 };

    for (int k = 0; k < 6; k++) {
        // Darker deep pine shadow layer slightly lower & wider
        CGFloat darkCol[3] = { 0.04 + k * 0.008, 0.19 + k * 0.018, 0.10 + k * 0.010 };
        [self drawPineLayerAtX:cx
                          topY:tTop[k] + 2.0
                         baseY:tBase[k] + 4.0
                         halfW:tHW[k] + 2.5
                        fronds:tFronds[k]
                         color:darkCol
                     inContext:ctx];

        // Rich evergreen needle foreground layer
        CGFloat frontCol[3] = { 0.07 + k * 0.014, 0.28 + k * 0.032, 0.14 + k * 0.016 };
        [self drawPineLayerAtX:cx
                          topY:tTop[k]
                         baseY:tBase[k]
                         halfW:tHW[k] * 0.94
                        fronds:tFronds[k]
                         color:frontCol
                     inContext:ctx];
    }

    // 3. Glossy glass ornaments (baubles)
    const CGFloat ornaments[10][5] = {
        // dx, dyFromBase, radius, colorIdx
        { -34, -36, 4.5, 0, 0 }, {  22, -40, 4.8, 1, 0 }, {  -6, -54, 4.4, 2, 0 },
        {  36, -62, 4.2, 0, 0 }, { -26, -72, 4.5, 1, 0 }, {  10, -84, 4.3, 0, 0 },
        { -18, -100, 4.0, 2, 0 }, {  20, -108, 4.0, 1, 0 }, {  -6, -128, 3.8, 0, 0 },
        {  10, -144, 3.5, 1, 0 }
    };
    const CGFloat ornRGB[3][3] = {
        { 0.86, 0.14, 0.18 }, // ruby red
        { 0.96, 0.76, 0.18 }, // warm gold
        { 0.34, 0.74, 0.96 }  // ice blue
    };
    for (int o = 0; o < 10; o++) {
        CGFloat ox = cx + ornaments[o][0];
        CGFloat oy = baseY + ornaments[o][1];
        CGFloat r = ornaments[o][2];
        const CGFloat *rgb = ornRGB[(int)ornaments[o][3]];
        CGContextSetRGBFillColor(ctx, rgb[0], rgb[1], rgb[2], 0.96);
        CGContextFillEllipseInRect(ctx, CGRectMake(ox - r, oy - r, r * 2, r * 2));
        // Glass specular highlight
        CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, 0.75);
        CGContextFillEllipseInRect(ctx, CGRectMake(ox - r * 0.45, oy - r * 0.55, r * 0.55, r * 0.45));
    }

    // 4. Draped fairy-light garland (4 graceful swoops)
    const CGFloat bulbColors[5][3] = {
        { 1.00, 0.90, 0.55 }, // warm white
        { 1.00, 0.32, 0.28 }, // ruby
        { 1.00, 0.80, 0.22 }, // gold
        { 0.35, 0.86, 1.00 }, // ice blue
        { 0.45, 0.98, 0.58 }  // mint
    };
    int bulbIdx = 0;
    for (int k = 0; k < 4; k++) {
        CGFloat yL = tBase[k] - 6.0;
        CGFloat yR = tBase[k] - 18.0;
        CGFloat hw = tHW[k] * 0.76;
        CGPoint p0 = CGPointMake(cx - hw, yL);
        CGPoint p2 = CGPointMake(cx + hw, yR);
        CGPoint ctrl = CGPointMake(cx, MAX(yL, yR) + 12.0);

        CGContextSetRGBStrokeColor(ctx, 0.85, 0.75, 0.35, 0.35);
        CGContextSetLineWidth(ctx, 1.0);
        CGContextMoveToPoint(ctx, p0.x, p0.y);
        CGContextAddQuadCurveToPoint(ctx, ctrl.x, ctrl.y, p2.x, p2.y);
        CGContextStrokePath(ctx);

        int count = 7 - k;
        for (int b = 0; b < count; b++) {
            CGFloat u = (CGFloat)(b + 0.5) / (CGFloat)count;
            CGFloat inv = 1.0 - u;
            CGFloat bx = inv * inv * p0.x + 2.0 * inv * u * ctrl.x + u * u * p2.x;
            CGFloat by = inv * inv * p0.y + 2.0 * inv * u * ctrl.y + u * u * p2.y;

            CGFloat pulse = (0.50 + 0.50 * sin(t * 3.0 + bulbIdx * 1.17)) * sparkleBoost;
            const CGFloat *col = bulbColors[bulbIdx % 5];

            // Soft wide halo
            CGContextSetRGBFillColor(ctx, col[0], col[1], col[2], MIN(0.45, 0.22 * pulse));
            CGContextFillEllipseInRect(ctx, CGRectMake(bx - 8.5, by - 8.5, 17, 17));
            // Core bulb
            CGContextSetRGBFillColor(ctx, col[0], col[1], col[2], MIN(1.0, 0.75 + 0.25 * pulse));
            CGContextFillEllipseInRect(ctx, CGRectMake(bx - 2.6, by - 2.6, 5.2, 5.2));
            // Bright filament
            CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, MIN(1.0, 0.85 * pulse));
            CGContextFillEllipseInRect(ctx, CGRectMake(bx - 1.0, by - 1.2, 2.0, 2.0));
            bulbIdx++;
        }
    }

    // 5. Shimmering Golden Star Topper
    CGFloat starY = tTop[5] - 4.0;
    CGFloat starPulse = (0.72 + 0.28 * sin(t * 2.6)) * sparkleBoost;
    CGContextSetRGBFillColor(ctx, 1.0, 0.90, 0.40, MIN(0.45, 0.26 * starPulse));
    CGContextFillEllipseInRect(ctx, CGRectMake(cx - 18, starY - 18, 36, 36));

    CGMutablePathRef star = CGPathCreateMutable();
    for (int i = 0; i < 10; i++) {
        CGFloat angle = -M_PI_2 + i * (M_PI / 5.0);
        CGFloat rad = (i % 2 == 0) ? 11.5 : 4.8;
        CGFloat sx = cx + cos(angle) * rad;
        CGFloat sy = starY + sin(angle) * rad;
        if (i == 0) CGPathMoveToPoint(star, NULL, sx, sy);
        else CGPathAddLineToPoint(star, NULL, sx, sy);
    }
    CGPathCloseSubpath(star);
    CGContextSetRGBFillColor(ctx, 1.0, 0.85, 0.22, 1.0);
    CGContextAddPath(ctx, star);
    CGContextFillPath(ctx);
    CGPathRelease(star);

    CGContextSetRGBFillColor(ctx, 1.0, 0.98, 0.82, 0.9);
    CGContextFillEllipseInRect(ctx, CGRectMake(cx - 2.5, starY - 2.5, 5.0, 5.0));

    CGContextRestoreGState(ctx);
}

#pragma mark - Snowman & Rolling Snowball

- (void)drawRollingBall:(RollingSnowball *)rb inContext:(CGContextRef)ctx {
    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx, rb.x, rb.y);
    [self drawSnowballAt:CGPointZero radius:rb.radius inContext:ctx];

    // Rotating subtle snow-texture arcs so it visibly rolls!
    CGContextRotateCTM(ctx, rb.rotation);
    if (rb.hasFace) {
        // 3rd snowball already has the cute face & carrot nose!
        CGContextSetRGBFillColor(ctx, 0.12, 0.14, 0.18, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(-rb.radius * 0.44, -rb.radius * 0.30, 2.5, 2.5));
        CGContextFillEllipseInRect(ctx, CGRectMake(rb.radius * 0.22, -rb.radius * 0.30, 2.5, 2.5));

        CGMutablePathRef carrot = CGPathCreateMutable();
        CGPathMoveToPoint(carrot, NULL, 0, -0.5);
        CGPathAddLineToPoint(carrot, NULL, rb.radius * 0.95, 1.2);
        CGPathAddLineToPoint(carrot, NULL, 0, 2.4);
        CGPathCloseSubpath(carrot);
        CGContextSetRGBFillColor(ctx, 0.98, 0.48, 0.10, 1.0);
        CGContextAddPath(ctx, carrot);
        CGContextFillPath(ctx);
        CGPathRelease(carrot);
    } else {
        CGContextSetRGBStrokeColor(ctx, 0.72, 0.84, 0.95, 0.55);
        CGContextSetLineWidth(ctx, 1.4);
        CGContextAddArc(ctx, 0, 0, rb.radius * 0.58, 0.2, 1.4, 0);
        CGContextStrokePath(ctx);
        CGContextAddArc(ctx, 0, 0, rb.radius * 0.42, 3.2, 4.5, 0);
        CGContextStrokePath(ctx);
    }

    CGContextRestoreGState(ctx);
}

- (void)drawSnowman:(Snowman *)sm inContext:(CGContextRef)ctx {
    CGContextSaveGState(ctx);

    CGFloat scale = 1.0 + 0.14 * sin(sm.bounce * M_PI);
    CGContextTranslateCTM(ctx, sm.x, sm.baseY);
    CGContextScaleCTM(ctx, scale, scale);

    CGFloat r1 = MAX(10.0, sm.r1);
    CGFloat r2 = MAX(8.0, sm.r2);
    CGFloat r3 = MAX(6.5, sm.r3);

    // Stage 1: Base snowball
    [self drawSnowballAt:CGPointMake(0, -r1 + 2.0) radius:r1 inContext:ctx];

    // Stage 2: Torso + twig arms + coal buttons
    if (sm.stage >= 2) {
        CGFloat y2 = -(r1 * 2.0 - 4.0) - r2 + 3.0;
        CGContextSetRGBStrokeColor(ctx, 0.40, 0.25, 0.13, 0.95);
        CGContextSetLineWidth(ctx, 2.0);
        CGContextSetLineCap(ctx, kCGLineCapRound);
        CGContextMoveToPoint(ctx, -r2 + 2, y2);
        CGContextAddLineToPoint(ctx, -r2 - 12, y2 - 7);
        CGContextMoveToPoint(ctx, -r2 - 8, y2 - 5);
        CGContextAddLineToPoint(ctx, -r2 - 10, y2 - 11);

        CGContextMoveToPoint(ctx, r2 - 2, y2);
        CGContextAddLineToPoint(ctx, r2 + 12, y2 - 7);
        CGContextMoveToPoint(ctx, r2 + 8, y2 - 5);
        CGContextAddLineToPoint(ctx, r2 + 10, y2 - 11);
        CGContextStrokePath(ctx);

        [self drawSnowballAt:CGPointMake(0, y2) radius:r2 inContext:ctx];

        CGContextSetRGBFillColor(ctx, 0.15, 0.17, 0.20, 0.95);
        CGContextFillEllipseInRect(ctx, CGRectMake(-1.6, y2 - r2 * 0.42, 3.2, 3.2));
        CGContextFillEllipseInRect(ctx, CGRectMake(-1.6, y2, 3.2, 3.2));
        CGContextFillEllipseInRect(ctx, CGRectMake(-1.6, y2 + r2 * 0.42, 3.2, 3.2));
    }

    // Stage 3: Head + carrot nose + scarf + hat
    if (sm.stage >= 3) {
        CGFloat y2 = -(r1 * 2.0 - 4.0) - r2 + 3.0;
        CGFloat y3 = y2 - r2 - r3 + 3.5;

        [self drawSnowballAt:CGPointMake(0, y3) radius:r3 inContext:ctx];

        if (!sm.hatKnockedOff) {
            const CGFloat scarfRGB[3][3] = {
                { 0.88, 0.18, 0.22 },
                { 0.18, 0.54, 0.90 },
                { 0.18, 0.68, 0.36 }
            };
            const CGFloat *sc = scarfRGB[sm.scarfColorIndex % 3];
            CGContextSetRGBFillColor(ctx, sc[0], sc[1], sc[2], 0.98);
            CGContextFillRect(ctx, CGRectMake(-r3 - 0.5, y3 + r3 - 2.5, r3 * 2.0 + 1.0, 4.2));
            CGMutablePathRef tail = CGPathCreateMutable();
            CGPathMoveToPoint(tail, NULL, 3.5, y3 + r3 + 1.0);
            CGPathAddLineToPoint(tail, NULL, 9.0, y3 + r3 + 1.0);
            CGPathAddLineToPoint(tail, NULL, 10.5, y3 + r3 + 11.0);
            CGPathAddLineToPoint(tail, NULL, 5.0, y3 + r3 + 10.0);
            CGPathCloseSubpath(tail);
            CGContextAddPath(ctx, tail);
            CGContextFillPath(ctx);
            CGPathRelease(tail);
        }

        CGContextSetRGBFillColor(ctx, 0.12, 0.14, 0.18, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(-r3 * 0.46, y3 - r3 * 0.32, 2.3, 2.3));
        CGContextFillEllipseInRect(ctx, CGRectMake(r3 * 0.22, y3 - r3 * 0.32, 2.3, 2.3));

        CGMutablePathRef carrot = CGPathCreateMutable();
        CGPathMoveToPoint(carrot, NULL, 0, y3 - 0.5);
        CGPathAddLineToPoint(carrot, NULL, r3 * 0.95, y3 + 1.2);
        CGPathAddLineToPoint(carrot, NULL, 0, y3 + 2.4);
        CGPathCloseSubpath(carrot);
        CGContextSetRGBFillColor(ctx, 0.98, 0.48, 0.10, 1.0);
        CGContextAddPath(ctx, carrot);
        CGContextFillPath(ctx);
        CGPathRelease(carrot);

        if (!sm.hatKnockedOff) {
            CGFloat hatY = y3 - r3 + 1.5;
            if (sm.hatStyle == 0) {
                CGContextSetRGBFillColor(ctx, 0.14, 0.15, 0.19, 1.0);
                CGContextFillRect(ctx, CGRectMake(-r3 * 1.2, hatY - 2.5, r3 * 2.4, 3.0));
                CGContextFillRect(ctx, CGRectMake(-r3 * 0.82, hatY - 13.0, r3 * 1.64, 11.0));
                CGContextSetRGBFillColor(ctx, 0.88, 0.18, 0.22, 1.0);
                CGContextFillRect(ctx, CGRectMake(-r3 * 0.82, hatY - 5.0, r3 * 1.64, 2.5));
            } else if (sm.hatStyle == 1) {
                CGContextSetRGBFillColor(ctx, 0.88, 0.18, 0.24, 1.0);
                CGContextFillEllipseInRect(ctx, CGRectMake(-r3 * 0.95, hatY - 10.5, r3 * 1.9, 12.5));
                CGContextSetRGBFillColor(ctx, 0.98, 0.98, 1.0, 1.0);
                CGContextFillRect(ctx, CGRectMake(-r3 * 1.05, hatY - 2.2, r3 * 2.1, 3.2));
                CGContextFillEllipseInRect(ctx, CGRectMake(-3.2, hatY - 15.0, 6.4, 6.4));
            } else {
                CGMutablePathRef bkt = CGPathCreateMutable();
                CGPathMoveToPoint(bkt, NULL, -r3 * 0.9, hatY + 1.0);
                CGPathAddLineToPoint(bkt, NULL, r3 * 0.9, hatY + 1.0);
                CGPathAddLineToPoint(bkt, NULL, r3 * 0.65, hatY - 11.0);
                CGPathAddLineToPoint(bkt, NULL, -r3 * 0.65, hatY - 11.0);
                CGPathCloseSubpath(bkt);
                CGContextSetRGBFillColor(ctx, 0.26, 0.48, 0.72, 1.0);
                CGContextAddPath(ctx, bkt);
                CGContextFillPath(ctx);
                CGPathRelease(bkt);
            }
        }
    }

    CGContextRestoreGState(ctx);
}

- (void)drawSnowballAt:(CGPoint)center radius:(CGFloat)r inContext:(CGContextRef)ctx {
    CGRect rect = CGRectMake(center.x - r, center.y - r, r * 2.0, r * 2.0);
    CGContextSetRGBFillColor(ctx, 0.97, 0.99, 1.0, 0.98);
    CGContextFillEllipseInRect(ctx, rect);
    CGContextSetRGBStrokeColor(ctx, 0.74, 0.85, 0.96, 0.60);
    CGContextSetLineWidth(ctx, 1.0);
    CGContextStrokeEllipseInRect(ctx, rect);
}

#pragma mark - Desktop Cat, Treats & Laser

- (void)drawCatTreat:(CatTreat *)t inContext:(CGContextRef)ctx {
    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx, t.x, t.y);
    // Cute little fish treat
    CGContextSetRGBFillColor(ctx, 0.36, 0.72, 0.94, 0.96);
    CGContextFillEllipseInRect(ctx, CGRectMake(-7, -3.5, 12, 7));
    CGMutablePathRef tail = CGPathCreateMutable();
    CGPathMoveToPoint(tail, NULL, 4, 0);
    CGPathAddLineToPoint(tail, NULL, 9.5, -4);
    CGPathAddLineToPoint(tail, NULL, 9.5, 4);
    CGPathCloseSubpath(tail);
    CGContextAddPath(ctx, tail);
    CGContextFillPath(ctx);
    CGPathRelease(tail);
    CGContextSetRGBFillColor(ctx, 0.10, 0.14, 0.20, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(-4.5, -1.5, 1.8, 1.8));
    CGContextRestoreGState(ctx);
}

- (void)drawLaserDotAt:(CGPoint)pt inContext:(CGContextRef)ctx {
    CGContextSaveGState(ctx);
    CGFloat pulse = 0.8 + 0.2 * sin(_scene.time * 18.0);
    CGContextSetRGBFillColor(ctx, 1.0, 0.12, 0.14, 0.30 * pulse);
    CGContextFillEllipseInRect(ctx, CGRectMake(pt.x - 10, pt.y - 10, 20, 20));
    CGContextSetRGBFillColor(ctx, 1.0, 0.18, 0.20, 0.95);
    CGContextFillEllipseInRect(ctx, CGRectMake(pt.x - 3.5, pt.y - 3.5, 7, 7));
    CGContextSetRGBFillColor(ctx, 1.0, 0.92, 0.92, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(pt.x - 1.4, pt.y - 1.4, 2.8, 2.8));
    CGContextRestoreGState(ctx);
}

- (void)drawBengalRosetteAtX:(CGFloat)x y:(CGFloat)y rx:(CGFloat)rx ry:(CGFloat)ry inContext:(CGContextRef)ctx {
    // Silver Bengal two-tone leopard rosette: charcoal outer ring + smoky silver-gray center
    CGContextSetRGBFillColor(ctx, 0.16, 0.18, 0.22, 0.92);
    CGContextFillEllipseInRect(ctx, CGRectMake(x - rx, y - ry, rx * 2.0, ry * 2.0));
    CGContextSetRGBFillColor(ctx, 0.44, 0.47, 0.52, 0.90);
    CGContextFillEllipseInRect(ctx, CGRectMake(x - rx * 0.56, y - ry * 0.56, rx * 1.12, ry * 1.12));
}

- (void)drawCat:(SnowCat *)c settings:(SnowSettings *)settings inContext:(CGContextRef)ctx {
    CGContextSaveGState(ctx);

    // Coat color palettes (body, tail, chest/paws, stripe, eye iris)
    CGFloat bodyRGB[3], tailRGB[3], chestRGB[3], stripeRGB[3], eyeRGB[3];
    BOOL isBengal = (settings.catCoat == CatCoatBengal);
    BOOL hasStripes = (settings.catCoat == CatCoatGinger || settings.catCoat == CatCoatGray);

    if (isBengal) {
        bodyRGB[0]   = 0.70; bodyRGB[1]   = 0.73; bodyRGB[2]   = 0.77; // sleek silver-gray coat
        tailRGB[0]   = 0.60; tailRGB[1]   = 0.63; tailRGB[2]   = 0.68;
        chestRGB[0]  = 0.98; chestRGB[1]  = 0.99; chestRGB[2]  = 1.00; // crisp white paws & chest!
        stripeRGB[0] = 0.16; stripeRGB[1] = 0.18; stripeRGB[2] = 0.22; // charcoal markings
        eyeRGB[0]    = 0.22; eyeRGB[1]    = 0.80; eyeRGB[2]    = 0.44; // vivid emerald green!
    } else if (settings.catCoat == CatCoatTuxedo) {
        bodyRGB[0]   = 0.15; bodyRGB[1]   = 0.16; bodyRGB[2]   = 0.20;
        tailRGB[0]   = 0.12; tailRGB[1]   = 0.13; tailRGB[2]   = 0.16;
        chestRGB[0]  = 0.98; chestRGB[1]  = 0.98; chestRGB[2]  = 1.00;
        stripeRGB[0] = 0.10; stripeRGB[1] = 0.11; stripeRGB[2] = 0.14;
        eyeRGB[0]    = 0.92; eyeRGB[1]    = 0.76; eyeRGB[2]    = 0.24; // warm amber
    } else if (settings.catCoat == CatCoatSnow) {
        bodyRGB[0]   = 0.96; bodyRGB[1]   = 0.97; bodyRGB[2]   = 1.00;
        tailRGB[0]   = 0.89; tailRGB[1]   = 0.91; tailRGB[2]   = 0.96;
        chestRGB[0]  = 1.00; chestRGB[1]  = 1.00; chestRGB[2]  = 1.00;
        stripeRGB[0] = 0.84; stripeRGB[1] = 0.88; stripeRGB[2] = 0.94;
        eyeRGB[0]    = 0.34; eyeRGB[1]    = 0.72; eyeRGB[2]    = 0.98; // crystal sky-blue
    } else if (settings.catCoat == CatCoatGray) {
        bodyRGB[0]   = 0.56; bodyRGB[1]   = 0.60; bodyRGB[2]   = 0.66;
        tailRGB[0]   = 0.46; tailRGB[1]   = 0.50; tailRGB[2]   = 0.56;
        chestRGB[0]  = 0.88; chestRGB[1]  = 0.90; chestRGB[2]  = 0.94;
        stripeRGB[0] = 0.30; stripeRGB[1] = 0.34; stripeRGB[2] = 0.40;
        eyeRGB[0]    = 0.48; eyeRGB[1]    = 0.82; eyeRGB[2]    = 0.46;
    } else {
        // Ginger Tabby
        bodyRGB[0]   = 0.93; bodyRGB[1]   = 0.55; bodyRGB[2]   = 0.21;
        tailRGB[0]   = 0.86; tailRGB[1]   = 0.47; tailRGB[2]   = 0.16;
        chestRGB[0]  = 1.00; chestRGB[1]  = 0.94; chestRGB[2]  = 0.84;
        stripeRGB[0] = 0.72; stripeRGB[1] = 0.32; stripeRGB[2] = 0.08;
        eyeRGB[0]    = 0.34; eyeRGB[1]    = 0.74; eyeRGB[2]    = 0.38;
    }

    const CGFloat catScale = 1.38;
    CGFloat bob = (c.state == CatStateWalking) ? fabs(sin(c.walkPhase)) * 2.8 : 0.0;
    CGFloat shakeDx = (c.state == CatStateShaking) ? sin(c.animPhase * 9.0) * 4.2 : 0.0;
    CGContextTranslateCTM(ctx, c.x + shakeDx, c.y - bob);
    CGContextScaleCTM(ctx, c.dir * catScale, catScale);

    // Lightweight soft contact shadow under paws (replaces expensive CPU Gaussian CGContextSetShadow!)
    if (c.state != CatStateJumpingToLedge && c.state != CatStateCarried) {
        CGFloat shW = (c.state == CatStateSleeping || c.state == CatStateStretching) ? 30.0 : 24.0;
        CGContextSetRGBFillColor(ctx, 0.08, 0.12, 0.18, 0.22);
        CGContextFillEllipseInRect(ctx, CGRectMake(-shW * 0.5, -2.5, shW, 5.0));
    }

    // Slight tilt when jumping between windows
    if (c.state == CatStateJumpingToLedge) {
        CGFloat tilt = (0.5 - c.jumpProgress) * -0.45;
        CGContextRotateCTM(ctx, tilt);
    }

    // === SPECIAL POSE 1: CURLED UP SLEEPING ===
    if (c.state == CatStateSleeping) {
        CGFloat breath = sin(c.animPhase * 0.65) * 0.9;
        // Curled oval body
        CGContextSetRGBFillColor(ctx, bodyRGB[0], bodyRGB[1], bodyRGB[2], 1.0);
        CGRect curlRect = CGRectMake(-16.0, -17.0 - breath, 31.0, 17.5 + breath);
        CGContextFillEllipseInRect(ctx, curlRect);

        // Coat markings on curled back
        if (isBengal) {
            [self drawBengalRosetteAtX:-7.5 y:-10.5 - breath * 0.5 rx:3.2 ry:2.5 inContext:ctx];
            [self drawBengalRosetteAtX:0.0  y:-12.5 - breath * 0.5 rx:3.0 ry:2.3 inContext:ctx];
            [self drawBengalRosetteAtX:-3.0 y:-6.8  rx:2.6 ry:2.0 inContext:ctx];
            [self drawBengalRosetteAtX:5.0  y:-9.0  rx:2.4 ry:2.0 inContext:ctx];
        } else if (hasStripes) {
            CGContextSetRGBStrokeColor(ctx, stripeRGB[0], stripeRGB[1], stripeRGB[2], 0.72);
            CGContextSetLineWidth(ctx, 2.0);
            for (int k = 0; k < 3; k++) {
                CGFloat sx = -9.0 + k * 5.5;
                CGContextMoveToPoint(ctx, sx, -15.5 - breath * 0.7);
                CGContextAddLineToPoint(ctx, sx - 1.5, -8.5);
            }
            CGContextStrokePath(ctx);
        }

        // Tail tucked warmly across front
        CGContextSetRGBStrokeColor(ctx, tailRGB[0], tailRGB[1], tailRGB[2], 1.0);
        CGContextSetLineWidth(ctx, 4.6);
        CGContextSetLineCap(ctx, kCGLineCapRound);
        CGContextMoveToPoint(ctx, -14.0, -5.5);
        CGContextAddQuadCurveToPoint(ctx, -2.0, 1.5, 12.0 + sin(c.tailPhase) * 1.4, -3.5);
        CGContextStrokePath(ctx);
        if (isBengal || hasStripes) {
            CGContextSetRGBStrokeColor(ctx, stripeRGB[0], stripeRGB[1], stripeRGB[2], 0.85);
            CGContextSetLineWidth(ctx, 2.2);
            CGContextMoveToPoint(ctx, -6.0, -2.2); CGContextAddLineToPoint(ctx, -4.5, -1.8);
            CGContextMoveToPoint(ctx, 1.0, -1.6);  CGContextAddLineToPoint(ctx, 2.8, -1.8);
            CGContextMoveToPoint(ctx, 8.5, -2.8);  CGContextAddLineToPoint(ctx, 11.2, -3.4);
            CGContextStrokePath(ctx);
        }

        // Tucked sleeping head
        CGFloat hx = 9.0, hy = -12.5 - breath * 0.3;
        CGContextSetRGBFillColor(ctx, bodyRGB[0], bodyRGB[1], bodyRGB[2], 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(hx - 8.5, hy - 7.8, 17.0, 15.5));
        // Ears
        CGMutablePathRef le = CGPathCreateMutable();
        CGPathMoveToPoint(le, NULL, hx - 6.5, hy - 3.5);
        CGPathAddLineToPoint(le, NULL, hx - 7.8, hy - 12.0);
        CGPathAddLineToPoint(le, NULL, hx - 1.2, hy - 6.5);
        CGPathCloseSubpath(le);
        CGContextAddPath(ctx, le); CGContextFillPath(ctx); CGPathRelease(le);
        CGMutablePathRef re = CGPathCreateMutable();
        CGPathMoveToPoint(re, NULL, hx + 1.2, hy - 6.5);
        CGPathAddLineToPoint(re, NULL, hx + 6.8, hy - 12.0);
        CGPathAddLineToPoint(re, NULL, hx + 7.5, hy - 3.5);
        CGPathCloseSubpath(re);
        CGContextAddPath(ctx, re); CGContextFillPath(ctx); CGPathRelease(re);

        // Peaceful closed curved sleeping eyes
        CGContextSetRGBStrokeColor(ctx, 0.14, 0.12, 0.10, 0.92);
        CGContextSetLineWidth(ctx, 1.4);
        CGContextAddArc(ctx, hx - 2.0, hy - 0.5, 2.2, 0.15, M_PI - 0.15, 0);
        CGContextStrokePath(ctx);
        CGContextAddArc(ctx, hx + 4.2, hy - 0.5, 2.2, 0.15, M_PI - 0.15, 0);
        CGContextStrokePath(ctx);
        // Pink nose
        CGContextSetRGBFillColor(ctx, 0.96, 0.56, 0.62, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(hx + 0.5, hy + 1.4, 2.6, 2.0));

        // Crisp white whiskers on BOTH cheeks while sleeping!
        CGContextSetRGBStrokeColor(ctx, 1.0, 1.0, 1.0, 0.92);
        CGContextSetLineWidth(ctx, 0.65);
        CGContextSetLineCap(ctx, kCGLineCapRound);
        CGContextMoveToPoint(ctx, hx + 4.8, hy + 1.4); CGContextAddLineToPoint(ctx, hx + 12.2, hy - 0.1);
        CGContextMoveToPoint(ctx, hx + 5.0, hy + 2.5); CGContextAddLineToPoint(ctx, hx + 12.6, hy + 2.5);
        CGContextMoveToPoint(ctx, hx + 4.8, hy + 3.6); CGContextAddLineToPoint(ctx, hx + 11.8, hy + 5.0);
        CGContextMoveToPoint(ctx, hx - 3.2, hy + 1.4); CGContextAddLineToPoint(ctx, hx - 10.2, hy + 0.0);
        CGContextMoveToPoint(ctx, hx - 3.5, hy + 2.5); CGContextAddLineToPoint(ctx, hx - 10.8, hy + 2.5);
        CGContextMoveToPoint(ctx, hx - 3.2, hy + 3.6); CGContextAddLineToPoint(ctx, hx - 10.0, hy + 4.8);
        CGContextStrokePath(ctx);

        // Optional hat on sleeping head
        [self drawCatHat:settings.catHat atHeadX:hx headY:hy inContext:ctx];

        // Snow dusted gently on sleeping cat's back
        if (c.snowOnHead > 0.15) {
            CGContextSetRGBFillColor(ctx, 0.98, 0.99, 1.0, MIN(0.95, c.snowOnHead));
            CGContextFillEllipseInRect(ctx, CGRectMake(-10.0, -18.5 - breath, 16.0 * c.snowOnHead, 4.5));
        }

        CGContextRestoreGState(ctx);

        // Gently floating "z Z z" sleep particles above sleeping cat!
        const char *zs[3] = { "z", "Z", "z" };
        for (int k = 0; k < 3; k++) {
            CGFloat phase = fmod(c.animPhase * 0.22 + k * 0.33, 1.0);
            CGFloat zx = c.x + c.dir * (14.0 + k * 6.0) + sin(phase * 6.0 + k) * 4.5;
            CGFloat zy = c.y - 36.0 - phase * 30.0;
            CGFloat za = sin(phase * M_PI) * 0.85;
            NSDictionary *zAttrs = @{
                NSFontAttributeName: [NSFont systemFontOfSize:(9.0 + k * 1.8) weight:NSFontWeightBold],
                NSForegroundColorAttributeName: [NSColor colorWithCalibratedRed:0.86 green:0.93 blue:1.0 alpha:za]
            };
            [[NSString stringWithUTF8String:zs[k]] drawAtPoint:NSMakePoint(zx, zy) withAttributes:zAttrs];
        }
        return;
    }

    // === SPECIAL POSE 2: CARRIED BY SCRUFF (DANGLING PAWS!) ===
    if (c.state == CatStateCarried) {
        CGFloat swing = sin(c.animPhase * 2.2) * 0.16;
        CGContextRotateCTM(ctx, swing);

        // Swishing tail hanging down
        CGContextSetRGBStrokeColor(ctx, tailRGB[0], tailRGB[1], tailRGB[2], 1.0);
        CGContextSetLineWidth(ctx, 4.2);
        CGContextSetLineCap(ctx, kCGLineCapRound);
        CGContextMoveToPoint(ctx, -4.0, -6.0);
        CGContextAddQuadCurveToPoint(ctx, -14.0 + sin(c.tailPhase) * 4.0, 4.0, -6.0 + sin(c.tailPhase) * 6.0, 12.0);
        CGContextStrokePath(ctx);

        // Elongated vertical dangling body
        CGContextSetRGBFillColor(ctx, bodyRGB[0], bodyRGB[1], bodyRGB[2], 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(-9.0, -28.0, 18.0, 29.0));
        // Cream belly
        CGContextSetRGBFillColor(ctx, chestRGB[0], chestRGB[1], chestRGB[2], 0.92);
        CGContextFillEllipseInRect(ctx, CGRectMake(-5.0, -21.0, 11.0, 18.0));

        if (isBengal) {
            [self drawBengalRosetteAtX:-5.5 y:-18.0 rx:2.6 ry:2.2 inContext:ctx];
            [self drawBengalRosetteAtX:-4.5 y:-10.0 rx:2.8 ry:2.2 inContext:ctx];
            [self drawBengalRosetteAtX:4.5  y:-13.0 rx:2.2 ry:2.0 inContext:ctx];
        }

        // Dangling paws swinging gently!
        CGFloat pawSwing = sin(c.animPhase * 2.8) * 3.0;
        CGContextSetRGBFillColor(ctx, chestRGB[0], chestRGB[1], chestRGB[2], 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(-9.5 + pawSwing, -2.0, 6.0, 6.5));
        CGContextFillEllipseInRect(ctx, CGRectMake(3.5 - pawSwing, -2.0, 6.0, 6.5));
        CGContextFillEllipseInRect(ctx, CGRectMake(-10.5 - pawSwing * 0.5, -18.0, 6.0, 5.5));
        CGContextFillEllipseInRect(ctx, CGRectMake(5.5 + pawSwing * 0.5, -18.0, 6.0, 5.5));

        CGFloat headX = 1.0, headY = -32.0;
        [self drawCatScarf:settings.catScarf atHeadX:headX headY:headY wave:c.scarfWavePhase inContext:ctx];
        [self drawCatHeadForCat:c settings:settings atX:headX y:headY bodyRGB:bodyRGB chestRGB:chestRGB stripeRGB:stripeRGB eyeRGB:eyeRGB isBengal:isBengal hasStripes:hasStripes surprised:YES inContext:ctx];
        CGContextRestoreGState(ctx);
        return;
    }

    // === NORMAL & EXPRESSIVE POSES (Walking, Sitting, Stretching, Grooming, Pouncing, Shaking) ===
    BOOL isStretching = (c.state == CatStateStretching);
    BOOL isGrooming = (c.state == CatStateGrooming);
    BOOL isSittingPose = (c.state == CatStateSitting || isGrooming);

    // Animated tail (high curved arc during stretch!)
    CGFloat tailWag = sin(c.tailPhase) * (isStretching ? 3.5 : 6.5);
    CGContextSetRGBStrokeColor(ctx, tailRGB[0], tailRGB[1], tailRGB[2], 1.0);
    CGContextSetLineWidth(ctx, 4.5);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGPoint tStart = isStretching ? CGPointMake(-14, -18) : CGPointMake(-11, -12);
    CGPoint tEnd   = isStretching ? CGPointMake(-12 + tailWag * 0.4, -38) : CGPointMake(-15 + tailWag * 0.5, -31);
    CGContextMoveToPoint(ctx, tStart.x, tStart.y);
    CGContextAddCurveToPoint(ctx, tStart.x - 9, tStart.y - 4, tStart.x - 11, tEnd.y + 5, tEnd.x, tEnd.y);
    CGContextStrokePath(ctx);

    // Bengal / Tabby tail rings + dark tip!
    if (isBengal || hasStripes) {
        CGContextSetRGBStrokeColor(ctx, stripeRGB[0], stripeRGB[1], stripeRGB[2], 0.90);
        CGContextSetLineWidth(ctx, 2.3);
        for (int r = 1; r <= 3; r++) {
            CGFloat u = (CGFloat)r * 0.25;
            CGFloat rx = tStart.x + (tEnd.x - tStart.x) * u - 5.0 * sin(u * M_PI);
            CGFloat ry = tStart.y + (tEnd.y - tStart.y) * u;
            CGContextMoveToPoint(ctx, rx - 1.6, ry);
            CGContextAddLineToPoint(ctx, rx + 1.6, ry);
        }
        CGContextStrokePath(ctx);
        // Dark tail tip
        CGContextSetRGBFillColor(ctx, stripeRGB[0], stripeRGB[1], stripeRGB[2], 0.95);
        CGContextFillEllipseInRect(ctx, CGRectMake(tEnd.x - 2.3, tEnd.y - 2.3, 4.6, 4.6));
    }

    // Body silhouette
    CGContextSetRGBFillColor(ctx, bodyRGB[0], bodyRGB[1], bodyRGB[2], 1.0);
    if (isSittingPose) {
        CGContextFillEllipseInRect(ctx, CGRectMake(-12, -24, 22, 23));
    } else if (isStretching) {
        // Low front shoulders, cute raised rump!
        CGMutablePathRef st = CGPathCreateMutable();
        CGPathMoveToPoint(st, NULL, -16, -6);
        CGPathAddQuadCurveToPoint(st, NULL, -12, -24, -2, -19);
        CGPathAddQuadCurveToPoint(st, NULL, 7, -14, 15, -10);
        CGPathAddQuadCurveToPoint(st, NULL, 12, -4, -16, -6);
        CGPathCloseSubpath(st);
        CGContextAddPath(ctx, st);
        CGContextFillPath(ctx);
        CGPathRelease(st);
    } else {
        CGContextFillEllipseInRect(ctx, CGRectMake(-14, -21, 26, 16));
    }

    // Chest / belly patch
    CGContextSetRGBFillColor(ctx, chestRGB[0], chestRGB[1], chestRGB[2], 0.95);
    if (isStretching) {
        CGContextFillEllipseInRect(ctx, CGRectMake(4, -12, 8, 6));
    } else {
        CGContextFillEllipseInRect(ctx, CGRectMake(2, -17, 8, 10));
    }

    // Coat markings on body (Bengal rosettes or Tabby stripes!)
    if (isBengal) {
        if (isSittingPose) {
            [self drawBengalRosetteAtX:-6.0 y:-16.5 rx:3.0 ry:2.4 inContext:ctx];
            [self drawBengalRosetteAtX:-7.5 y:-9.5  rx:3.2 ry:2.5 inContext:ctx];
            [self drawBengalRosetteAtX:-1.0 y:-12.5 rx:2.7 ry:2.2 inContext:ctx];
            [self drawBengalRosetteAtX:-2.0 y:-6.5  rx:2.3 ry:1.9 inContext:ctx];
        } else {
            [self drawBengalRosetteAtX:-8.5 y:-14.5 rx:3.1 ry:2.4 inContext:ctx];
            [self drawBengalRosetteAtX:-1.5 y:-16.0 rx:3.0 ry:2.3 inContext:ctx];
            [self drawBengalRosetteAtX:-4.5 y:-10.0 rx:2.7 ry:2.1 inContext:ctx];
            [self drawBengalRosetteAtX:3.5  y:-13.5 rx:2.5 ry:2.0 inContext:ctx];
        }
    } else if (hasStripes) {
        CGContextSetRGBStrokeColor(ctx, stripeRGB[0], stripeRGB[1], stripeRGB[2], 0.72);
        CGContextSetLineWidth(ctx, 1.9);
        CGContextSetLineCap(ctx, kCGLineCapRound);
        for (int k = 0; k < 3; k++) {
            CGFloat sx = (isSittingPose ? -8.0 : -9.0) + k * 4.5;
            CGContextMoveToPoint(ctx, sx, isSittingPose ? -20.5 : -19.5);
            CGContextAddLineToPoint(ctx, sx - 1.5, isSittingPose ? -13.0 : -12.5);
        }
        CGContextStrokePath(ctx);
    }

    // Paws
    CGContextSetRGBFillColor(ctx, chestRGB[0], chestRGB[1], chestRGB[2], 1.0);
    if (c.state == CatStateWalking) {
        CGFloat stride = sin(c.walkPhase) * 4.5;
        CGContextFillEllipseInRect(ctx, CGRectMake(-11 - stride, -6, 6.5, 5.5));
        CGContextFillEllipseInRect(ctx, CGRectMake(-4 + stride, -6, 6.5, 5.5));
        CGContextFillEllipseInRect(ctx, CGRectMake(3 - stride, -6, 6.5, 5.5));
        CGContextFillEllipseInRect(ctx, CGRectMake(8 + stride, -6, 6.5, 5.5));
    } else if (isStretching) {
        // Hind legs anchored back, front paws stretched far forward!
        CGContextFillEllipseInRect(ctx, CGRectMake(-15, -6, 6.5, 5.5));
        CGContextFillEllipseInRect(ctx, CGRectMake(-9, -6, 6.5, 5.5));
        CGContextFillEllipseInRect(ctx, CGRectMake(14, -5.5, 8.5, 4.8));
        CGContextFillEllipseInRect(ctx, CGRectMake(19, -5.5, 7.5, 4.5));
    } else if (c.state == CatStatePouncing || c.state == CatStateJumpingToLedge) {
        CGContextFillEllipseInRect(ctx, CGRectMake(-14, -8, 6.5, 5.5));
        CGContextFillEllipseInRect(ctx, CGRectMake(9, -12, 6.5, 5.5));
    } else {
        CGContextFillEllipseInRect(ctx, CGRectMake(1, -5.5, 6.5, 5.0));
        CGContextFillEllipseInRect(ctx, CGRectMake(6, -5.5, 6.5, 5.0));
    }

    CGFloat headX = isSittingPose ? 4.0 : (isStretching ? 13.0 : 10.0);
    CGFloat headY = isSittingPose ? -29.0 : (isStretching ? -17.0 : -24.0);

    // Fluttering scarf
    [self drawCatScarf:settings.catScarf atHeadX:headX headY:headY wave:c.scarfWavePhase inContext:ctx];

    // Head, ears, live tracking eyes, whiskers, hat & snow-on-head!
    [self drawCatHeadForCat:c settings:settings atX:headX y:headY bodyRGB:bodyRGB chestRGB:chestRGB stripeRGB:stripeRGB eyeRGB:eyeRGB isBengal:isBengal hasStripes:hasStripes surprised:NO inContext:ctx];

    // Grooming paw animated up to cheek!
    if (isGrooming) {
        CGFloat lick = 0.5 + 0.5 * sin(c.animPhase * 2.2);
        CGFloat pawX = headX + 4.5;
        CGFloat pawY = headY + 4.5 - lick * 5.0;
        CGContextSetRGBFillColor(ctx, chestRGB[0], chestRGB[1], chestRGB[2], 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(pawX - 3.2, pawY - 2.6, 6.4, 5.2));
    }

    CGContextRestoreGState(ctx);

    // Cute speech/thought cloud bubble above cat's head (unflipped!)
    if (c.bubbleText.length > 0 && c.bubbleTimer > 0.0) {
        CGFloat alpha = MIN(1.0, c.bubbleTimer * 2.2);
        CGFloat bx = c.x + c.dir * 10.0;
        CGFloat by = c.y - 76.0;
        NSDictionary *attrs = @{
            NSFontAttributeName: [NSFont systemFontOfSize:11 weight:NSFontWeightSemibold],
            NSForegroundColorAttributeName: [NSColor colorWithCalibratedRed:0.14 green:0.16 blue:0.20 alpha:alpha]
        };
        NSSize sz = [c.bubbleText sizeWithAttributes:attrs];
        CGFloat pw = sz.width + 14.0;
        CGFloat ph = sz.height + 7.0;
        CGRect pillRect = CGRectMake(bx - pw * 0.5, by - ph * 0.5, pw, ph);

        NSBezierPath *cloud = [NSBezierPath bezierPathWithRoundedRect:pillRect xRadius:ph * 0.5 yRadius:ph * 0.5];
        [[NSColor colorWithCalibratedWhite:1.0 alpha:0.92 * alpha] setFill];
        [cloud fill];
        [[NSColor colorWithCalibratedRed:0.74 green:0.82 blue:0.90 alpha:0.75 * alpha] setStroke];
        cloud.lineWidth = 1.0;
        [cloud stroke];

        NSBezierPath *dot1 = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(bx - 3.0, CGRectGetMaxY(pillRect) + 2.0, 4.5, 4.5)];
        [[NSColor colorWithCalibratedWhite:1.0 alpha:0.90 * alpha] setFill];
        [dot1 fill];
        NSBezierPath *dot2 = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(bx - 1.5, CGRectGetMaxY(pillRect) + 7.5, 3.0, 3.0)];
        [dot2 fill];

        [c.bubbleText drawAtPoint:NSMakePoint(pillRect.origin.x + 7.0, pillRect.origin.y + 3.0) withAttributes:attrs];
    }
}

- (void)drawCatScarf:(CatScarf)scarf atHeadX:(CGFloat)headX headY:(CGFloat)headY wave:(CGFloat)wave inContext:(CGContextRef)ctx {
    if (scarf == CatScarfNone) return;
    if (scarf == CatScarfBlue) {
        CGContextSetRGBFillColor(ctx, 0.18, 0.54, 0.92, 1.0);
    } else if (scarf == CatScarfGreen) {
        CGContextSetRGBFillColor(ctx, 0.16, 0.68, 0.36, 1.0);
    } else {
        CGContextSetRGBFillColor(ctx, 0.88, 0.16, 0.22, 1.0);
    }
    CGContextFillRect(ctx, CGRectMake(headX - 8, headY + 6.5, 14, 3.8));
    // Fluttering scarf tail!
    CGFloat sway = sin(wave) * 3.0;
    CGMutablePathRef tail = CGPathCreateMutable();
    CGPathMoveToPoint(tail, NULL, headX - 6.0, headY + 9.8);
    CGPathAddLineToPoint(tail, NULL, headX - 2.0, headY + 9.8);
    CGPathAddLineToPoint(tail, NULL, headX - 2.5 - sway, headY + 17.0);
    CGPathAddLineToPoint(tail, NULL, headX - 6.5 - sway, headY + 16.5);
    CGPathCloseSubpath(tail);
    CGContextAddPath(ctx, tail);
    CGContextFillPath(ctx);
    CGPathRelease(tail);
}

- (void)drawCatHat:(CatHat)hat atHeadX:(CGFloat)headX headY:(CGFloat)headY inContext:(CGContextRef)ctx {
    if (hat == CatHatNone) return;
    if (hat == CatHatSanta) {
        // Drooping festive Santa cap
        CGMutablePathRef cap = CGPathCreateMutable();
        CGPathMoveToPoint(cap, NULL, headX - 7.5, headY - 7.5);
        CGPathAddQuadCurveToPoint(cap, NULL, headX - 1.0, headY - 21.0, headX + 7.0, headY - 7.5);
        CGPathCloseSubpath(cap);
        CGContextSetRGBFillColor(ctx, 0.88, 0.15, 0.18, 1.0);
        CGContextAddPath(ctx, cap);
        CGContextFillPath(ctx);
        CGPathRelease(cap);
        // Drooping tip to the left
        CGMutablePathRef tip = CGPathCreateMutable();
        CGPathMoveToPoint(tip, NULL, headX - 1.5, headY - 15.5);
        CGPathAddLineToPoint(tip, NULL, headX - 10.5, headY - 11.5);
        CGPathAddLineToPoint(tip, NULL, headX - 5.0, headY - 10.0);
        CGPathCloseSubpath(tip);
        CGContextAddPath(ctx, tip);
        CGContextFillPath(ctx);
        CGPathRelease(tip);
        // Fluffy white fur cuff & pom-pom
        CGContextSetRGBFillColor(ctx, 0.98, 0.99, 1.0, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(headX - 8.5, headY - 9.8, 16.5, 4.2));
        CGContextFillEllipseInRect(ctx, CGRectMake(headX - 13.0, headY - 13.5, 4.6, 4.6));
    } else if (hat == CatHatBeanie) {
        // Cozy knitted winter beanie (deep teal/blue with warm ribbed cuff + fluffy pom-pom)
        CGContextSetRGBFillColor(ctx, 0.18, 0.50, 0.72, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(headX - 8.0, headY - 16.5, 15.5, 11.5));
        CGContextSetRGBFillColor(ctx, 0.92, 0.34, 0.28, 1.0);
        CGContextFillRect(ctx, CGRectMake(headX - 8.2, headY - 10.5, 16.0, 3.6));
        CGContextSetRGBFillColor(ctx, 0.98, 0.96, 0.90, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(headX - 2.6, headY - 19.8, 5.2, 5.2));
    }
}

- (void)drawCatHeadForCat:(SnowCat *)c
                 settings:(SnowSettings *)settings
                      atX:(CGFloat)headX
                        y:(CGFloat)headY
                  bodyRGB:(const CGFloat *)bodyRGB
                 chestRGB:(const CGFloat *)chestRGB
                stripeRGB:(const CGFloat *)stripeRGB
                   eyeRGB:(const CGFloat *)eyeRGB
                 isBengal:(BOOL)isBengal
               hasStripes:(BOOL)hasStripes
                surprised:(BOOL)surprised
                inContext:(CGContextRef)ctx {
    // Head base
    CGContextSetRGBFillColor(ctx, bodyRGB[0], bodyRGB[1], bodyRGB[2], 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(headX - 9.5, headY - 9.0, 19.0, 17.5));

    // Tuxedo / Bengal cute light muzzle area
    if (settings.catCoat == CatCoatTuxedo || isBengal) {
        CGContextSetRGBFillColor(ctx, chestRGB[0], chestRGB[1], chestRGB[2], isBengal ? 0.65 : 0.92);
        CGContextFillEllipseInRect(ctx, CGRectMake(headX - 3.5, headY + 0.5, 9.5, 6.2));
    }

    // Ears (left ear twitches subtly!)
    CGFloat twitchOffset = c.earTwitch * 2.2;
    CGContextSetRGBFillColor(ctx, bodyRGB[0], bodyRGB[1], bodyRGB[2], 1.0);
    CGMutablePathRef leftEar = CGPathCreateMutable();
    CGPathMoveToPoint(leftEar, NULL, headX - 7.5, headY - 4.0);
    CGPathAddLineToPoint(leftEar, NULL, headX - 9.0 - twitchOffset, headY - 14.0 + twitchOffset * 0.6);
    CGPathAddLineToPoint(leftEar, NULL, headX - 1.5, headY - 7.5);
    CGPathCloseSubpath(leftEar);
    CGContextAddPath(ctx, leftEar);
    CGContextFillPath(ctx);
    CGPathRelease(leftEar);

    CGMutablePathRef rightEar = CGPathCreateMutable();
    CGPathMoveToPoint(rightEar, NULL, headX + 1.5, headY - 7.5);
    CGPathAddLineToPoint(rightEar, NULL, headX + 7.5, headY - 14.0);
    CGPathAddLineToPoint(rightEar, NULL, headX + 8.5, headY - 4.0);
    CGPathCloseSubpath(rightEar);
    CGContextAddPath(ctx, rightEar);
    CGContextFillPath(ctx);
    CGPathRelease(rightEar);

    // Pink inner ears
    CGContextSetRGBFillColor(ctx, 0.98, 0.72, 0.76, 0.9);
    CGContextFillEllipseInRect(ctx, CGRectMake(headX - 7.2 - twitchOffset * 0.5, headY - 11.2 + twitchOffset * 0.3, 3.2, 4.0));
    CGContextFillEllipseInRect(ctx, CGRectMake(headX + 3.8, headY - 11.2, 3.2, 4.0));

    // Bengal / Tabby signature forehead "M" markings & cheek stripes
    if (isBengal || hasStripes) {
        CGContextSetRGBStrokeColor(ctx, stripeRGB[0], stripeRGB[1], stripeRGB[2], 0.85);
        CGContextSetLineWidth(ctx, 1.15);
        CGContextSetLineCap(ctx, kCGLineCapRound);
        CGContextMoveToPoint(ctx, headX - 2.2, headY - 7.2);
        CGContextAddLineToPoint(ctx, headX - 1.8, headY - 4.5);
        CGContextMoveToPoint(ctx, headX + 0.5, headY - 7.6);
        CGContextAddLineToPoint(ctx, headX + 0.5, headY - 4.4);
        CGContextMoveToPoint(ctx, headX + 3.2, headY - 7.2);
        CGContextAddLineToPoint(ctx, headX + 2.8, headY - 4.5);
        CGContextStrokePath(ctx);
    }

    // Optional winter hat
    [self drawCatHat:settings.catHat atHeadX:headX headY:headY inContext:ctx];

    // Snow settling softly on top of the cat's head/hat!
    if (c.snowOnHead > 0.14) {
        CGFloat snowW = 4.0 + c.snowOnHead * 8.5;
        CGFloat snowH = 2.0 + c.snowOnHead * 2.8;
        CGFloat snowY = (settings.catHat != CatHatNone) ? (headY - 16.5) : (headY - 10.5);
        CGContextSetRGBFillColor(ctx, 0.98, 0.99, 1.0, MIN(0.96, c.snowOnHead + 0.15));
        CGContextFillEllipseInRect(ctx, CGRectMake(headX - snowW * 0.5, snowY, snowW, snowH));
    }

    // Eyes: happy ^_^ squint when petted, closed blink, or vivid iris + live cursor-tracking pupils!
    if (c.happyTimer > 0.0 && !surprised) {
        // Happy squinting arcs (^ ^)
        CGContextSetRGBStrokeColor(ctx, 0.14, 0.12, 0.10, 1.0);
        CGContextSetLineWidth(ctx, 1.6);
        CGContextSetLineCap(ctx, kCGLineCapRound);
        CGContextAddArc(ctx, headX - 2.2, headY + 0.2, 2.3, M_PI + 0.25, 2.0 * M_PI - 0.25, 0);
        CGContextStrokePath(ctx);
        CGContextAddArc(ctx, headX + 4.4, headY + 0.2, 2.3, M_PI + 0.25, 2.0 * M_PI - 0.25, 0);
        CGContextStrokePath(ctx);
        // Cute rosy blush cheeks!
        CGContextSetRGBFillColor(ctx, 1.0, 0.48, 0.56, 0.52);
        CGContextFillEllipseInRect(ctx, CGRectMake(headX - 6.8, headY + 1.4, 4.0, 2.6));
        CGContextFillEllipseInRect(ctx, CGRectMake(headX + 5.0, headY + 1.4, 4.0, 2.6));
    } else if (c.isBlinking && !surprised) {
        CGContextSetRGBStrokeColor(ctx, 0.14, 0.12, 0.10, 1.0);
        CGContextSetLineWidth(ctx, 1.5);
        CGContextMoveToPoint(ctx, headX - 4.0, headY - 1.0);
        CGContextAddLineToPoint(ctx, headX - 0.8, headY - 1.0);
        CGContextMoveToPoint(ctx, headX + 3.0, headY - 1.0);
        CGContextAddLineToPoint(ctx, headX + 6.2, headY - 1.0);
        CGContextStrokePath(ctx);
    } else {
        CGFloat eyeW = surprised ? 4.4 : 3.8;
        CGFloat eyeH = surprised ? 4.6 : 4.0;
        // Colored iris (emerald green for Bengal!)
        CGContextSetRGBFillColor(ctx, eyeRGB[0], eyeRGB[1], eyeRGB[2], 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(headX - 4.0, headY - 2.9, eyeW, eyeH));
        CGContextFillEllipseInRect(ctx, CGRectMake(headX + 2.8, headY - 2.9, eyeW, eyeH));
        // Dark pupil tracking cursor!
        CGFloat px = surprised ? 0.0 : c.eyeLookX * 0.55;
        CGFloat py = surprised ? 0.0 : c.eyeLookY * 0.55;
        CGFloat pW = surprised ? 2.4 : 2.0;
        CGFloat pH = surprised ? 2.6 : 2.5;
        CGContextSetRGBFillColor(ctx, 0.08, 0.09, 0.10, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(headX - 4.0 + (eyeW - pW) * 0.5 + px, headY - 2.9 + (eyeH - pH) * 0.5 + py, pW, pH));
        CGContextFillEllipseInRect(ctx, CGRectMake(headX + 2.8 + (eyeW - pW) * 0.5 + px, headY - 2.9 + (eyeH - pH) * 0.5 + py, pW, pH));
        // Crisp white specular glint
        CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, 0.95);
        CGContextFillEllipseInRect(ctx, CGRectMake(headX - 3.0 + px * 0.4, headY - 2.3 + py * 0.4, 1.2, 1.2));
        CGContextFillEllipseInRect(ctx, CGRectMake(headX + 3.8 + px * 0.4, headY - 2.3 + py * 0.4, 1.2, 1.2));
    }

    // Nose
    CGContextSetRGBFillColor(ctx, isBengal ? 0.82 : 0.96, isBengal ? 0.54 : 0.56, isBengal ? 0.58 : 0.62, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(headX + 0.4, headY + 0.8, 2.8, 2.2));

    // Crisp white cat whiskers on BOTH cheeks (3 per side)
    CGContextSetRGBStrokeColor(ctx, 1.0, 1.0, 1.0, 0.92);
    CGContextSetLineWidth(ctx, 0.65);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    // Front (right) cheek whiskers
    CGContextMoveToPoint(ctx, headX + 5.2, headY + 1.0);
    CGContextAddLineToPoint(ctx, headX + 13.5, headY - 0.8);
    CGContextMoveToPoint(ctx, headX + 5.5, headY + 2.3);
    CGContextAddLineToPoint(ctx, headX + 14.0, headY + 2.3);
    CGContextMoveToPoint(ctx, headX + 5.2, headY + 3.6);
    CGContextAddLineToPoint(ctx, headX + 13.2, headY + 5.2);
    // Back (left) cheek whiskers
    CGContextMoveToPoint(ctx, headX - 3.6, headY + 1.0);
    CGContextAddLineToPoint(ctx, headX - 11.2, headY - 0.6);
    CGContextMoveToPoint(ctx, headX - 3.9, headY + 2.3);
    CGContextAddLineToPoint(ctx, headX - 11.8, headY + 2.3);
    CGContextMoveToPoint(ctx, headX - 3.6, headY + 3.6);
    CGContextAddLineToPoint(ctx, headX - 11.0, headY + 5.0);
    CGContextStrokePath(ctx);

    // Caught fish proudly held in the cat's mouth!
    if (c.fishCarryTimer > 0.0) {
        CGContextSaveGState(ctx);
        CGFloat wag = sin(c.walkPhase * 1.4 + c.animPhase * 1.2) * 0.18;
        CGContextTranslateCTM(ctx, headX + 6.2, headY + 3.6);
        CGContextRotateCTM(ctx, 0.14 + wag);

        // Silver-blue fish body
        CGContextSetRGBFillColor(ctx, 0.56, 0.80, 0.96, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(-2.0, -3.0, 11.5, 6.0));
        // Lighter belly highlight
        CGContextSetRGBFillColor(ctx, 0.84, 0.94, 1.0, 0.85);
        CGContextFillEllipseInRect(ctx, CGRectMake(-0.5, 0.0, 8.0, 2.2));
        // Forked tail fin sticking out!
        CGMutablePathRef fin = CGPathCreateMutable();
        CGPathMoveToPoint(fin, NULL, 8.8, 0.0);
        CGPathAddLineToPoint(fin, NULL, 13.5, -3.6);
        CGPathAddLineToPoint(fin, NULL, 12.2, 0.0);
        CGPathAddLineToPoint(fin, NULL, 13.5, 3.6);
        CGPathCloseSubpath(fin);
        CGContextSetRGBFillColor(ctx, 0.36, 0.64, 0.88, 1.0);
        CGContextAddPath(ctx, fin);
        CGContextFillPath(ctx);
        CGPathRelease(fin);
        // Tiny fish eye
        CGContextSetRGBFillColor(ctx, 0.10, 0.14, 0.20, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(0.2, -1.5, 1.5, 1.5));

        CGContextRestoreGState(ctx);
    }
}

#pragma mark - Santa's Sleigh & Reindeer (Dock Snow Sweeper)

- (void)drawReindeerAtX:(CGFloat)rx y:(CGFloat)ry gallop:(CGFloat)phase rudolph:(BOOL)isRudolph inContext:(CGContextRef)ctx {
    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx, rx, ry + sin(phase) * 2.5);

    CGFloat legSwing = sin(phase) * 6.5;

    // Legs (galloping stride)
    CGContextSetRGBStrokeColor(ctx, 0.44, 0.27, 0.14, 1.0);
    CGContextSetLineWidth(ctx, 2.2);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    // Back legs
    CGContextMoveToPoint(ctx, -7.0, 3.0); CGContextAddLineToPoint(ctx, -11.0 - legSwing, 12.5);
    CGContextMoveToPoint(ctx, -4.5, 3.5); CGContextAddLineToPoint(ctx, -6.5 + legSwing * 0.6, 12.5);
    // Front legs
    CGContextMoveToPoint(ctx, 6.0, 3.0);  CGContextAddLineToPoint(ctx, 11.0 + legSwing, 11.5);
    CGContextMoveToPoint(ctx, 4.0, 3.5);  CGContextAddLineToPoint(ctx, 7.5 - legSwing * 0.6, 12.0);
    CGContextStrokePath(ctx);

    // Warm brown reindeer body
    CGContextSetRGBFillColor(ctx, 0.56, 0.36, 0.19, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(-11.0, -5.0, 21.0, 10.5));
    // Soft cream belly & fluffy tail
    CGContextSetRGBFillColor(ctx, 0.88, 0.80, 0.68, 0.92);
    CGContextFillEllipseInRect(ctx, CGRectMake(-6.0, 1.0, 11.0, 4.2));
    CGContextFillEllipseInRect(ctx, CGRectMake(-13.5, -4.5, 4.5, 3.5));

    // Neck & head
    CGContextSetRGBFillColor(ctx, 0.56, 0.36, 0.19, 1.0);
    CGMutablePathRef neck = CGPathCreateMutable();
    CGPathMoveToPoint(neck, NULL, 5.0, -2.0);
    CGPathAddLineToPoint(neck, NULL, 10.5, -11.5);
    CGPathAddLineToPoint(neck, NULL, 15.0, -9.5);
    CGPathAddLineToPoint(neck, NULL, 9.5, 1.0);
    CGPathCloseSubpath(neck);
    CGContextAddPath(ctx, neck); CGContextFillPath(ctx); CGPathRelease(neck);
    CGContextFillEllipseInRect(ctx, CGRectMake(9.5, -14.5, 10.5, 7.2));

    // Festive red & gold harness collar
    CGContextSetRGBStrokeColor(ctx, 0.88, 0.16, 0.18, 1.0);
    CGContextSetLineWidth(ctx, 2.2);
    CGContextMoveToPoint(ctx, 6.5, -5.5);
    CGContextAddLineToPoint(ctx, 9.5, 1.5);
    CGContextStrokePath(ctx);
    CGContextSetRGBFillColor(ctx, 1.0, 0.84, 0.24, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(7.8, -1.2, 2.8, 2.8));

    // Branching antlers
    CGContextSetRGBStrokeColor(ctx, 0.36, 0.22, 0.12, 1.0);
    CGContextSetLineWidth(ctx, 1.3);
    CGContextMoveToPoint(ctx, 12.0, -13.5); CGContextAddLineToPoint(ctx, 10.0, -21.0);
    CGContextMoveToPoint(ctx, 11.0, -17.5); CGContextAddLineToPoint(ctx, 14.5, -20.0);
    CGContextMoveToPoint(ctx, 10.6, -19.0); CGContextAddLineToPoint(ctx, 7.5, -20.5);
    CGContextStrokePath(ctx);

    // Eye
    CGContextSetRGBFillColor(ctx, 0.10, 0.08, 0.08, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(14.0, -12.6, 1.8, 1.8));

    // Nose (Rudolph glows bright festive red!)
    if (isRudolph) {
        CGContextSetRGBFillColor(ctx, 1.0, 0.20, 0.18, 0.38);
        CGContextFillEllipseInRect(ctx, CGRectMake(16.0, -14.8, 9.0, 9.0));
        CGContextSetRGBFillColor(ctx, 1.0, 0.22, 0.20, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(18.5, -12.3, 4.0, 4.0));
    } else {
        CGContextSetRGBFillColor(ctx, 0.16, 0.10, 0.08, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(18.8, -11.8, 2.6, 2.4));
    }

    CGContextRestoreGState(ctx);
}

- (void)drawSantaSleigh:(SnowHelicopter *)h inContext:(CGContextRef)ctx {
    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx, h.x, h.y);

    // 1. Realistic swirling winter breeze: soft frost-mist plumes + curling wind ribbons + ice-dust motes!
    if (h.downwashStrength > 0.05) {
        CGFloat a = h.downwashStrength;
        CGFloat t = h.rotorPhase * 0.22;

        // (a) Soft billowing frost-mist clouds sweeping back & down under the sleigh and reindeer
        for (int m = 0; m < 6; m++) {
            CGFloat phase = fmod(t * 1.4 + m * 0.63, 1.0);
            CGFloat mx = (38.0 - phase * 95.0) * h.dir + sin(t * 2.5 + m * 1.7) * 6.0;
            CGFloat my = 12.0 + phase * 52.0;
            CGFloat rx = 14.0 + phase * 22.0;
            CGFloat ry = 5.5 + phase * 7.5;
            CGFloat ma = sin(phase * M_PI) * 0.16 * a;
            CGContextSetRGBFillColor(ctx, 0.90, 0.96, 1.0, ma);
            CGContextFillEllipseInRect(ctx, CGRectMake(mx - rx, my - ry, rx * 2.0, ry * 2.0));
        }

        // (b) Flowing S-curved wind ribbons with airy curled eddy tips
        CGContextSetLineCap(ctx, kCGLineCapRound);
        for (int w = 0; w < 4; w++) {
            CGFloat phase = fmod(t * 1.15 + w * 0.27, 1.0);
            CGFloat wa = sin(phase * M_PI) * 0.42 * a;
            CGFloat sx = (48.0 - w * 18.0 - phase * 28.0) * h.dir;
            CGFloat sy = 14.0 + w * 8.0 + phase * 18.0;
            CGFloat ex = sx - (44.0 + w * 6.0) * h.dir;
            CGFloat ey = sy + 24.0 + sin(t * 2.0 + w) * 6.0;
            CGFloat c1x = sx - 16.0 * h.dir;
            CGFloat c1y = sy + 18.0 + cos(t * 2.4 + w) * 5.0;
            CGFloat c2x = ex + 18.0 * h.dir;
            CGFloat c2y = ey - 10.0 + sin(t * 2.1 + w * 1.3) * 5.0;

            CGContextSetRGBStrokeColor(ctx, 0.90, 0.97, 1.0, wa);
            CGContextSetLineWidth(ctx, 1.45 - w * 0.12);
            CGContextMoveToPoint(ctx, sx, sy);
            CGContextAddCurveToPoint(ctx, c1x, c1y, c2x, c2y, ex, ey);
            // Tiny airy eddy curl at the tail of the gust
            CGContextAddQuadCurveToPoint(ctx, ex - 9.0 * h.dir, ey + 2.0, ex - 5.0 * h.dir, ey - 6.0);
            CGContextStrokePath(ctx);
        }

        // (c) Swirling snow-dust motes dancing inside the gust
        for (int d = 0; d < 10; d++) {
            CGFloat phase = fmod(t * 1.8 + d * 0.37, 1.0);
            CGFloat dx = (54.0 - phase * 118.0) * h.dir + sin(t * 3.5 + d * 2.1) * 9.0;
            CGFloat dy = 14.0 + phase * 58.0 + cos(t * 2.8 + d) * 4.0;
            CGFloat da = sin(phase * M_PI) * 0.72 * a;
            CGFloat dr = (d % 3 == 0) ? 2.1 : 1.3;
            CGContextSetRGBFillColor(ctx, 0.96, 0.99, 1.0, da);
            CGContextFillEllipseInRect(ctx, CGRectMake(dx - dr, dy - dr, dr * 2.0, dr * 2.0));
        }
    }

    // Flip horizontally if flying left, subtle festive bobbing tilt
    CGContextScaleCTM(ctx, h.dir, 1.0);
    CGContextRotateCTM(ctx, sin(h.bobPhase) * 0.05);

    // Sparkling golden stardust trail behind the sleigh
    for (int s = 0; s < 7; s++) {
        CGFloat tx = -42.0 - s * 10.5;
        CGFloat ty = 2.0 + sin(h.bobPhase * 1.8 + s * 1.1) * 7.5;
        CGFloat sa = MAX(0.0, 0.85 - s * 0.11);
        CGFloat sr = (s % 2 == 0) ? 2.4 : 1.7;
        CGContextSetRGBFillColor(ctx, 1.0, 0.88, 0.36, sa);
        CGContextFillEllipseInRect(ctx, CGRectMake(tx - sr, ty - sr, sr * 2.0, sr * 2.0));
    }

    // 2. Golden sleigh runners with classic curled front tip
    CGContextSetRGBStrokeColor(ctx, 0.96, 0.78, 0.24, 1.0);
    CGContextSetLineWidth(ctx, 2.6);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextMoveToPoint(ctx, -40.0, 14.0);
    CGContextAddLineToPoint(ctx, 4.0, 14.0);
    CGContextAddQuadCurveToPoint(ctx, 14.0, 14.0, 15.0, 5.0);
    CGContextMoveToPoint(ctx, -30.0, 6.0); CGContextAddLineToPoint(ctx, -30.0, 14.0);
    CGContextMoveToPoint(ctx, -8.0, 6.0);  CGContextAddLineToPoint(ctx, -8.0, 14.0);
    CGContextStrokePath(ctx);

    // 3. Overflowing gift sack in the back of the sleigh
    CGContextSetRGBFillColor(ctx, 0.58, 0.36, 0.18, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(-38.0, -15.0, 19.0, 18.0));
    // Peeking colorful wrapped gifts!
    CGContextSetRGBFillColor(ctx, 0.24, 0.78, 0.48, 1.0);
    CGContextFillRect(ctx, CGRectMake(-35.0, -18.5, 7.0, 6.5));
    CGContextSetRGBFillColor(ctx, 1.0, 0.84, 0.26, 1.0);
    CGContextFillRect(ctx, CGRectMake(-32.2, -18.5, 1.5, 6.5));
    CGContextSetRGBFillColor(ctx, 0.34, 0.68, 1.0, 1.0);
    CGContextFillRect(ctx, CGRectMake(-27.0, -17.0, 6.5, 6.0));

    // 4. Santa Claus sitting in the sleigh!
    // Red coat torso
    CGContextSetRGBFillColor(ctx, 0.88, 0.14, 0.16, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(-19.0, -14.0, 16.0, 17.0));
    // Santa's rosy face
    CGContextSetRGBFillColor(ctx, 1.0, 0.84, 0.74, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(-14.5, -23.0, 10.5, 10.5));
    // Fluffy white beard
    CGContextSetRGBFillColor(ctx, 0.98, 0.99, 1.0, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(-13.0, -16.5, 10.5, 8.5));
    // Eye
    CGContextSetRGBFillColor(ctx, 0.12, 0.12, 0.14, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(-7.5, -19.8, 1.8, 1.8));
    // Red Santa hat with white fur brim & pom-pom
    CGMutablePathRef hat = CGPathCreateMutable();
    CGPathMoveToPoint(hat, NULL, -15.5, -21.5);
    CGPathAddLineToPoint(hat, NULL, -4.5, -21.5);
    CGPathAddLineToPoint(hat, NULL, -16.5, -30.5);
    CGPathCloseSubpath(hat);
    CGContextSetRGBFillColor(ctx, 0.90, 0.14, 0.16, 1.0);
    CGContextAddPath(ctx, hat); CGContextFillPath(ctx); CGPathRelease(hat);
    CGContextSetRGBFillColor(ctx, 0.98, 0.99, 1.0, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(-16.0, -23.0, 12.0, 3.6));
    CGContextFillEllipseInRect(ctx, CGRectMake(-19.0, -32.2, 4.5, 4.5));
    // Waving red arm holding reins!
    CGFloat wave = sin(h.bobPhase * 2.2) * 3.5;
    CGContextSetRGBStrokeColor(ctx, 0.90, 0.14, 0.16, 1.0);
    CGContextSetLineWidth(ctx, 3.4);
    CGContextMoveToPoint(ctx, -7.0, -9.0);
    CGContextAddLineToPoint(ctx, 2.0, -13.0 + wave);
    CGContextStrokePath(ctx);
    CGContextSetRGBFillColor(ctx, 0.98, 0.99, 1.0, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(0.5, -15.2 + wave, 4.2, 4.2));

    // 5. Ornate crimson sleigh body with golden trim
    CGMutablePathRef sleigh = CGPathCreateMutable();
    CGPathMoveToPoint(sleigh, NULL, -39.0, -6.0);
    CGPathAddLineToPoint(sleigh, NULL, -34.0, 9.0);
    CGPathAddLineToPoint(sleigh, NULL, 7.0, 9.0);
    CGPathAddQuadCurveToPoint(sleigh, NULL, 15.0, 5.0, 11.0, -6.0);
    CGPathAddLineToPoint(sleigh, NULL, 1.0, -2.0);
    CGPathAddLineToPoint(sleigh, NULL, -22.0, -2.0);
    CGPathAddQuadCurveToPoint(sleigh, NULL, -33.0, -11.0, -39.0, -6.0);
    CGPathCloseSubpath(sleigh);
    CGContextSetRGBFillColor(ctx, 0.82, 0.12, 0.16, 1.0);
    CGContextAddPath(ctx, sleigh);
    CGContextFillPath(ctx);
    CGContextSetRGBStrokeColor(ctx, 1.0, 0.82, 0.28, 0.95);
    CGContextSetLineWidth(ctx, 1.6);
    CGContextAddPath(ctx, sleigh);
    CGContextStrokePath(ctx);
    CGPathRelease(sleigh);

    // 5.5. Twinkling Christmas fairy-light garland draped along Santa's sleigh!
    CGContextSetRGBStrokeColor(ctx, 0.16, 0.32, 0.18, 0.90);
    CGContextSetLineWidth(ctx, 1.4);
    CGContextMoveToPoint(ctx, -37.0, -4.0);
    CGContextAddQuadCurveToPoint(ctx, -14.0, 7.5, 9.0, -3.0);
    CGContextStrokePath(ctx);
    static const CGFloat sleighBulbs[6][3] = {
        {1.0, 0.32, 0.32}, {1.0, 0.86, 0.24}, {0.32, 0.94, 0.56},
        {0.38, 0.82, 1.0}, {1.0, 0.50, 0.84}, {1.0, 0.84, 0.28}
    };
    for (int b = 0; b < 6; b++) {
        CGFloat u = ((CGFloat)b + 0.5) / 6.0;
        CGFloat inv = 1.0 - u;
        CGFloat bx = inv * inv * (-37.0) + 2.0 * inv * u * (-14.0) + u * u * 9.0;
        CGFloat by = inv * inv * (-4.0)  + 2.0 * inv * u * (7.5)   + u * u * (-3.0) + 1.5;
        CGFloat pulse = 0.55 + 0.45 * sin(h.beaconPhase * 0.9 + b * 1.3);
        const CGFloat *c = sleighBulbs[b];
        CGContextSetRGBFillColor(ctx, c[0], c[1], c[2], 0.36 * pulse);
        CGContextFillEllipseInRect(ctx, CGRectMake(bx - 4.4, by - 4.4, 8.8, 8.8));
        CGContextSetRGBFillColor(ctx, c[0], c[1], c[2], 0.98);
        CGContextFillEllipseInRect(ctx, CGRectMake(bx - 1.9, by - 1.9, 3.8, 3.8));
    }

    // 6. Golden reins connecting Santa to the full 4-reindeer team!
    CGContextSetRGBStrokeColor(ctx, 1.0, 0.84, 0.30, 0.82);
    CGContextSetLineWidth(ctx, 1.15);
    // Upper rein line (far pair)
    CGContextMoveToPoint(ctx, 2.0, -12.5 + wave);
    CGContextAddQuadCurveToPoint(ctx, 22.0, -7.0, 42.0, -9.0);
    CGContextAddQuadCurveToPoint(ctx, 70.0, -6.0, 96.0, -11.0);
    // Lower rein line (near pair + Rudolph)
    CGContextMoveToPoint(ctx, 2.0, -11.5 + wave);
    CGContextAddQuadCurveToPoint(ctx, 26.0, -1.0, 52.0, -2.0);
    CGContextAddQuadCurveToPoint(ctx, 84.0, 1.0, 114.0, -4.0);
    CGContextStrokePath(ctx);

    // 7. Team of 4 galloping reindeer in staggered 2x2 formation (Lead = Rudolph with glowing red nose!)
    CGFloat gallop = h.rotorPhase * 0.34;
    [self drawReindeerAtX:40.0  y:-6.5 gallop:(gallop + 0.5) rudolph:NO  inContext:ctx];
    [self drawReindeerAtX:54.0  y:1.5  gallop:gallop         rudolph:NO  inContext:ctx];
    [self drawReindeerAtX:96.0  y:-8.5 gallop:(gallop + 1.8) rudolph:NO  inContext:ctx];
    [self drawReindeerAtX:114.0 y:-1.0 gallop:(gallop + 1.1) rudolph:YES inContext:ctx];

    CGContextRestoreGState(ctx);
}

#pragma mark - Snowplow Truck

- (void)drawSnowPlow:(SnowPlow *)p inContext:(CGContextRef)ctx {
    CGContextSaveGState(ctx);

    CGContextTranslateCTM(ctx, p.x, p.baseY);
    CGContextScaleCTM(ctx, p.dir * 1.32, 1.32); // Bigger, bolder snowplow truck!

    // Chrome exhaust stack behind cab
    CGContextSetRGBFillColor(ctx, 0.76, 0.80, 0.85, 1.0);
    CGContextFillRect(ctx, CGRectMake(-2.5, -28.5, 2.6, 12.0));
    CGContextFillRect(ctx, CGRectMake(-4.0, -29.5, 3.5, 2.0));

    // Truck salt-spreader dump bed (with angled front & ribs)
    CGMutablePathRef bed = CGPathCreateMutable();
    CGPathMoveToPoint(bed, NULL, -26, -21);
    CGPathAddLineToPoint(bed, NULL, -2, -21);
    CGPathAddLineToPoint(bed, NULL, -2, -9);
    CGPathAddLineToPoint(bed, NULL, -25, -9);
    CGPathCloseSubpath(bed);
    CGContextSetRGBFillColor(ctx, 0.92, 0.58, 0.06, 1.0);
    CGContextAddPath(ctx, bed);
    CGContextFillPath(ctx);
    CGPathRelease(bed);

    // Vertical structural ribs on dump bed
    CGContextSetRGBFillColor(ctx, 0.78, 0.46, 0.04, 0.85);
    CGContextFillRect(ctx, CGRectMake(-21, -20.5, 2.0, 11.0));
    CGContextFillRect(ctx, CGRectMake(-14, -20.5, 2.0, 11.0));
    CGContextFillRect(ctx, CGRectMake(-7, -20.5, 2.0, 11.0));

    // Hazard safety stripe bar along lower bed
    CGContextSetRGBFillColor(ctx, 0.14, 0.15, 0.17, 0.92);
    CGContextFillRect(ctx, CGRectMake(-25, -12.5, 22.5, 3.0));
    CGContextSetRGBFillColor(ctx, 1.0, 0.82, 0.10, 0.95);
    for (int s = 0; s < 4; s++) {
        CGContextFillRect(ctx, CGRectMake(-23.5 + s * 5.5, -12.5, 2.8, 3.0));
    }

    // Rear red taillight
    CGContextSetRGBFillColor(ctx, 0.95, 0.16, 0.18, 1.0);
    CGContextFillRect(ctx, CGRectMake(-26.8, -14.0, 1.8, 4.0));

    // Rounded truck cabin + engine hood
    CGContextSetRGBFillColor(ctx, 0.98, 0.72, 0.10, 1.0);
    CGContextFillRect(ctx, CGRectMake(0, -25, 14, 16));
    CGContextFillRect(ctx, CGRectMake(13, -17, 7.5, 8)); // engine hood
    // Cab roof cap
    CGContextSetRGBFillColor(ctx, 0.92, 0.64, 0.06, 1.0);
    CGContextFillRect(ctx, CGRectMake(0.5, -26.2, 13, 2.0));

    // Front dark grille & bright headlight
    CGContextSetRGBFillColor(ctx, 0.22, 0.24, 0.28, 1.0);
    CGContextFillRect(ctx, CGRectMake(19.2, -16.0, 1.8, 6.0));
    CGContextSetRGBFillColor(ctx, 1.0, 0.96, 0.74, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(18.5, -13.2, 3.0, 3.0));

    // Tinted windshield + side window + glass glint
    CGContextSetRGBFillColor(ctx, 0.62, 0.84, 0.96, 0.96);
    CGContextFillRect(ctx, CGRectMake(3.0, -23.0, 9.5, 7.5));
    CGContextSetRGBStrokeColor(ctx, 1.0, 1.0, 1.0, 0.65);
    CGContextSetLineWidth(ctx, 1.1);
    CGContextMoveToPoint(ctx, 5.0, -22.0);
    CGContextAddLineToPoint(ctx, 8.5, -16.5);
    CGContextStrokePath(ctx);

    // Side door line & chrome handle
    CGContextSetRGBStrokeColor(ctx, 0.74, 0.48, 0.05, 0.7);
    CGContextSetLineWidth(ctx, 0.8);
    CGContextStrokeRect(ctx, CGRectMake(2.0, -23.8, 11.2, 14.0));
    CGContextSetRGBFillColor(ctx, 0.20, 0.22, 0.25, 1.0);
    CGContextFillRect(ctx, CGRectMake(3.5, -14.2, 3.2, 1.2));

    // Flashing dual-glow amber warning beacon on roof
    CGFloat flash = 0.5 + 0.5 * sin(p.beaconPhase);
    CGContextSetRGBFillColor(ctx, 1.0, 0.55, 0.05, 0.36 * flash);
    CGContextFillEllipseInRect(ctx, CGRectMake(0.0, -37.0, 15, 15));
    CGContextSetRGBFillColor(ctx, 0.22, 0.24, 0.26, 1.0);
    CGContextFillRect(ctx, CGRectMake(4.8, -27.2, 5.4, 1.4));
    CGContextSetRGBFillColor(ctx, 1.0, 0.68, 0.06, 0.82 + 0.18 * flash);
    CGContextFillEllipseInRect(ctx, CGRectMake(5.2, -31.2, 4.6, 4.6));

    // Heavy steel chassis & hydraulic push-arms to the plow blade (scales 1.0x .. 2.0x with snow depth)
    CGFloat bs = MAX(1.0, MIN(2.0, p.bladeScale > 0.1 ? p.bladeScale : 1.0));
    CGContextSetRGBFillColor(ctx, 0.18, 0.20, 0.24, 1.0);
    CGContextFillRect(ctx, CGRectMake(-25, -9.2, 46, 3.6));
    CGContextSetRGBStrokeColor(ctx, 0.30, 0.33, 0.38, 1.0);
    CGContextSetLineWidth(ctx, 2.2);
    CGContextMoveToPoint(ctx, 18, -7.5);
    CGContextAddLineToPoint(ctx, 24.0 + 0.5 * bs, -1.5 - 8.0 * bs);
    CGContextMoveToPoint(ctx, 18, -11.5);
    CGContextAddLineToPoint(ctx, 24.0 - 0.5 * bs, -1.5 - 13.5 * bs);
    CGContextStrokePath(ctx);

    // Big curved steel snowplow blade + top orange marker rod (anchored at ground pivot 24.0, -1.5)
    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx, 24.0, -1.5);
    CGContextScaleCTM(ctx, bs, bs);
    CGContextTranslateCTM(ctx, -24.0, 1.5);
    CGContextSetRGBStrokeColor(ctx, 0.96, 0.46, 0.06, 1.0);
    CGContextSetLineWidth(ctx, 4.4);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextMoveToPoint(ctx, 24.0, -20.5);
    CGContextAddQuadCurveToPoint(ctx, 20.5, -10.0, 29.5, -1.5);
    CGContextStrokePath(ctx);
    // Steel cutting edge highlight
    CGContextSetRGBStrokeColor(ctx, 0.84, 0.88, 0.92, 0.9);
    CGContextSetLineWidth(ctx, 1.2);
    CGContextMoveToPoint(ctx, 25.5, -19.5);
    CGContextAddQuadCurveToPoint(ctx, 22.5, -10.0, 30.2, -1.5);
    CGContextStrokePath(ctx);
    // Marker antenna on top of blade
    CGContextSetRGBStrokeColor(ctx, 1.0, 0.35, 0.08, 1.0);
    CGContextSetLineWidth(ctx, 1.2);
    CGContextMoveToPoint(ctx, 24.0, -20.5);
    CGContextAddLineToPoint(ctx, 24.0, -26.5);
    CGContextStrokePath(ctx);
    CGContextRestoreGState(ctx);

    // Growing rolling snowball pushed right in front of the plow blade!
    if (p.bladeSnowLoad > 0.4) {
        CGFloat ballR = MIN(18.0, 3.8 + p.bladeSnowLoad * 0.56);
        CGFloat bladeTipX = 24.0 + 5.5 * bs;
        CGPoint ballCenter = CGPointMake(bladeTipX + ballR * 0.82, -ballR);
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx, ballCenter.x, ballCenter.y);
        [self drawSnowballAt:CGPointZero radius:ballR inContext:ctx];
        CGContextRotateCTM(ctx, p.wheelPhase * 0.85);
        CGContextSetRGBStrokeColor(ctx, 0.72, 0.84, 0.95, 0.55);
        CGContextSetLineWidth(ctx, 1.1);
        CGContextAddArc(ctx, 0, 0, ballR * 0.56, 0.3, 1.5, 0);
        CGContextStrokePath(ctx);
        CGContextAddArc(ctx, 0, 0, ballR * 0.38, 3.3, 4.5, 0);
        CGContextStrokePath(ctx);
        CGContextRestoreGState(ctx);
    }

    // Chunky winter tires with hubcaps & rotating lug bolts
    const CGFloat wheelX[2] = { -15.5, 11.5 };
    for (int w = 0; w < 2; w++) {
        CGFloat wx = wheelX[w];
        CGFloat wy = -6.2;
        CGContextSetRGBFillColor(ctx, 0.12, 0.13, 0.16, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(wx - 6.4, wy - 6.4, 12.8, 12.8));
        CGContextSetRGBFillColor(ctx, 0.72, 0.76, 0.82, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(wx - 3.0, wy - 3.0, 6.0, 6.0));
        CGContextSetRGBFillColor(ctx, 0.25, 0.28, 0.32, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(wx - 1.2, wy - 1.2, 2.4, 2.4));
        for (int b = 0; b < 3; b++) {
            CGFloat ang = p.wheelPhase + b * (M_PI * 2.0 / 3.0);
            CGFloat sx = wx + cos(ang) * 3.8;
            CGFloat sy = wy + sin(ang) * 3.8;
            CGContextSetRGBFillColor(ctx, 0.94, 0.96, 1.0, 0.95);
            CGContextFillEllipseInRect(ctx, CGRectMake(sx - 0.8, sy - 0.8, 1.6, 1.6));
        }
    }

    CGContextRestoreGState(ctx);
}

#pragma mark - Snowball Fight Rendering

- (void)drawThrownSnowball:(ThrownSnowball *)tb inContext:(CGContextRef)ctx {
    CGFloat t = tb.progress;
    CGFloat arc = 110.0 * 4.0 * t * (1.0 - t);
    CGFloat x = tb.start.x + (tb.target.x - tb.start.x) * t;
    CGFloat y = tb.start.y + (tb.target.y - tb.start.y) * t - arc;
    CGFloat r = 22.0 - 13.0 * t;
    [self drawSnowballAt:CGPointMake(x, y) radius:r inContext:ctx];
}

- (void)drawSplat:(SnowSplat *)sp inContext:(CGContextRef)ctx {
    CGFloat life = 1.0 - (sp.age / MAX(0.1, sp.maxAge));
    CGFloat alpha = MIN(0.85, life * 1.25);
    if (alpha <= 0.01) return;

    CGContextSaveGState(ctx);
    CGContextSetRGBFillColor(ctx, 0.95, 0.98, 1.0, alpha);
    CGContextFillEllipseInRect(ctx, CGRectMake(sp.x - sp.radius * 0.72, sp.y - sp.radius * 0.72, sp.radius * 1.44, sp.radius * 1.44));

    for (int k = 0; k < 6; k++) {
        CGFloat ang = sp.seed + k * (M_PI / 3.0);
        CGFloat dist = sp.radius * (0.58 + 0.25 * sin(sp.seed + k * 2.1));
        CGFloat lr = sp.radius * (0.28 + 0.14 * cos(sp.seed + k * 1.7));
        CGFloat lx = sp.x + cos(ang) * dist;
        CGFloat ly = sp.y + sin(ang) * dist;
        CGContextFillEllipseInRect(ctx, CGRectMake(lx - lr, ly - lr, lr * 2.0, lr * 2.0));
    }
    CGContextRestoreGState(ctx);
}

- (void)drawFloatingPopup:(FloatingPopup *)pop {
    CGFloat alpha = MAX(0.0, 1.0 - pop.age / 1.2);
    NSDictionary *attrs = @{
        NSFontAttributeName: [NSFont boldSystemFontOfSize:14],
        NSForegroundColorAttributeName: [NSColor colorWithCalibratedWhite:1.0 alpha:alpha]
    };
    NSSize sz = [pop.text sizeWithAttributes:attrs];
    [pop.text drawAtPoint:NSMakePoint(pop.x - sz.width * 0.5, pop.y - sz.height * 0.5) withAttributes:attrs];
}

#pragma mark - Corner Frost & Garlands

- (void)drawCornerFrostInContext:(CGContextRef)ctx {
    if (!_frostSprite) return;
    CGFloat corners[4][2] = {
        { 0.0, 0.0 },
        { self.bounds.size.width, 0.0 },
        { 0.0, self.bounds.size.height },
        { self.bounds.size.width, self.bounds.size.height }
    };
    CGFloat melts[4] = { _scene.frostMeltTL, _scene.frostMeltTR, _scene.frostMeltBL, _scene.frostMeltBR };
    CGFloat maxR = MIN(self.bounds.size.width, self.bounds.size.height) * 0.28;

    CGContextSetInterpolationQuality(ctx, kCGInterpolationLow);
    for (int k = 0; k < 4; k++) {
        CGFloat intensity = (1.0 - melts[k]) * 0.30;
        if (intensity <= 0.01) continue;
        CGContextSetAlpha(ctx, intensity);
        CGContextDrawImage(ctx, CGRectMake(corners[k][0] - maxR, corners[k][1] - maxR, maxR * 2.0, maxR * 2.0), _frostSprite);
    }
    CGContextSetAlpha(ctx, 1.0);
}

- (void)drawGarland:(GarlandString *)g pattern:(GarlandPattern)pattern palette:(GarlandPalette)palette inContext:(CGContextRef)ctx {
    SnowSettings *settings = [SnowSettings shared];
    if (palette == GarlandPaletteCustom) {
        [self ensureCustomBulbSpritesWithSettings:settings];
    }

    CGContextSaveGState(ctx);

    // Draw sagging/stretched dark wire following exact elastic Bezier control point
    CGPoint ctrl = [g controlPoint];
    CGContextSetRGBStrokeColor(ctx, 0.12, 0.16, 0.14, g.isBeingPulled ? 0.94 : 0.78);
    CGContextSetLineWidth(ctx, g.isBeingPulled ? 2.1 : 1.6);
    CGContextMoveToPoint(ctx, g.startPoint.x, g.startPoint.y);
    CGContextAddQuadCurveToPoint(ctx, ctrl.x, ctrl.y, g.endPoint.x, g.endPoint.y);
    CGContextStrokePath(ctx);

    int palIdx = (int)palette;
    if (palIdx < 0 || palIdx >= 8) palIdx = 0;

    CGFloat speed = MAX(0.2, (CGFloat)settings.garlandSpeed);
    CGFloat glowGain = MAX(0.3, MIN(1.5, (CGFloat)settings.garlandBrightness));
    CGFloat bulbScale = MAX(0.7, MIN(1.5, (CGFloat)settings.garlandBulbSize));
    CGFloat t = _scene.time * speed;
    NSInteger count = (NSInteger)g.bulbs.count;
    CGFloat lastAlpha = -1.0;

    for (NSInteger i = 0; i < count; i++) {
        GarlandBulb *b = g.bulbs[(NSUInteger)i];
        CGPoint anchor = [g pointAtU:b.u];

        CGFloat brightness = 1.0;
        if (pattern == GarlandPatternTwinkle) {
            brightness = 0.40 + 0.60 * (0.5 + 0.5 * sin(t * 3.4 + i * 1.37));
        } else if (pattern == GarlandPatternWave) {
            brightness = 0.28 + 0.72 * (0.5 + 0.5 * sin(t * 4.2 - i * 0.65));
        } else if (pattern == GarlandPatternChase) {
            NSInteger active = ((NSInteger)floor(t * 7.0)) % MAX(1, count);
            NSInteger dist = labs(i - active);
            brightness = (dist == 0) ? 1.0 : ((dist == 1) ? 0.62 : 0.18);
        } else if (pattern == GarlandPatternPulse) {
            brightness = 0.30 + 0.70 * (0.5 + 0.5 * sin(t * 2.2));
        } else if (pattern == GarlandPatternSparkle) {
            // Crisp rapid glints jumping organically across bulbs
            CGFloat s1 = sin(t * 9.5 + i * 3.17);
            CGFloat s2 = sin(t * 5.3 - i * 2.41);
            CGFloat peak = MAX(0.0, s1 * s2);
            brightness = 0.25 + 0.75 * pow(peak, 2.2);
        } else {
            // Steady — crisp constant glow (0 Hz redraws!)
            brightness = 0.96;
        }

        CGImageRef sprite = _bulbSprites[palIdx][b.colorIndex % 5];
        if (!sprite) continue;

        CGFloat alpha = MIN(1.0, (0.24 + 0.76 * brightness) * glowGain);
        if (fabs(alpha - lastAlpha) > 0.04) {
            CGContextSetAlpha(ctx, alpha);
            lastAlpha = alpha;
        }
        CGFloat swayDx = sin(b.swayAngle) * 2.8;
        CGFloat scale = bulbScale * (0.86 + 0.20 * brightness * MIN(1.25, glowGain));
        CGFloat sz = 36.0 * scale;
        CGContextDrawImage(ctx, CGRectMake(anchor.x + swayDx - sz * 0.5, anchor.y - sz * 0.25, sz, sz), sprite);
    }

    // Subtle tactile grab ring while the user is stretching this garland!
    if (g.isBeingPulled) {
        CGPoint hp = _scene.grabbedHandlePoint;
        CGContextSetAlpha(ctx, 0.90);
        CGContextSetRGBStrokeColor(ctx, 1.0, 0.96, 0.78, 0.92);
        CGContextSetLineWidth(ctx, 1.8);
        CGContextStrokeEllipseInRect(ctx, CGRectMake(hp.x - 10.0, hp.y - 10.0, 20.0, 20.0));
    }

    CGContextSetAlpha(ctx, 1.0);
    CGContextRestoreGState(ctx);
}

#pragma mark - Labs: Patrick & Grumpy Squidward

- (void)drawPatrick:(PatrickDive *)p inContext:(CGContextRef)ctx {
    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx, p.x, p.y);

    if (p.state == PatrickStateFalling) {
        CGContextRotateCTM(ctx, M_PI + sin(p.spin) * 0.45);
        CGMutablePathRef star = CGPathCreateMutable();
        CGPathMoveToPoint(star, NULL, 0, -24);
        CGPathAddLineToPoint(star, NULL, 8, -7);
        CGPathAddLineToPoint(star, NULL, 22, -4);
        CGPathAddLineToPoint(star, NULL, 11, 6);
        CGPathAddLineToPoint(star, NULL, 13, 22);
        CGPathAddLineToPoint(star, NULL, 0, 14);
        CGPathAddLineToPoint(star, NULL, -13, 22);
        CGPathAddLineToPoint(star, NULL, -11, 6);
        CGPathAddLineToPoint(star, NULL, -22, -4);
        CGPathAddLineToPoint(star, NULL, -8, -7);
        CGPathCloseSubpath(star);
        CGContextSetRGBFillColor(ctx, 1.0, 0.56, 0.62, 1.0);
        CGContextAddPath(ctx, star);
        CGContextFillPath(ctx);
        CGPathRelease(star);

        CGContextSetRGBFillColor(ctx, 0.52, 0.86, 0.22, 1.0);
        CGContextFillRect(ctx, CGRectMake(-12, 4, 24, 10));
        CGContextSetRGBFillColor(ctx, 0.58, 0.26, 0.80, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(-8, 6, 4.5, 4.5));
        CGContextFillEllipseInRect(ctx, CGRectMake(3, 7, 4.5, 4.5));
    } else {
        CGFloat kickL = sin(p.kickPhase) * 0.35;
        CGFloat kickR = -sin(p.kickPhase) * 0.35;
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx, -6, -14);
        CGContextRotateCTM(ctx, -0.22 + kickL);
        CGContextSetRGBFillColor(ctx, 1.0, 0.56, 0.62, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(-5.5, -22, 11, 22));
        CGContextRestoreGState(ctx);

        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx, 6, -14);
        CGContextRotateCTM(ctx, 0.22 + kickR);
        CGContextSetRGBFillColor(ctx, 1.0, 0.56, 0.62, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(-5.5, -22, 11, 22));
        CGContextRestoreGState(ctx);

        CGContextSetRGBFillColor(ctx, 0.52, 0.86, 0.22, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(-14, -19, 28, 17));
        CGContextSetRGBFillColor(ctx, 0.58, 0.26, 0.80, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(-9, -15, 5.0, 5.0));
        CGContextFillEllipseInRect(ctx, CGRectMake(3, -16, 5.5, 5.5));
        CGContextSetRGBFillColor(ctx, 0.96, 0.99, 1.0, 0.96);
        CGContextFillEllipseInRect(ctx, CGRectMake(-20, -8, 40, 11));
    }
    CGContextRestoreGState(ctx);
}

- (void)drawSquidward:(GrumpySquidward *)sq inContext:(CGContextRef)ctx {
    CGContextSaveGState(ctx);
    CGFloat bob = sq.isStopped ? 0.0 : fabs(sin(sq.walkPhase)) * 1.6;
    CGContextTranslateCTM(ctx, sq.x, sq.y - bob);
    CGContextScaleCTM(ctx, sq.dir, 1.0);

    const CGFloat hipX[4] = { -5.5, -2.0, 2.0, 5.5 };
    const CGFloat phaseOff[4] = { 0.0, M_PI, 0.5, M_PI + 0.5 };
    for (int t = 0; t < 4; t++) {
        CGFloat stride = sq.isStopped ? 0.0 : sin(sq.walkPhase + phaseOff[t]) * 5.2;
        CGFloat lift = sq.isStopped ? 0.0 : MAX(0.0, cos(sq.walkPhase + phaseOff[t])) * 3.0;
        CGFloat footX = hipX[t] * 1.45 + stride;
        CGFloat footY = -1.5 - lift;
        CGFloat midX = (hipX[t] + footX) * 0.5 + (t < 2 ? -2.2 : 2.2);
        BOOL isBack = (t == 0 || t == 2);
        if (isBack) {
            CGContextSetRGBStrokeColor(ctx, 0.42, 0.66, 0.61, 1.0);
            CGContextSetRGBFillColor(ctx, 0.42, 0.66, 0.61, 1.0);
        } else {
            CGContextSetRGBStrokeColor(ctx, 0.54, 0.80, 0.74, 1.0);
            CGContextSetRGBFillColor(ctx, 0.54, 0.80, 0.74, 1.0);
        }
        CGContextSetLineWidth(ctx, 3.6);
        CGContextSetLineCap(ctx, kCGLineCapRound);
        CGContextMoveToPoint(ctx, hipX[t], -18.5);
        CGContextAddQuadCurveToPoint(ctx, midX, -10.0, footX, footY - 1.5);
        CGContextStrokePath(ctx);
        CGContextFillEllipseInRect(ctx, CGRectMake(footX - 3.6, footY - 2.4, 7.6, 4.2));
    }

    CGFloat armSwing = sq.isStopped ? 0.0 : sin(sq.walkPhase) * 4.5;
    CGContextSetRGBStrokeColor(ctx, 0.44, 0.68, 0.63, 1.0);
    CGContextSetLineWidth(ctx, 3.2);
    CGContextMoveToPoint(ctx, -6, -32);
    CGContextAddQuadCurveToPoint(ctx, -11, -25, -8 - armSwing, -18);
    CGContextStrokePath(ctx);

    CGContextSetRGBFillColor(ctx, 0.58, 0.36, 0.16, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(-8.5, -35.5, 17, 19.5));
    CGContextSetRGBFillColor(ctx, 0.44, 0.25, 0.10, 1.0);
    CGContextFillRect(ctx, CGRectMake(-5, -36, 10, 3.8));

    CGContextSetRGBStrokeColor(ctx, 0.54, 0.80, 0.74, 1.0);
    CGContextSetLineWidth(ctx, 3.4);
    if (sq.isStopped) {
        CGContextMoveToPoint(ctx, 5, -31);
        CGContextAddQuadCurveToPoint(ctx, 9, -24, -1, -24);
    } else {
        CGContextMoveToPoint(ctx, 6, -32);
        CGContextAddQuadCurveToPoint(ctx, 11, -25, 8 + armSwing, -18);
    }
    CGContextStrokePath(ctx);

    CGContextSetRGBFillColor(ctx, 0.56, 0.82, 0.76, 1.0);
    CGContextFillRect(ctx, CGRectMake(-3.2, -42, 6.4, 8));
    CGContextFillEllipseInRect(ctx, CGRectMake(-13.5, -64, 27, 22));
    CGContextFillEllipseInRect(ctx, CGRectMake(-10.0, -50, 20, 12));

    CGContextSetRGBFillColor(ctx, 0.98, 0.94, 0.62, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(-4.5, -54, 6.5, 7.5));
    CGContextFillEllipseInRect(ctx, CGRectMake(2.5, -54, 6.5, 7.5));
    CGContextSetRGBFillColor(ctx, 0.52, 0.18, 0.14, 1.0);
    CGContextFillRect(ctx, CGRectMake(-1.8, -51, 2.2, 2.5));
    CGContextFillRect(ctx, CGRectMake(5.0, -51, 2.2, 2.5));
    CGContextSetRGBFillColor(ctx, 0.48, 0.74, 0.68, 1.0);
    CGContextFillRect(ctx, CGRectMake(-5.0, -55, 14.5, 4.2));
    CGContextSetRGBStrokeColor(ctx, sq.angryTimer > 0 ? 0.88 : 0.24, sq.angryTimer > 0 ? 0.16 : 0.42, sq.angryTimer > 0 ? 0.16 : 0.38, 1.0);
    CGContextSetLineWidth(ctx, sq.angryTimer > 0 ? 2.2 : 1.5);
    CGContextMoveToPoint(ctx, -5.5, -54.5);
    CGContextAddLineToPoint(ctx, 2.0, -51.5);
    CGContextAddLineToPoint(ctx, 9.5, -54.5);
    CGContextStrokePath(ctx);

    CGContextSetRGBFillColor(ctx, 0.52, 0.78, 0.72, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(1.0, -49.5, 7.5, 12.0));
    CGContextSetRGBStrokeColor(ctx, 0.22, 0.38, 0.35, 1.0);
    CGContextSetLineWidth(ctx, 1.5);
    CGContextMoveToPoint(ctx, -5.5, -40.5);
    CGContextAddQuadCurveToPoint(ctx, 1.0, -43.0, 7.5, -40.0);
    CGContextStrokePath(ctx);

    CGContextRestoreGState(ctx);
}

#pragma mark - Snow Tornado & Snow Explosion

- (void)drawTornado:(SnowTornado *)tor inContext:(CGContextRef)ctx {
    CGContextSaveGState(ctx);
    CGFloat h = self.bounds.size.height;
    CGFloat fade = MIN(1.0, MIN(tor.age * 2.5, (tor.duration - tor.age) * 2.5));
    if (fade <= 0.01) { CGContextRestoreGState(ctx); return; }

    // 1. Continuous organic curved blizzard funnel silhouette (no spaced rings!)
    const int steps = 24;
    CGPoint leftPts[25], rightPts[25];
    for (int i = 0; i <= steps; i++) {
        CGFloat u = (CGFloat)i / (CGFloat)steps; // 0 = bottom, 1 = top
        CGFloat y = h - u * (h * 0.96);
        CGFloat spineX = tor.x + sin(u * 4.2 - tor.spinPhase * 0.35) * (16.0 + 38.0 * u);
        CGFloat halfW = (18.0 + 135.0 * pow(u, 1.45)) * (0.92 + 0.08 * sin(tor.spinPhase * 0.7 + u * 6.0));
        leftPts[i] = CGPointMake(spineX - halfW, y);
        rightPts[i] = CGPointMake(spineX + halfW, y);
    }

    CGMutablePathRef funnel = CGPathCreateMutable();
    CGPathMoveToPoint(funnel, NULL, leftPts[0].x, leftPts[0].y);
    for (int i = 1; i <= steps; i++) {
        CGPathAddLineToPoint(funnel, NULL, leftPts[i].x, leftPts[i].y);
    }
    for (int i = steps; i >= 0; i--) {
        CGPathAddLineToPoint(funnel, NULL, rightPts[i].x, rightPts[i].y);
    }
    CGPathCloseSubpath(funnel);

    // Soft icy blizzard mist fill inside the funnel
    CGContextSaveGState(ctx);
    CGContextAddPath(ctx, funnel);
    CGContextClip(ctx);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat fComps[8] = {
        0.92, 0.97, 1.0, 0.22 * fade,
        0.82, 0.91, 0.98, 0.06 * fade
    };
    CGFloat locs[2] = { 0.0, 1.0 };
    CGGradientRef fGrad = CGGradientCreateWithColorComponents(cs, fComps, locs, 2);
    CGContextDrawLinearGradient(ctx, fGrad, CGPointMake(tor.x, h), CGPointMake(tor.x, 0), 0);
    CGGradientRelease(fGrad);
    CGContextRestoreGState(ctx);
    CGPathRelease(funnel);

    // 2. Diagonal helical wind-shear ribbons wrapping around the funnel
    for (int s = 0; s < 6; s++) {
        CGFloat phaseOff = tor.spinPhase * 0.65 + s * (M_PI / 3.0);
        CGMutablePathRef ribbon = CGPathCreateMutable();
        BOOL started = NO;
        for (int i = 0; i <= 28; i++) {
            CGFloat u = (CGFloat)i / 28.0;
            CGFloat y = h - u * (h * 0.94);
            CGFloat spineX = tor.x + sin(u * 4.2 - tor.spinPhase * 0.35) * (16.0 + 38.0 * u);
            CGFloat halfW = 16.0 + 125.0 * pow(u, 1.45);
            CGFloat x = spineX + cos(u * 10.5 - phaseOff) * halfW;
            if (!started) { CGPathMoveToPoint(ribbon, NULL, x, y); started = YES; }
            else CGPathAddLineToPoint(ribbon, NULL, x, y);
        }
        CGContextSetRGBStrokeColor(ctx, 0.96, 0.99, 1.0, (0.20 + 0.14 * (s % 2)) * fade);
        CGContextSetLineWidth(ctx, 2.5 + (s % 3));
        CGContextSetLineCap(ctx, kCGLineCapRound);
        CGContextAddPath(ctx, ribbon);
        CGContextStrokePath(ctx);
        CGPathRelease(ribbon);
    }

    // 3. Dense orbiting blizzard snow particles along the swirling vortex
    if (_flakeSprite) {
        for (int p = 0; p < 95; p++) {
            CGFloat u = fmod((CGFloat)p * 0.037 + tor.age * 0.42, 1.0);
            CGFloat y = h - u * (h * 0.94);
            CGFloat spineX = tor.x + sin(u * 4.2 - tor.spinPhase * 0.35) * (16.0 + 38.0 * u);
            CGFloat halfW = 14.0 + 130.0 * pow(u, 1.4);
            CGFloat ang = tor.spinPhase * (1.2 + (p % 3) * 0.25) + p * 1.7;
            CGFloat x = spineX + cos(ang) * halfW;
            CGFloat depth = 0.5 + 0.5 * sin(ang); // front vs back of funnel
            CGFloat sz = (3.5 + depth * 6.5) * (0.7 + 0.5 * u);
            CGContextSetAlpha(ctx, (0.35 + 0.55 * depth) * fade);
            CGContextDrawImage(ctx, CGRectMake(x - sz * 0.5, y - sz * 0.5, sz, sz), _flakeSprite);
        }
        CGContextSetAlpha(ctx, 1.0);
    }

    // 4. Churning ground snow cloud at the base of the tornado
    CGFloat baseComps[8] = {
        0.96, 0.99, 1.0, 0.52 * fade,
        0.90, 0.96, 1.0, 0.0
    };
    CGGradientRef bGrad = CGGradientCreateWithColorComponents(cs, baseComps, locs, 2);
    CGContextDrawRadialGradient(ctx, bGrad, CGPointMake(tor.x, h - 14.0), 4.0, CGPointMake(tor.x, h - 14.0), 82.0, 0);
    CGGradientRelease(bGrad);
    CGColorSpaceRelease(cs);

    CGContextRestoreGState(ctx);
}

- (void)drawExplosion:(CGFloat)progress inContext:(CGContextRef)ctx {
    CGContextSaveGState(ctx);
    CGFloat cx = self.bounds.size.width * 0.5;
    CGFloat cy = self.bounds.size.height * 0.45;
    CGFloat maxR = hypot(self.bounds.size.width, self.bounds.size.height) * 0.65;

    // Brief soft frosty flash at the beginning
    if (progress < 0.35) {
        CGFloat flashAlpha = (1.0 - progress / 0.35) * 0.38;
        CGContextSetRGBFillColor(ctx, 0.94, 0.98, 1.0, flashAlpha);
        CGContextFillRect(ctx, self.bounds);
    }

    // Expanding shockwave ring
    CGFloat r = maxR * pow(progress, 0.72);
    CGFloat ringAlpha = MAX(0.0, (1.0 - progress) * 0.82);
    CGContextSetRGBStrokeColor(ctx, 0.92, 0.97, 1.0, ringAlpha);
    CGContextSetLineWidth(ctx, MAX(2.0, 22.0 * (1.0 - progress)));
    CGContextStrokeEllipseInRect(ctx, CGRectMake(cx - r, cy - r, r * 2.0, r * 2.0));

    CGContextRestoreGState(ctx);
}

- (void)drawFishArcadeItem:(FishArcadeItem *)it inContext:(CGContextRef)ctx {
    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx, it.x, it.y);
    if (it.kind == 2) {
        // Icy snowball hazard with subtle cyan warning glow
        CGContextSetRGBFillColor(ctx, 0.45, 0.80, 1.0, 0.30);
        CGContextFillEllipseInRect(ctx, CGRectMake(-16, -16, 32, 32));
        [self drawSnowballAt:CGPointZero radius:11.0 inContext:ctx];
        CGContextSetRGBStrokeColor(ctx, 0.25, 0.62, 0.96, 0.95);
        CGContextSetLineWidth(ctx, 1.6);
        CGContextStrokeEllipseInRect(ctx, CGRectMake(-11, -11, 22, 22));
    } else {
        BOOL gold = (it.kind == 1);
        CGContextRotateCTM(ctx, M_PI * 0.48 + sin(it.wobblePhase) * 0.22);
        if (gold) {
            CGContextSetRGBFillColor(ctx, 1.0, 0.84, 0.24, 0.34);
            CGContextFillEllipseInRect(ctx, CGRectMake(-18, -14, 36, 28));
            CGContextSetRGBFillColor(ctx, 1.0, 0.78, 0.16, 1.0);
        } else {
            CGContextSetRGBFillColor(ctx, 0.46, 0.76, 0.96, 1.0);
        }
        CGContextFillEllipseInRect(ctx, CGRectMake(-11, -6.5, 21, 13));
        // Tail fin
        CGMutablePathRef fin = CGPathCreateMutable();
        CGPathMoveToPoint(fin, NULL, 9, 0);
        CGPathAddLineToPoint(fin, NULL, 16, -6.5);
        CGPathAddLineToPoint(fin, NULL, 14, 0);
        CGPathAddLineToPoint(fin, NULL, 16, 6.5);
        CGPathCloseSubpath(fin);
        CGContextAddPath(ctx, fin);
        CGContextFillPath(ctx);
        CGPathRelease(fin);
        // Eye
        CGContextSetRGBFillColor(ctx, 0.10, 0.12, 0.16, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(-7.5, -2.5, 2.6, 2.6));
    }
    CGContextRestoreGState(ctx);
}

#pragma mark - Mode Banner

- (void)drawModeBanner {
    _exitModeBtnRect = CGRectZero;
    NSString *badge = nil;
    NSString *detail = nil;
    CGFloat accR = 0.42, accG = 0.80, accB = 1.0;

    if (self.interactionMode == OverlayModeSculptSnowman) {
        badge = @"⛄️ SNOWMAN MODE";
        accR = 0.40; accG = 0.80; accB = 1.00;
        NSInteger stage = _scene.activeSculptSnowman ? _scene.activeSculptSnowman.stage : 0;
        NSInteger builtCount = 0;
        for (Snowman *sm in _scene.snowmen) {
            if (sm.stage >= 3) builtCount++;
        }
        detail = [NSString stringWithFormat:@"Built: %ld  •  Hold & roll ball %ld/3, release on window/bottom  •  Esc or Right-Click",
                  (long)builtCount, (long)(stage + 1)];
    } else if (self.interactionMode == OverlayModeSnowballFight) {
        badge = @"🎯 SNOWBALL FIGHT";
        accR = 1.00; accG = 0.44; accB = 0.28;
        detail = [NSString stringWithFormat:@"Score: %ld (Hits: %ld)  •  Click to throw at cat, snowmen, tree, plows  •  Esc or Right-Click",
                  (long)_scene.snowballScore, (long)_scene.snowballHits];
    } else if (self.interactionMode == OverlayModeHangGarland) {
        badge = @"💡 LIGHTS MODE";
        accR = 1.00; accG = 0.80; accB = 0.26;
        detail = @"Grab any garland & pull down to stretch  •  Drag empty space to hang new  •  Esc or Right-Click";
    } else if (self.interactionMode == OverlayModeCatchFish) {
        badge = @"🐟 CATCH THE FISH";
        accR = 0.22; accG = 0.88; accB = 0.78;
        NSInteger best = [[NSUserDefaults standardUserDefaults] integerForKey:@"solstice_fish_best_score"];
        if (_scene.fishGameFinished) {
            detail = [NSString stringWithFormat:@"🏆 TIME'S UP!  Score: %ld (Best: %ld)  •  Click anywhere to play again  •  Esc to exit",
                      (long)_scene.fishGameScore, (long)MAX(best, _scene.fishGameScore)];
        } else {
            detail = [NSString stringWithFormat:@"Time: %ds  •  Score: %ld  •  Combo: x%ld  •  Move mouse to catch 🐟 & dodge ❄️",
                      (int)ceil(_scene.fishGameTimeLeft), (long)_scene.fishGameScore, (long)MAX(1, _scene.fishGameCombo)];
        }
    }
    if (!badge) return;

    // 1. Clear, unmistakable glowing screen-edge border so active interactive mode is immediately obvious!
    CGRect edgeRect = CGRectInset(self.bounds, 2.0, 2.0);
    NSBezierPath *outerGlow = [NSBezierPath bezierPathWithRoundedRect:CGRectInset(edgeRect, 2.0, 2.0) xRadius:10.0 yRadius:10.0];
    [[NSColor colorWithCalibratedRed:accR green:accG blue:accB alpha:0.22] setStroke];
    outerGlow.lineWidth = 8.0;
    [outerGlow stroke];

    NSBezierPath *innerEdge = [NSBezierPath bezierPathWithRoundedRect:edgeRect xRadius:10.0 yRadius:10.0];
    [[NSColor colorWithCalibratedRed:accR green:accG blue:accB alpha:0.72] setStroke];
    innerEdge.lineWidth = 2.5;
    [innerEdge stroke];

    // 2. Crisp top HUD pill with colored mode badge, live status & clickable "✕ Done" button!
    NSDictionary *badgeAttrs = @{
        NSFontAttributeName: [NSFont systemFontOfSize:12 weight:NSFontWeightBold],
        NSForegroundColorAttributeName: [NSColor colorWithCalibratedRed:0.06 green:0.09 blue:0.14 alpha:1.0]
    };
    NSDictionary *detailAttrs = @{
        NSFontAttributeName: [NSFont systemFontOfSize:12.5 weight:NSFontWeightMedium],
        NSForegroundColorAttributeName: [NSColor whiteColor]
    };
    NSDictionary *btnAttrs = @{
        NSFontAttributeName: [NSFont systemFontOfSize:11.5 weight:NSFontWeightSemibold],
        NSForegroundColorAttributeName: [NSColor whiteColor]
    };

    NSSize badgeSz = [badge sizeWithAttributes:badgeAttrs];
    NSSize detailSz = [detail sizeWithAttributes:detailAttrs];
    NSString *doneLabel = @"✕ Done";
    NSSize doneSz = [doneLabel sizeWithAttributes:btnAttrs];

    CGFloat badgePillW = badgeSz.width + 16.0;
    CGFloat doneBtnW = doneSz.width + 18.0;
    CGFloat boxH = 36.0;
    CGFloat boxW = 10.0 + badgePillW + 12.0 + detailSz.width + 14.0 + doneBtnW + 10.0;
    CGRect box = CGRectMake((self.bounds.size.width - boxW) * 0.5, 38.0, boxW, boxH);

    NSBezierPath *pill = [NSBezierPath bezierPathWithRoundedRect:box xRadius:boxH * 0.5 yRadius:boxH * 0.5];
    [[NSColor colorWithCalibratedRed:0.07 green:0.10 blue:0.16 alpha:0.90] setFill];
    [pill fill];
    [[NSColor colorWithCalibratedRed:accR green:accG blue:accB alpha:0.65] setStroke];
    pill.lineWidth = 1.5;
    [pill stroke];

    // Colored mode badge pill on the left
    CGRect badgeRect = CGRectMake(box.origin.x + 8.0, box.origin.y + 6.0, badgePillW, boxH - 12.0);
    NSBezierPath *badgePath = [NSBezierPath bezierPathWithRoundedRect:badgeRect xRadius:(boxH - 12.0) * 0.5 yRadius:(boxH - 12.0) * 0.5];
    [[NSColor colorWithCalibratedRed:accR green:accG blue:accB alpha:0.96] setFill];
    [badgePath fill];
    [badge drawAtPoint:NSMakePoint(badgeRect.origin.x + 8.0, badgeRect.origin.y + (badgeRect.size.height - badgeSz.height) * 0.5) withAttributes:badgeAttrs];

    // Live detail text
    CGFloat detailX = CGRectGetMaxX(badgeRect) + 12.0;
    [detail drawAtPoint:NSMakePoint(detailX, box.origin.y + (boxH - detailSz.height) * 0.5) withAttributes:detailAttrs];

    // Clickable "✕ Done" button on the right
    CGRect doneRect = CGRectMake(CGRectGetMaxX(box) - doneBtnW - 8.0, box.origin.y + 6.0, doneBtnW, boxH - 12.0);
    _exitModeBtnRect = doneRect;
    NSBezierPath *donePath = [NSBezierPath bezierPathWithRoundedRect:doneRect xRadius:(boxH - 12.0) * 0.5 yRadius:(boxH - 12.0) * 0.5];
    [[NSColor colorWithCalibratedWhite:1.0 alpha:0.18] setFill];
    [donePath fill];
    [[NSColor colorWithCalibratedWhite:1.0 alpha:0.35] setStroke];
    donePath.lineWidth = 1.0;
    [donePath stroke];
    [doneLabel drawAtPoint:NSMakePoint(doneRect.origin.x + 9.0, doneRect.origin.y + (doneRect.size.height - doneSz.height) * 0.5) withAttributes:btnAttrs];
}

@end
