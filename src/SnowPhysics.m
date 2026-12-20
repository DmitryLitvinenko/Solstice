#import "SnowPhysics.h"
#import <stdlib.h>
#import <math.h>

static const NSInteger kIgnoreUpperWindowsID = -7777;

static inline CGFloat randUnit(void) {
    return (CGFloat)arc4random() / (CGFloat)UINT32_MAX;
}

static inline CGFloat randRange(CGFloat lo, CGFloat hi) {
    return lo + randUnit() * (hi - lo);
}

static inline SnowFlake makeSnowParticle(CGFloat x, CGFloat y, CGFloat vx, CGFloat vy, CGFloat size, FlakeKind kind, NSInteger ignoreID) {
    SnowFlake f;
    f.x = x;
    f.y = y;
    f.vx = vx;
    f.vy = vy;
    f.radius = size;
    f.alpha = (kind == FlakeKindPowder) ? randRange(0.32, 0.68) : randRange(0.84, 1.0);
    f.phase = randRange(0.0, (CGFloat)(M_PI * 2.0));
    f.swaySpeed = randRange(1.8, 4.2);
    f.swayAmp = (kind == FlakeKindPowder) ? randRange(16.0, 34.0) : randRange(4.0, 12.0);
    f.angle = randRange(0.0, (CGFloat)(M_PI * 2.0));
    f.spin = (size > 8.0) ? randRange(-2.6, 2.6) : randRange(-3.8, 3.8);
    f.kind = kind;
    f.variant = (uint8_t)arc4random_uniform(6);
    f.isClump = YES;
    f.ignoreWindowID = ignoreID;
    f.ignoreTimer = (ignoreID != 0) ? 0.35 : 0.0;
    return f;
}

static inline SnowFlake makeClump(CGFloat x, CGFloat y, CGFloat vx, CGFloat vy, CGFloat size, NSInteger ignoreID) {
    FlakeKind k = (size < 2.6) ? FlakeKindPowder : FlakeKindClod;
    return makeSnowParticle(x, y, vx, vy, size, k, ignoreID);
}

@implementation SnowDrift {
    CGFloat *_heights;
    CGFloat *_maxProfile; // per-bin organic multiplier (0.28 .. 1.12) so drifts never flatten into a trapezoid
    NSInteger _binCount;
    uint32_t _seed;
}

static inline CGFloat hashNoise1D(NSInteger x, uint32_t seed) {
    uint32_t n = (uint32_t)x * 374761393u + seed * 668265263u;
    n = (n ^ (n >> 13)) * 1274126177u;
    n = n ^ (n >> 16);
    return (CGFloat)(n & 0xFFFFu) / 65535.0;
}

static CGFloat smoothNoise1D(CGFloat x, uint32_t seed) {
    NSInteger xi = (NSInteger)floor(x);
    CGFloat f = x - (CGFloat)xi;
    // Smoothstep interpolation
    CGFloat u = f * f * (3.0 - 2.0 * f);
    CGFloat a = hashNoise1D(xi, seed);
    CGFloat b = hashNoise1D(xi + 1, seed);
    return a + (b - a) * u;
}

- (void)rebuildMaxProfileForCount:(NSInteger)count {
    if (_maxProfile) free(_maxProfile);
    _maxProfile = (CGFloat *)malloc((size_t)count * sizeof(CGFloat));
    for (NSInteger i = 0; i < count; i++) {
        CGFloat x = (CGFloat)i;
        // 4 irregular non-periodic value-noise octaves -> organic, varied snowbanks (not a sine wave!)
        CGFloat n1 = smoothNoise1D(x * 0.032, _seed + 11u);
        CGFloat n2 = smoothNoise1D(x * 0.085, _seed + 37u);
        CGFloat n3 = smoothNoise1D(x * 0.190, _seed + 91u);
        CGFloat n4 = smoothNoise1D(x * 0.370, _seed + 173u);
        CGFloat combined = n1 * 0.46 + n2 * 0.28 + n3 * 0.17 + n4 * 0.09; // 0..1

        // Emphasize contrast between tall drifts and low dips
        CGFloat shaped = 0.26 + pow(combined, 1.35) * 0.88; // ~0.26 .. 1.14

        // Natural asymmetric shoulder taper near the left/right edges of a window
        if (_isWindowDrift && count > 8) {
            CGFloat edgeDist = (CGFloat)MIN(i, count - 1 - i);
            CGFloat taperLen = 5.0 + 4.0 * hashNoise1D(i < count / 2 ? 1 : 2, _seed + 5u);
            if (edgeDist < taperLen) {
                CGFloat t = edgeDist / taperLen;
                shaped *= (t * t * (3.0 - 2.0 * t));
            }
        }
        _maxProfile[i] = shaped;
    }
}

- (instancetype)initWithOriginX:(CGFloat)originX
                          baseY:(CGFloat)baseY
                          width:(CGFloat)width
                   visibleSpans:(NSArray<NSValue *> *)spans
                  isWindowDrift:(BOOL)isWindowDrift {
    self = [super init];
    if (self) {
        _binWidth = 4.0;
        _originX = originX;
        _baseY = baseY;
        _width = MAX(8.0, width);
        _visibleSpans = spans ?: @[];
        _isWindowDrift = isWindowDrift;
        _seed = arc4random();
        _binCount = MAX(2, (NSInteger)ceil(_width / _binWidth) + 1);
        _heights = (CGFloat *)calloc((size_t)_binCount, sizeof(CGFloat));
        [self rebuildMaxProfileForCount:_binCount];
    }
    return self;
}

- (void)dealloc {
    free(_heights);
    if (_maxProfile) free(_maxProfile);
}

- (CGFloat *)heights { return _heights; }
- (NSInteger)binCount { return _binCount; }

- (CGFloat)maxCurrentHeight {
    CGFloat m = 0.0;
    for (NSInteger i = 0; i < _binCount; i++) {
        if (_heights[i] > m) m = _heights[i];
    }
    return m;
}

- (void)clear {
    memset(_heights, 0, (size_t)_binCount * sizeof(CGFloat));
}

- (void)resizeBinsTo:(NSInteger)newCount
          onDropped:(void (^)(SnowFlake clump))dropBlock {
    if (newCount == _binCount) return;
    if (newCount < _binCount && dropBlock) {
        for (NSInteger i = newCount; i < _binCount; i++) {
            CGFloat h = _heights[i];
            if (h > 1.2) {
                CGFloat x = _originX + (CGFloat)i * _binWidth;
                SnowFlake c = makeClump(x, _baseY - h * 0.5, randRange(-30, 50), randRange(-20, 40), MIN(5.5, 2.0 + h * 0.15), 0);
                dropBlock(c);
            }
        }
    }
    CGFloat *newBuf = (CGFloat *)calloc((size_t)newCount, sizeof(CGFloat));
    NSInteger copyCount = MIN(newCount, _binCount);
    memcpy(newBuf, _heights, (size_t)copyCount * sizeof(CGFloat));
    free(_heights);
    _heights = newBuf;
    _binCount = newCount;
    [self rebuildMaxProfileForCount:newCount];
}

- (CGFloat)heightAtScreenX:(CGFloat)screenX {
    NSInteger idx = (NSInteger)((screenX - _originX) / _binWidth);
    if (idx < 0 || idx >= _binCount) return 0.0;
    return _heights[idx];
}

- (BOOL)isVisibleAtScreenX:(CGFloat)screenX {
    if (!_isWindowDrift) return YES;
    for (NSValue *val in _visibleSpans) {
        HorizontalSpan span;
        [val getValue:&span];
        if (screenX >= span.startX && screenX <= span.endX) {
            return YES;
        }
    }
    return NO;
}

- (void)addSnowAtScreenX:(CGFloat)screenX amount:(CGFloat)amount maxHeight:(CGFloat)maxHeight {
    NSInteger idx = (NSInteger)((screenX - _originX) / _binWidth);
    if (idx < 0 || idx >= _binCount) return;

    const NSInteger offsets[3] = { -1, 0, 1 };
    const CGFloat weights[3] = { 0.25, 0.50, 0.25 };
    for (int k = 0; k < 3; k++) {
        NSInteger j = idx + offsets[k];
        if (j >= 0 && j < _binCount) {
            CGFloat localCap = maxHeight * _maxProfile[j];
            _heights[j] = MIN(localCap, _heights[j] + amount * weights[k]);
        }
    }
}

- (void)relaxWithMaxHeight:(CGFloat)maxHeight {
    if (_binCount <= 2) return;

    if (_isWindowDrift) {
        _heights[0] = 0.0;
        _heights[_binCount - 1] = 0.0;
    }

    const CGFloat maxSlope = 2.4;
    for (NSInteger i = 0; i < _binCount - 1; i++) {
        CGFloat capI = maxHeight * _maxProfile[i];
        CGFloat capN = maxHeight * _maxProfile[i + 1];
        // Gently trim if user lowered maxDriftHeight slider
        if (_heights[i] > capI) _heights[i] = capI;
        if (_heights[i + 1] > capN) _heights[i + 1] = capN;

        CGFloat diff = _heights[i] - _heights[i + 1];
        if (diff > maxSlope) {
            CGFloat t = (diff - maxSlope) * 0.22;
            _heights[i] -= t;
            _heights[i + 1] = MIN(capN, _heights[i + 1] + t);
        } else if (diff < -maxSlope) {
            CGFloat t = (-diff - maxSlope) * 0.22;
            _heights[i + 1] -= t;
            _heights[i] = MIN(capI, _heights[i] + t);
        }
    }
}

- (CGFloat)profileFactorAtBin:(NSInteger)idx {
    if (!_maxProfile || idx < 0 || idx >= _binCount) return 0.7;
    return _maxProfile[idx];
}

- (void)shedFraction:(CGFloat)fraction
            velocity:(CGVector)vel
            windowID:(NSInteger)winID
             onClump:(void (^)(SnowFlake clump))clumpBlock {
    CGFloat f = MIN(1.0, MAX(0.05, fraction));
    CGFloat baseVx = MAX(-95.0, MIN(95.0, vel.dx * 0.10));

    // Break off natural contiguous sections/chunks instead of shrinking the whole drift uniformly!
    uint32_t breakSeed = arc4random();
    for (NSInteger i = 0; i < _binCount; i++) {
        CGFloat h = _heights[i];
        if (h <= 0.0) continue;

        // Organic patchiness: when f < 0.9, some contiguous sections break clean off while neighbors hang on briefly
        CGFloat localBreak = f;
        if (f < 0.90) {
            CGFloat patch = smoothNoise1D((CGFloat)i * 0.085, breakSeed);
            if (patch < (1.0 - f) * 0.65) {
                continue; // This section clings to the window until the next shake!
            }
            localBreak = MIN(1.0, f * (0.75 + patch * 0.85));
        }

        CGFloat removed = (localBreak >= 0.78) ? h : (h * localBreak);
        CGFloat remaining = h - removed;
        if (remaining < 1.8 || localBreak >= 0.78) {
            removed = h;
            remaining = 0.0;
            _heights[i] = 0.0;
        } else {
            _heights[i] = remaining;
        }

        if (clumpBlock && removed > 0.6) {
            // 1. Thick snow breaks off into heavy irregular tumbling snow slabs/chunks (NOT round balls!)
            if (h > 16.0 && removed > 4.5 && (i % 8 == 0) && randUnit() < 0.80) {
                CGFloat x = _originX + (CGFloat)i * _binWidth;
                CGFloat y = _baseY - (remaining + removed * 0.50);
                CGFloat slabR = MIN(15.0, 7.6 + h * 0.10 + randRange(-1.0, 1.8));
                CGFloat vx = baseVx * 0.8 + randRange(-18.0, 18.0);
                CGFloat vy = randRange(24.0, 70.0); // Slides DOWN off the ledge!
                clumpBlock(makeSnowParticle(x, y, vx, vy, slabR, FlakeKindClod, winID));
            }

            // 2. Varied ragged snow chunks sliding downward + soft lingering powder mist (strided for 60 FPS)
            if ((i & 1) == 0) {
                NSInteger layers = (removed > 16.0) ? 2 : 1;
                for (NSInteger L = 0; L < layers; L++) {
                    CGFloat fracY = ((CGFloat)L + randUnit()) / (CGFloat)layers;
                    CGFloat y = _baseY - (remaining + removed * fracY);
                    CGFloat x = _originX + (CGFloat)i * _binWidth + randRange(-3.5, 3.5);
                    BOOL isPowder = (L > 0 && randUnit() < 0.45);
                    FlakeKind kind = isPowder ? FlakeKindPowder : FlakeKindClod;
                    CGFloat r = isPowder
                        ? randRange(1.8, 3.2)
                        : MIN(8.6, 4.0 + MIN(removed, 24.0) * 0.18 + randRange(-0.5, 1.4));
                    CGFloat spread = isPowder ? 34.0 : 16.0;
                    CGFloat vx = baseVx + randRange(-spread, spread);
                    // Pure natural downward gravity drop (no popcorn bounce upward!)
                    CGFloat vy = isPowder ? randRange(2.0, 32.0) : randRange(24.0, 75.0);
                    clumpBlock(makeSnowParticle(x, y, vx, vy, r, kind, winID));
                }
            }
        }
    }
}

- (CGFloat)brushAtCursor:(CGPoint)cursorPos
          cursorVelocity:(CGVector)cursorVel
             brushRadius:(CGFloat)brushRadius
                windowID:(NSInteger)winID
                 onClump:(void (^)(SnowFlake clump))clumpBlock {
    if (cursorPos.y > _baseY + brushRadius || cursorPos.y < _baseY - 210.0 - brushRadius) return 0.0;
    if (cursorPos.x < _originX - brushRadius || cursorPos.x > _originX + _width + brushRadius) return 0.0;

    CGFloat speed = hypot(cursorVel.dx, cursorVel.dy);
    if (speed <= 25.0) return 0.0;

    NSInteger startBin = MAX(0, (NSInteger)((cursorPos.x - brushRadius - _originX) / _binWidth));
    NSInteger endBin = MIN(_binCount - 1, (NSInteger)((cursorPos.x + brushRadius - _originX) / _binWidth));
    if (startBin > endBin) return 0.0;

    CGFloat totalCarved = 0.0;
    for (NSInteger i = startBin; i <= endBin; i++) {
        CGFloat h = _heights[i];
        if (h <= 0.8) continue;
        CGFloat bx = _originX + (CGFloat)i * _binWidth;
        CGFloat topY = _baseY - h;
        CGFloat dx = bx - cursorPos.x;
        CGFloat clampedY = MAX(topY, MIN(_baseY, cursorPos.y));
        CGFloat dy = clampedY - cursorPos.y;
        CGFloat dist = hypot(dx, dy);

        if (dist < brushRadius) {
            CGFloat strength = (1.0 - dist / brushRadius) * MIN(1.0, speed / 350.0);
            CGFloat carve = MIN(h, MAX(1.5, h * strength * 0.85));
            CGFloat remaining = h - carve;
            _heights[i] = (remaining < 1.2) ? 0.0 : remaining;
            totalCarved += carve;

            if (clumpBlock && carve > 1.0 && (arc4random() & 1) == 0) {
                BOOL isPowder = (randUnit() < 0.62);
                CGFloat vx = cursorVel.dx * (isPowder ? randRange(0.18, 0.34) : randRange(0.24, 0.42)) + randRange(-24.0, 24.0);
                CGFloat vy = cursorVel.dy * 0.18 - (isPowder ? randRange(18.0, 58.0) : randRange(12.0, 42.0));
                CGFloat r = isPowder ? randRange(1.4, 2.7) : MIN(4.8, 2.6 + carve * 0.14);
                SnowFlake c = makeClump(bx, _baseY - h * randRange(0.35, 0.85), vx, vy, r, winID);
                if (isPowder) c.alpha = randRange(0.42, 0.76);
                clumpBlock(c);
            }
        }
    }
    return totalCarved;
}

@end

@implementation SnowPhysics {
    SnowFlake *_flakes;
    NSInteger _flakeCount;
    NSInteger _flakeCapacity;
    NSInteger _clumpCount;
    CGPoint _lastMouse;
    BOOL _hasLastMouse;
    NSInteger _relaxCounter;
    uint64_t _driftVersion;
    BOOL _urgentStaticDirty;
}

static const NSInteger kMaxClumps = 900;

- (instancetype)initWithBounds:(CGSize)bounds {
    self = [super init];
    if (self) {
        _bounds = bounds;
        _flakeCapacity = 1024;
        _flakes = (SnowFlake *)malloc((size_t)_flakeCapacity * sizeof(SnowFlake));
        _flakeCount = 0;
        _clumpCount = 0;
        _windowDrifts = [NSMutableDictionary dictionary];
        _orderedWindowIDs = @[];

        HorizontalSpan full = { 0, bounds.width };
        _bottomDrift = [[SnowDrift alloc] initWithOriginX:0
                                                    baseY:bounds.height
                                                    width:bounds.width
                                             visibleSpans:@[ [NSValue valueWithBytes:&full objCType:@encode(HorizontalSpan)] ]
                                            isWindowDrift:NO];
    }
    return self;
}

- (void)dealloc {
    free(_flakes);
}

- (SnowFlake *)flakes { return _flakes; }
- (NSInteger)flakeCount { return _flakeCount; }
- (NSInteger)clumpCount { return _clumpCount; }
- (uint64_t)driftVersion { return _driftVersion; }
- (BOOL)urgentStaticDirty { return _urgentStaticDirty; }
- (void)consumeUrgentStaticDirty { _urgentStaticDirty = NO; }

- (void)setFullscreenNoAccumulation:(BOOL)fullscreenNoAccumulation {
    if (_fullscreenNoAccumulation == fullscreenNoAccumulation) return;
    _fullscreenNoAccumulation = fullscreenNoAccumulation;
    if (fullscreenNoAccumulation) {
        BOOL hadDrifts = (_windowDrifts.count > 0 || _orderedWindowIDs.count > 0 || [_bottomDrift maxCurrentHeight] > 0.01);
        [_windowDrifts removeAllObjects];
        _orderedWindowIDs = @[];
        [_bottomDrift clear];
        if (hadDrifts) {
            _driftVersion++;
            _urgentStaticDirty = YES;
        }
    }
}

- (void)appendFlake:(SnowFlake)f {
    if (f.isClump && _clumpCount >= kMaxClumps) return;
    if (_flakeCount >= _flakeCapacity) {
        _flakeCapacity *= 2;
        _flakes = (SnowFlake *)realloc(_flakes, (size_t)_flakeCapacity * sizeof(SnowFlake));
    }
    _flakes[_flakeCount++] = f;
    if (f.isClump) _clumpCount++;
}

- (void)removeFlakeAtIndex:(NSInteger)idx {
    if (_flakes[idx].isClump) _clumpCount--;
    _flakes[idx] = _flakes[_flakeCount - 1];
    _flakeCount--;
}

- (SnowFlake)spawnAmbientFlakeRandomY:(BOOL)randomY settings:(SnowSettings *)settings {
    CGFloat depth = randUnit(); // 0 = far background, 1 = crisp foreground
    CGFloat baseR = 1.4 + depth * 3.0;
    CGFloat radius = baseR * (CGFloat)settings.flakeSize;
    CGFloat speed = (28.0 + depth * 64.0) * (0.75 + 0.25 * (CGFloat)settings.flakeSize);
    CGFloat alpha = 0.36 + depth * 0.60;

    // Mix realistic flake shapes by depth: far = soft bokeh, mid = fluffy tufts, near = rotating 6-point crystals!
    FlakeKind kind = FlakeKindBokeh;
    if (depth > 0.66) {
        kind = FlakeKindCrystal;
    } else if (depth > 0.30) {
        kind = FlakeKindTuft;
    }

    SnowFlake f;
    f.x = randRange(0.0, MAX(1.0, _bounds.width));
    f.y = randomY ? randRange(0.0, MAX(1.0, _bounds.height)) : randRange(-30.0, -4.0);
    f.vx = (CGFloat)settings.wind * 60.0;
    f.vy = speed;
    f.radius = radius;
    f.alpha = alpha;
    f.phase = randRange(0.0, (CGFloat)(M_PI * 2.0));
    f.swaySpeed = randRange(0.8, 2.2);
    f.swayAmp = randRange(12.0, 38.0) * (0.5 + depth * 0.5);
    f.angle = randRange(0.0, (CGFloat)(M_PI * 2.0));
    f.spin = (kind == FlakeKindCrystal) ? randRange(-1.6, 1.6) : randRange(-0.9, 0.9);
    f.kind = kind;
    f.variant = 0;
    f.isClump = NO;
    f.ignoreWindowID = 0;
    f.ignoreTimer = 0.0;
    return f;
}

- (void)updateWindows:(NSArray<TrackedWindow *> *)tracked
       disappearedIDs:(NSArray<NSNumber *> *)disappearedIDs
             settings:(SnowSettings *)settings {
    __weak typeof(self) weakSelf = self;
    void (^addClump)(SnowFlake) = ^(SnowFlake c) {
        [weakSelf appendFlake:c];
    };

    if (_fullscreenNoAccumulation) {
        BOOL hadDrifts = (_windowDrifts.count > 0 || _orderedWindowIDs.count > 0 || [_bottomDrift maxCurrentHeight] > 0.01);
        [_windowDrifts removeAllObjects];
        _orderedWindowIDs = @[];
        [_bottomDrift clear];
        if (hadDrifts) {
            _driftVersion++;
            _urgentStaticDirty = YES;
        }
        return;
    }

    for (NSNumber *idNum in disappearedIDs) {
        SnowDrift *drift = _windowDrifts[idNum];
        if (drift) {
            [drift shedFraction:1.0 velocity:CGVectorMake(0, 0) windowID:0 onClump:addClump];
            [_windowDrifts removeObjectForKey:idNum];
            _driftVersion++;
            _urgentStaticDirty = YES;
        }
    }

    if (!settings.accumulateOnWindows) {
        if (_windowDrifts.count > 0) {
            for (SnowDrift *drift in _windowDrifts.allValues) {
                [drift shedFraction:1.0 velocity:CGVectorMake(0, 0) windowID:0 onClump:addClump];
            }
            [_windowDrifts removeAllObjects];
            _driftVersion++;
            _urgentStaticDirty = YES;
        }
        _orderedWindowIDs = @[];
        return;
    }

    NSMutableArray<NSNumber *> *ordered = [NSMutableArray arrayWithCapacity:tracked.count];
    NSMutableSet<NSNumber *> *activeIDs = [NSMutableSet setWithCapacity:tracked.count];
    BOOL orderChanged = (tracked.count != _orderedWindowIDs.count);
    for (NSUInteger idx = 0; idx < tracked.count; idx++) {
        TrackedWindow *win = tracked[idx];
        NSNumber *idNum = @(win.windowID);
        [ordered addObject:idNum];
        [activeIDs addObject:idNum];
        if (!orderChanged && ![_orderedWindowIDs[idx] isEqualToNumber:idNum]) {
            orderChanged = YES;
        }

        SnowDrift *drift = _windowDrifts[idNum];
        if (drift) {
            CGFloat newWidth = MAX(8.0, win.rect.size.width);
            BOOL moved = (fabs(drift.originX - win.rect.origin.x) > 0.5 ||
                          fabs(drift.baseY - win.rect.origin.y) > 0.5 ||
                          fabs(drift.width - newWidth) > 0.5 ||
                          drift.visibleSpans.count != win.visibleTopSpans.count);
            if (!moved && drift.visibleSpans.count > 0) {
                for (NSUInteger s = 0; s < drift.visibleSpans.count; s++) {
                    HorizontalSpan a, b;
                    [drift.visibleSpans[s] getValue:&a];
                    [win.visibleTopSpans[s] getValue:&b];
                    if (fabs(a.startX - b.startX) > 0.5 || fabs(a.endX - b.endX) > 0.5) {
                        moved = YES;
                        break;
                    }
                }
            }
            NSInteger newBins = MAX(2, (NSInteger)ceil(newWidth / drift.binWidth) + 1);
            [drift resizeBinsTo:newBins onDropped:addClump];
            drift.originX = win.rect.origin.x;
            drift.baseY = win.rect.origin.y;
            drift.width = newWidth;
            drift.visibleSpans = win.visibleTopSpans;
            if (moved) {
                _driftVersion++;
                _urgentStaticDirty = YES;
            }
        } else {
            drift = [[SnowDrift alloc] initWithOriginX:win.rect.origin.x
                                                 baseY:win.rect.origin.y
                                                 width:win.rect.size.width
                                          visibleSpans:win.visibleTopSpans
                                         isWindowDrift:YES];
            _windowDrifts[idNum] = drift;
            _driftVersion++;
            _urgentStaticDirty = YES;
        }

        if (win.shakeImpulse > 0.10 && [drift maxCurrentHeight] > 0.4) {
            // Smooth cascading avalanche off shaken windows onto lower windows & screen bottom
            CGFloat fraction = MIN(0.72, 0.22 + win.shakeImpulse * 0.52);
            if ([drift maxCurrentHeight] <= 8.0 && win.shakeImpulse > 0.55) {
                fraction = 1.0;
            }
            [drift shedFraction:fraction velocity:win.velocity windowID:win.windowID onClump:addClump];
            _driftVersion++;
            _urgentStaticDirty = YES;
        }
    }

    // Defense-in-depth: shed and remove any orphaned drift not present in tracked (prevents floating snow!)
    NSArray<NSNumber *> *existingKeys = [_windowDrifts allKeys];
    for (NSNumber *key in existingKeys) {
        if (![activeIDs containsObject:key]) {
            SnowDrift *orphan = _windowDrifts[key];
            if (orphan) {
                [orphan shedFraction:1.0 velocity:CGVectorMake(0, 0) windowID:0 onClump:addClump];
                [_windowDrifts removeObjectForKey:key];
                _driftVersion++;
                _urgentStaticDirty = YES;
            }
        }
    }

    if (orderChanged) {
        _driftVersion++;
        _urgentStaticDirty = YES;
    }
    _orderedWindowIDs = ordered;
}

- (void)shakeAllSnow {
    __weak typeof(self) weakSelf = self;
    void (^addClump)(SnowFlake) = ^(SnowFlake c) {
        [weakSelf appendFlake:c];
    };

    for (NSNumber *idNum in _windowDrifts) {
        SnowDrift *drift = _windowDrifts[idNum];
        [drift shedFraction:1.0 velocity:CGVectorMake(randRange(-80, 80), -60) windowID:idNum.integerValue onClump:addClump];
    }
    [_bottomDrift shedFraction:1.0 velocity:CGVectorMake(0, -160) windowID:0 onClump:addClump];
    _driftVersion++;
    _urgentStaticDirty = YES;
}

- (void)shakeUpperWindowsToBottom {
    __weak typeof(self) weakSelf = self;
    void (^addFallingClump)(SnowFlake) = ^(SnowFlake c) {
        c.ignoreWindowID = kIgnoreUpperWindowsID;
        c.ignoreTimer = 4.0;
        // Fall cleanly downward to Dock & screen bottom with matching snow volume
        c.vy = MAX(55.0, fabs(c.vy) + randRange(25.0, 75.0));
        [weakSelf appendFlake:c];
    };

    BOOL anyShaken = NO;
    for (NSNumber *idNum in _windowDrifts) {
        if (idNum.integerValue == kDockWindowID) continue; // Dock is plowed directly by the bottom snowplow!
        SnowDrift *drift = _windowDrifts[idNum];
        if (!drift || [drift maxCurrentHeight] < 0.8) continue;
        [drift shedFraction:1.0 velocity:CGVectorMake(randRange(-28, 28), 45) windowID:kIgnoreUpperWindowsID onClump:addFallingClump];
        anyShaken = YES;
    }
    if (anyShaken) {
        _driftVersion++;
        _urgentStaticDirty = YES;
    }
}

- (void)clearAllSnow {
    for (SnowDrift *drift in _windowDrifts.allValues) {
        [drift clear];
    }
    [_bottomDrift clear];
    NSInteger i = _flakeCount - 1;
    while (i >= 0) {
        if (_flakes[i].isClump) {
            [self removeFlakeAtIndex:i];
        }
        i--;
    }
    _driftVersion++;
    _urgentStaticDirty = YES;
}

- (void)spawnClumpAt:(CGPoint)pos velocity:(CGVector)vel size:(CGFloat)size ignoreWindowID:(NSInteger)winID {
    [self appendFlake:makeClump(pos.x, pos.y, vel.dx, vel.dy, size, winID)];
}

- (CGFloat)plowDrift:(SnowDrift *)drift atX:(CGFloat)x width:(CGFloat)w direction:(CGFloat)dir windowID:(NSInteger)winID {
    if (!drift) return 0.0;
    CGFloat *heights = drift.heights;
    NSInteger binCount = drift.binCount;
    CGFloat binW = drift.binWidth;
    NSInteger startBin = MAX(0, (NSInteger)floor((x - w * 0.5 - drift.originX) / binW));
    NSInteger endBin = MIN(binCount - 1, (NSInteger)ceil((x + w * 0.5 - drift.originX) / binW));
    if (startBin > endBin) return 0.0;

    CGFloat clearedTotal = 0.0;
    for (NSInteger i = startBin; i <= endBin; i++) {
        CGFloat h = heights[i];
        if (h > 0.2) {
            clearedTotal += h;
            heights[i] = 0.0;
            if (h > 0.8 && (arc4random() % 2 == 0)) {
                CGFloat bx = drift.originX + (CGFloat)i * binW;
                CGFloat by = drift.baseY - h * randRange(0.2, 0.9);
                BOOL isPowder = (randUnit() < 0.60);
                CGFloat vx = dir * (isPowder ? randRange(55.0, 135.0) : randRange(80.0, 165.0)) + randRange(-14.0, 14.0);
                CGFloat vy = -(isPowder ? randRange(55.0, 125.0) : randRange(75.0, 145.0));
                CGFloat r = isPowder ? randRange(1.5, 2.8) : MIN(5.0, 2.6 + h * 0.13);
                SnowFlake c = makeClump(bx, by, vx, vy, r, winID);
                if (isPowder) c.alpha = randRange(0.45, 0.78);
                [self appendFlake:c];
            }
        }
    }
    if (clearedTotal > 0.0) {
        _driftVersion++;
        _urgentStaticDirty = YES;
    }
    return clearedTotal;
}

- (CGFloat)scoopSnowAt:(CGPoint)pt radius:(CGFloat)radius {
    CGFloat totalScooped = 0.0;
    NSMutableArray<SnowDrift *> *drifts = [NSMutableArray arrayWithArray:_windowDrifts.allValues];
    [drifts addObject:_bottomDrift];

    for (SnowDrift *drift in drifts) {
        if (pt.y > drift.baseY + radius + 12.0 || pt.y < drift.baseY - 180.0 - radius) continue;
        if (pt.x < drift.originX - radius || pt.x > drift.originX + drift.width + radius) continue;
        NSInteger startBin = MAX(0, (NSInteger)((pt.x - radius - drift.originX) / drift.binWidth));
        NSInteger endBin = MIN(drift.binCount - 1, (NSInteger)((pt.x + radius - drift.originX) / drift.binWidth));
        if (startBin > endBin) continue;

        CGFloat *heights = drift.heights;
        for (NSInteger i = startBin; i <= endBin; i++) {
            CGFloat h = heights[i];
            if (h <= 0.4) continue;
            CGFloat bx = drift.originX + (CGFloat)i * drift.binWidth;
            CGFloat topY = drift.baseY - h;
            CGFloat clampedY = MAX(topY, MIN(drift.baseY, pt.y));
            CGFloat dist = hypot(bx - pt.x, clampedY - pt.y);
            if (dist < radius) {
                CGFloat take = MIN(h, (1.0 - dist / radius) * 3.2);
                heights[i] = (h - take < 0.8) ? 0.0 : (h - take);
                totalScooped += take;
            }
        }
    }
    if (totalScooped > 0.0) {
        _driftVersion++;
        _urgentStaticDirty = YES;
    }
    return totalScooped;
}

- (void)applyTornadoAtX:(CGFloat)tx radius:(CGFloat)radius dt:(CGFloat)dt {
    // 1. Violently swirl & fling falling snowflakes & clumps in the blizzard vortex!
    for (NSInteger i = 0; i < _flakeCount; i++) {
        CGFloat dx = _flakes[i].x - tx;
        CGFloat heightFrac = 1.0 - (_flakes[i].y / MAX(1.0, _bounds.height));
        CGFloat funnelW = radius * (0.55 + 1.35 * heightFrac);
        if (fabs(dx) < funnelW * 2.1) {
            CGFloat pull = (1.0 - fabs(dx) / (funnelW * 2.1));
            CGFloat swirlDir = sin(_flakes[i].y * 0.055 + _flakes[i].phase * 2.0);
            _flakes[i].vx += (-dx * 11.0 + swirlDir * 680.0) * pull * dt;
            _flakes[i].vy += (-640.0 * pull) * dt;
            _flakes[i].vy = MAX(-520.0, _flakes[i].vy);
        }
    }

    // 2. Rip snow off the bottom drift and every window drift the tornado sweeps across!
    NSMutableArray<SnowDrift *> *drifts = [NSMutableArray arrayWithArray:_windowDrifts.allValues];
    [drifts addObject:_bottomDrift];

    for (SnowDrift *drift in drifts) {
        if (tx < drift.originX - radius || tx > drift.originX + drift.width + radius) continue;
        NSInteger startBin = MAX(0, (NSInteger)((tx - radius * 0.85 - drift.originX) / drift.binWidth));
        NSInteger endBin = MIN(drift.binCount - 1, (NSInteger)((tx + radius * 0.85 - drift.originX) / drift.binWidth));
        if (startBin > endBin) continue;

        CGFloat *heights = drift.heights;
        for (NSInteger i = startBin; i <= endBin; i++) {
            CGFloat h = heights[i];
            if (h > 0.5) {
                CGFloat suck = MIN(h, 68.0 * dt);
                heights[i] = (h - suck < 1.0) ? 0.0 : (h - suck);
                _driftVersion++;
                _urgentStaticDirty = YES;
                if (randUnit() < 0.48) {
                    CGFloat bx = drift.originX + (CGFloat)i * drift.binWidth;
                    CGFloat side = (bx < tx ? -1.0 : 1.0);
                    CGFloat vx = side * randRange(180.0, 420.0) + randRange(-80.0, 80.0);
                    CGFloat vy = -randRange(240.0, 540.0);
                    [self appendFlake:makeClump(bx, drift.baseY - h * randRange(0.2, 0.9), vx, vy, randRange(2.5, 6.8), 0)];
                }
            }
        }
    }

    // 3. Also inject swirling blizzard snow directly into the funnel so it always looks dense!
    for (int k = 0; k < 5; k++) {
        CGFloat u = randUnit();
        CGFloat y = _bounds.height * (1.0 - u * 0.95);
        CGFloat w = radius * (0.35 + 1.1 * u);
        CGFloat x = tx + randRange(-w, w);
        CGFloat vx = (randUnit() < 0.5 ? -1.0 : 1.0) * randRange(220.0, 480.0);
        CGFloat vy = -randRange(140.0, 340.0);
        [self appendFlake:makeClump(x, y, vx, vy, randRange(2.2, 5.4), 0)];
    }
}

- (void)triggerSnowExplosionWithSettings:(SnowSettings *)settings {
    CGFloat cx = _bounds.width * 0.5;
    CGFloat cy = _bounds.height * 0.45;
    CGFloat maxH = MAX(28.0, (CGFloat)settings.maxDriftHeight);

    // 1. Blast hundreds of snow clumps outward in 360°!
    for (NSInteger i = 0; i < 420; i++) {
        CGFloat ang = randRange(0.0, (CGFloat)(M_PI * 2.0));
        CGFloat spd = randRange(160.0, 680.0);
        CGFloat r = randRange(2.6, 7.8);
        [self appendFlake:makeClump(cx + cos(ang) * randRange(0, 30),
                                    cy + sin(ang) * randRange(0, 30),
                                    cos(ang) * spd,
                                    sin(ang) * spd - 90.0,
                                    r,
                                    0)];
    }

    if (_fullscreenNoAccumulation) {
        return;
    }

    // 2. Blanket EVERY visible window, the Dock, and the screen bottom with organic varied snow!
    for (SnowDrift *drift in _windowDrifts.allValues) {
        CGFloat *heights = drift.heights;
        for (NSInteger i = 1; i < drift.binCount - 1; i++) {
            CGFloat x = drift.originX + (CGFloat)i * drift.binWidth;
            if (![drift isVisibleAtScreenX:x]) continue;
            CGFloat localMax = maxH * [drift profileFactorAtBin:i];
            CGFloat add = localMax * randRange(0.55, 0.92);
            heights[i] = MIN(localMax, MAX(heights[i] + add * 0.55, add));
        }
    }

    CGFloat botMax = maxH * 1.45;
    CGFloat *bHeights = _bottomDrift.heights;
    for (NSInteger i = 0; i < _bottomDrift.binCount; i++) {
        CGFloat localMax = botMax * [_bottomDrift profileFactorAtBin:i];
        CGFloat add = localMax * randRange(0.55, 0.90);
        bHeights[i] = MIN(localMax, MAX(bHeights[i] + add * 0.55, add));
    }
    _driftVersion++;
    _urgentStaticDirty = YES;
}

- (void)stepWithDeltaTime:(CGFloat)dt
               mouseLocal:(CGPoint)mouseLocal
                 hasMouse:(BOOL)hasMouse
                 settings:(SnowSettings *)settings {
    CGFloat clampedDt = MIN(0.05, MAX(0.001, dt));

    if (!settings.showSnow) {
        // Keep window geometry/spans tracked for garlands & desktop cat, just clear any snow off them!
        BOOL hadSnow = (_flakeCount > 0 || [_bottomDrift maxCurrentHeight] > 0.1);
        if (!hadSnow) {
            for (SnowDrift *d in _windowDrifts.allValues) {
                if ([d maxCurrentHeight] > 0.1) { hadSnow = YES; break; }
            }
        }
        if (hadSnow) {
            [self clearAllSnow];
            _flakeCount = 0;
            _clumpCount = 0;
        }
        return;
    }

    // 1. Maintain target ambient snowflake count (scaled smoothly by screen area without overloading 5K displays)
    CGFloat areaScale = MAX(0.85, MIN(1.85, (_bounds.width * _bounds.height) / (1512.0 * 982.0)));
    NSInteger targetFlakes = (settings.isEnabled && settings.showSnow && settings.intensity > 0.5) ? (NSInteger)round(settings.intensity * areaScale) : 0;
    NSInteger currentAmbient = _flakeCount - _clumpCount;

    if (targetFlakes == 0 && currentAmbient > 0) {
        // Instant clean removal when Snow is turned off -> Metal GPU sleeps at 0% immediately!
        NSInteger idx = _flakeCount - 1;
        while (idx >= 0) {
            if (!_flakes[idx].isClump) {
                [self removeFlakeAtIndex:idx];
            }
            idx--;
        }
    } else if (currentAmbient < targetFlakes) {
        NSInteger toSpawn = MIN(26, targetFlakes - currentAmbient);
        for (NSInteger k = 0; k < toSpawn; k++) {
            [self appendFlake:[self spawnAmbientFlakeRandomY:(currentAmbient < 40) settings:settings]];
        }
    } else if (currentAmbient > targetFlakes + 15) {
        NSInteger toRemove = MIN(12, currentAmbient - targetFlakes);
        NSInteger idx = _flakeCount - 1;
        while (idx >= 0 && toRemove > 0) {
            if (!_flakes[idx].isClump) {
                [self removeFlakeAtIndex:idx];
                toRemove--;
            }
            idx--;
        }
    }

    // 2. Cursor velocity & drift brushing
    CGVector cursorVel = CGVectorMake(0, 0);
    if (hasMouse) {
        if (_hasLastMouse) {
            cursorVel = CGVectorMake((mouseLocal.x - _lastMouse.x) / clampedDt,
                                     (mouseLocal.y - _lastMouse.y) / clampedDt);
        }
        _lastMouse = mouseLocal;
        _hasLastMouse = YES;

        CGFloat mSpeed = hypot(cursorVel.dx, cursorVel.dy);
        if (!_fullscreenNoAccumulation && settings.cursorInteraction && mSpeed > 30.0) {
            __weak typeof(self) weakSelf = self;
            void (^addClump)(SnowFlake) = ^(SnowFlake c) {
                [weakSelf appendFlake:c];
            };
            CGFloat brushed = 0.0;
            for (NSNumber *idNum in _orderedWindowIDs) {
                SnowDrift *drift = _windowDrifts[idNum];
                if (drift) {
                    brushed += [drift brushAtCursor:mouseLocal cursorVelocity:cursorVel brushRadius:34.0 windowID:idNum.integerValue onClump:addClump];
                }
            }
            if (settings.accumulateOnBottom) {
                brushed += [_bottomDrift brushAtCursor:mouseLocal cursorVelocity:cursorVel brushRadius:40.0 windowID:0 onClump:addClump];
            }
            if (brushed > 0.0) {
                _driftVersion++;
                _urgentStaticDirty = YES;
            }
        }
    } else {
        _hasLastMouse = NO;
    }

    // 3. Step all flakes (powerful diagonal gusts when wind is strong / Blizzard!)
    CGFloat absWind = fabs((CGFloat)settings.wind);
    CGFloat windBoost = (absWind > 0.65) ? (1.0 + (absWind - 0.65) * 2.8) : 1.0;
    CGFloat windForce = (CGFloat)settings.wind * 95.0 * windBoost;
    CGFloat stormSpeedMult = (absWind > 0.65) ? (1.0 + (absWind - 0.65) * 1.65) : 1.0;
    CGFloat maxDrift = (CGFloat)settings.maxDriftHeight;
    CGFloat cursorSpeed = hypot(cursorVel.dx, cursorVel.dy);
    BOOL doCursorWake = (hasMouse && settings.cursorInteraction && cursorSpeed > 40.0);

    // Pre-cache active window drifts in a fast C stack array (zero NSDictionary lookups inside the flake loop!)
    __unsafe_unretained SnowDrift *cachedDrifts[32];
    NSInteger cachedWinIDs[32];
    CGFloat cachedMinX[32], cachedMaxX[32], cachedBaseY[32];
    NSInteger cachedCount = 0;
    BOOL allowWindowAccum = (!_fullscreenNoAccumulation && settings.accumulateOnWindows);
    BOOL allowBottomAccum = (!_fullscreenNoAccumulation && settings.accumulateOnBottom);
    if (allowWindowAccum) {
        for (NSNumber *idNum in _orderedWindowIDs) {
            if (cachedCount >= 32) break;
            SnowDrift *d = _windowDrifts[idNum];
            if (!d) continue;
            cachedDrifts[cachedCount] = d;
            cachedWinIDs[cachedCount] = idNum.integerValue;
            cachedMinX[cachedCount] = d.originX + 4.0;
            cachedMaxX[cachedCount] = d.originX + d.width - 4.0;
            cachedBaseY[cachedCount] = d.baseY;
            cachedCount++;
        }
    }

    NSInteger i = _flakeCount - 1;
    while (i >= 0) {
        SnowFlake f = _flakes[i];
        CGFloat prevY = f.y;

        if (f.ignoreTimer > 0.0) {
            f.ignoreTimer = MAX(0.0, f.ignoreTimer - clampedDt);
            if (f.ignoreTimer == 0.0) f.ignoreWindowID = 0;
        }

        if (f.isClump) {
            // Realistic aerodynamics per snow particle type:
            // Powder floats softly; irregular clods tumble; heavy snowballs plummet & trail mist!
            CGFloat gravity, termVy, airDrag;
            if (f.kind == FlakeKindSnowball) {
                gravity = 520.0;
                termVy = 540.0;
                airDrag = 0.85;
                // Trail fine snow dust behind falling snowballs!
                if (randUnit() < 0.35 && _clumpCount < kMaxClumps - 20) {
                    [self appendFlake:makeSnowParticle(f.x + randRange(-f.radius * 0.5, f.radius * 0.5),
                                                       f.y - f.radius * 0.4,
                                                       f.vx * 0.25 + randRange(-20, 20),
                                                       randRange(-15, 25),
                                                       randRange(1.5, 2.6),
                                                       FlakeKindPowder,
                                                       f.ignoreWindowID)];
                }
            } else if (f.kind == FlakeKindPowder) {
                gravity = 95.0;
                termVy = 78.0;
                airDrag = 5.2;
            } else {
                // Irregular snow clod/slab
                CGFloat sizeNorm = MIN(1.0, MAX(0.0, (f.radius - 2.0) / 5.0));
                gravity = 220.0 + sizeNorm * 220.0;
                termVy  = 180.0 + sizeNorm * 240.0;
                airDrag = 3.0   - sizeNorm * 1.6;
            }

            f.phase += f.swaySpeed * clampedDt;
            f.angle += f.spin * clampedDt;
            CGFloat flutter = sin(f.phase) * (f.kind == FlakeKindPowder ? 34.0 : (f.kind == FlakeKindClod ? 14.0 : 4.0));

            f.vy += gravity * clampedDt;
            if (f.vy > termVy) {
                f.vy += (termVy - f.vy) * MIN(1.0, clampedDt * airDrag);
            }
            CGFloat windWeight = (f.kind == FlakeKindPowder) ? 0.95 : ((f.kind == FlakeKindClod) ? 0.45 : 0.15);
            CGFloat targetVx = windForce * windWeight + flutter;
            f.vx += (targetVx - f.vx) * MIN(1.0, clampedDt * airDrag);

            f.x += f.vx * clampedDt;
            f.y += f.vy * clampedDt;
        } else {
            f.phase += f.swaySpeed * clampedDt;
            f.angle += f.spin * clampedDt;
            CGFloat sway = sin(f.phase) * f.swayAmp;
            f.vx += (windForce + sway - f.vx) * MIN(1.0, clampedDt * 3.0);
            // Smoothly restore downward fall speed if lifted upward by tornado or cursor wake!
            CGFloat targetVy = 32.0 + f.radius * 14.0;
            if (f.vy < targetVy * 0.65 || f.vy > targetVy * 2.2) {
                f.vy += (targetVy - f.vy) * MIN(1.0, clampedDt * 2.4);
            }
            f.x += f.vx * clampedDt;
            f.y += f.vy * stormSpeedMult * clampedDt;
        }

        if (doCursorWake) {
            CGFloat dx = f.x - mouseLocal.x;
            CGFloat dy = f.y - mouseLocal.y;
            CGFloat distSq = dx * dx + dy * dy;
            if (distSq < 65.0 * 65.0 && distSq > 1.0) {
                CGFloat dist = sqrt(distSq);
                CGFloat push = (1.0 - dist / 65.0) * MIN(1.0, cursorSpeed / 500.0);
                f.vx += (cursorVel.dx * 0.35 + (dx / dist) * 60.0) * push * clampedDt * 6.0;
                f.vy += (cursorVel.dy * 0.25 + (dy / dist) * 40.0) * push * clampedDt * 4.0;
            }
        }

        if (!f.isClump) {
            if (f.x < -12.0) f.x = _bounds.width + 10.0;
            else if (f.x > _bounds.width + 12.0) f.x = -10.0;
        }

        BOOL landed = NO;
        if (cachedCount > 0 && f.vy > 0.0) {
            for (NSInteger w = 0; w < cachedCount; w++) {
                NSInteger winID = cachedWinIDs[w];
                if (f.ignoreWindowID == winID) continue;
                if (f.ignoreWindowID == kIgnoreUpperWindowsID && winID != kDockWindowID) continue;
                if (f.x >= cachedMinX[w] && f.x <= cachedMaxX[w]) {
                    CGFloat baseY = cachedBaseY[w];
                    if (prevY > baseY + 4.0 || f.y > baseY + 22.0) continue;
                    SnowDrift *drift = cachedDrifts[w];
                    CGFloat currentH = [drift heightAtScreenX:f.x];
                    CGFloat surfaceY = baseY - currentH;
                    // Swept vertical check so fast-falling shaken snow clumps NEVER tunnel through lower windows!
                    if (f.y >= surfaceY - 1.5) {
                        if ([drift isVisibleAtScreenX:f.x]) {
                            CGFloat stickChance = (baseY < 75.0) ? 0.16 : 0.48;
                            if (f.isClump || randUnit() < stickChance) {
                                CGFloat amt = (f.kind == FlakeKindSnowball) ? (f.radius * 1.45) : (f.isClump ? MIN(7.0, f.radius * 1.2) : (f.radius * 0.52));
                                [drift addSnowAtScreenX:f.x amount:amt maxHeight:maxDrift];
                                _driftVersion++;
                                // Heavy falling snow slabs shatter on impact into smaller irregular chunks & powder!
                                if (f.kind == FlakeKindSnowball || (f.kind == FlakeKindClod && f.radius >= 8.5)) {
                                    for (int sp = 0; sp < 4; sp++) {
                                        CGFloat svx = randRange(-75.0, 75.0);
                                        CGFloat svy = -randRange(20.0, 80.0);
                                        FlakeKind sk = (sp < 2) ? FlakeKindPowder : FlakeKindClod;
                                        [self appendFlake:makeSnowParticle(f.x + randRange(-8, 8), surfaceY - 2.0, svx, svy, sk == FlakeKindPowder ? randRange(1.8, 3.0) : randRange(2.8, 4.8), sk, winID)];
                                    }
                                }
                                landed = YES;
                                break;
                            } else {
                                f.ignoreWindowID = winID;
                                f.ignoreTimer = 0.25;
                            }
                        }
                    }
                }
            }
        }

        if (!landed && allowBottomAccum && f.vy > 0.0) {
            CGFloat currentH = [_bottomDrift heightAtScreenX:f.x];
            CGFloat surfaceY = _bottomDrift.baseY - currentH;
            if (f.y >= surfaceY) {
                CGFloat amt = (f.kind == FlakeKindSnowball) ? (f.radius * 1.6) : (f.isClump ? MIN(7.5, f.radius * 1.3) : (f.radius * 0.55));
                [_bottomDrift addSnowAtScreenX:f.x amount:amt maxHeight:maxDrift * 1.45];
                _driftVersion++;
                if (f.kind == FlakeKindSnowball || (f.kind == FlakeKindClod && f.radius >= 8.5)) {
                    for (int sp = 0; sp < 4; sp++) {
                        CGFloat svx = randRange(-85.0, 85.0);
                        CGFloat svy = -randRange(25.0, 90.0);
                        FlakeKind sk = (sp < 2) ? FlakeKindPowder : FlakeKindClod;
                        [self appendFlake:makeSnowParticle(f.x + randRange(-10, 10), surfaceY - 2.0, svx, svy, sk == FlakeKindPowder ? randRange(1.8, 3.0) : randRange(2.8, 4.8), sk, 0)];
                    }
                }
                landed = YES;
            }
        }

        if (landed || f.y > _bounds.height + 20.0 || f.y < -80.0 || f.x < -60.0 || f.x > _bounds.width + 60.0) {
            if (f.isClump || !settings.isEnabled || targetFlakes == 0) {
                [self removeFlakeAtIndex:i];
            } else {
                _flakes[i] = [self spawnAmbientFlakeRandomY:NO settings:settings];
            }
        } else {
            _flakes[i] = f;
        }

        i--;
    }

    // 4. Periodically relax snowdrifts
    _relaxCounter++;
    if (_relaxCounter >= 3 && !_fullscreenNoAccumulation) {
        _relaxCounter = 0;
        for (SnowDrift *drift in _windowDrifts.allValues) {
            [drift relaxWithMaxHeight:maxDrift];
        }
        if (allowBottomAccum) {
            [_bottomDrift relaxWithMaxHeight:maxDrift * 1.45];
        }
    }
}

@end
