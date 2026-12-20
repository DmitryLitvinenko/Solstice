#import "WindowTracker.h"

@implementation TrackedWindow
@end

@interface PrevWindowState : NSObject
@property (nonatomic, assign) CGRect rect;
@property (nonatomic, assign) CGVector lastVelocity;
@property (nonatomic, assign) CFTimeInterval timestamp;
@end

@implementation PrevWindowState
@end

@implementation WindowTracker {
    NSMutableDictionary<NSNumber *, PrevWindowState *> *_previousWindows;
    pid_t _myPID;
    CGFloat _cachedDockWidth;
    CFTimeInterval _lastDockCalcTime;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _previousWindows = [NSMutableDictionary dictionary];
        _myPID = [[NSProcessInfo processInfo] processIdentifier];
    }
    return self;
}

- (NSArray<NSValue *> *)subtractSpan:(HorizontalSpan)cut fromSpans:(NSArray<NSValue *> *)spans {
    NSMutableArray<NSValue *> *out = [NSMutableArray arrayWithCapacity:spans.count + 1];
    for (NSValue *val in spans) {
        HorizontalSpan s;
        [val getValue:&s];
        if (cut.endX <= s.startX || cut.startX >= s.endX) {
            [out addObject:val];
        } else {
            if (cut.startX > s.startX + 4.0) {
                HorizontalSpan left = { s.startX, cut.startX };
                [out addObject:[NSValue valueWithBytes:&left objCType:@encode(HorizontalSpan)]];
            }
            if (cut.endX < s.endX - 4.0) {
                HorizontalSpan right = { cut.endX, s.endX };
                [out addObject:[NSValue valueWithBytes:&right objCType:@encode(HorizontalSpan)]];
            }
        }
    }
    return out;
}

- (NSArray<TrackedWindow *> *)updateForScreen:(NSScreen *)screen
                          primaryScreenHeight:(CGFloat)primaryHeight
                                     infoList:(NSArray<NSDictionary *> *)infoList
                                          now:(CFTimeInterval)now
                               disappearedIDs:(NSMutableArray<NSNumber *> *)disappearedOut {
    return [self updateForScreenFrame:screen.frame
                         visibleFrame:screen.visibleFrame
                  primaryScreenHeight:primaryHeight
                             infoList:infoList
                                  now:now
                       disappearedIDs:disappearedOut];
}

- (NSArray<TrackedWindow *> *)updateForScreenFrame:(CGRect)screenFrame
                                      visibleFrame:(CGRect)visibleFrame
                               primaryScreenHeight:(CGFloat)primaryHeight
                                          infoList:(NSArray<NSDictionary *> *)infoList
                                               now:(CFTimeInterval)now
                                    disappearedIDs:(NSMutableArray<NSNumber *> *)disappearedOut {
    CGFloat screenQuartzLeft = NSMinX(screenFrame);
    CGFloat screenQuartzTop = primaryHeight - NSMaxY(screenFrame);
    CGRect screenLocalBounds = CGRectMake(0, 0, NSWidth(screenFrame), NSHeight(screenFrame));

    if (!infoList) {
        return @[];
    }

    NSMutableArray<NSValue *> *frontRects = [NSMutableArray array];
    NSMutableArray<TrackedWindow *> *result = [NSMutableArray array];
    NSMutableSet<NSNumber *> *seenIDs = [NSMutableSet set];

    CGFloat menuBarInset = MAX(0.0, NSMaxY(screenFrame) - NSMaxY(visibleFrame));
    CGFloat minTopY = MAX(20.0, menuBarInset - 2.0);
    CGFloat bottomDockHeight = MAX(0.0, NSMinY(visibleFrame) - NSMinY(screenFrame));
    CGRect detectedDockRect = CGRectZero;
    BOOL sawDockWindowOnScreen = NO;

    for (NSDictionary *info in infoList) {
        NSNumber *layerNum = info[(id)kCGWindowLayer];
        NSInteger layerVal = layerNum ? layerNum.integerValue : -1;

        // Detect macOS Dock bar (layer 20, owner "Dock") when Dock is at the bottom
        if (layerVal == 20 && bottomDockHeight > 8.0) {
            NSString *owner = info[(id)kCGWindowOwnerName];
            NSDictionary *bDict = info[(id)kCGWindowBounds];
            CGRect qR = CGRectZero;
            if ([owner isEqualToString:@"Dock"] && bDict &&
                CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)bDict, &qR)) {
                CGRect locR = CGRectMake(qR.origin.x - screenQuartzLeft,
                                         qR.origin.y - screenQuartzTop,
                                         qR.size.width, qR.size.height);
                if (CGRectIntersectsRect(locR, screenLocalBounds)) {
                    sawDockWindowOnScreen = YES;
                    if (CGRectIsEmpty(detectedDockRect) &&
                        locR.size.width > 120.0 && locR.size.height > 20.0 && locR.size.height < 180.0 &&
                        CGRectGetMaxY(locR) >= screenLocalBounds.size.height - 6.0) {
                        detectedDockRect = locR;
                    }
                }
            }
            continue;
        }

        if (layerVal != 0) continue;

        NSNumber *pidNum = info[(id)kCGWindowOwnerPID];
        if (!pidNum || pidNum.intValue == _myPID) continue;

        NSNumber *winIDNum = info[(id)kCGWindowNumber];
        if (!winIDNum) continue;

        NSNumber *alphaNum = info[(id)kCGWindowAlpha];
        if (alphaNum && alphaNum.doubleValue < 0.05) continue;

        NSDictionary *boundsDict = info[(id)kCGWindowBounds];
        if (!boundsDict) continue;
        CGRect qRect = CGRectZero;
        if (!CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)boundsDict, &qRect)) continue;

        if (qRect.size.width < 90.0 || qRect.size.height < 50.0) continue;

        CGRect localRect = CGRectMake(
            qRect.origin.x - screenQuartzLeft,
            qRect.origin.y - screenQuartzTop,
            qRect.size.width,
            qRect.size.height
        );

        if (!CGRectIntersectsRect(localRect, screenLocalBounds)) continue;

        NSArray<NSValue *> *spans = @[];
        CGFloat topY = localRect.origin.y;
        if (topY >= minTopY && topY < screenLocalBounds.size.height - 16.0) {
            CGFloat clampedStart = MAX(0.0, CGRectGetMinX(localRect) + 6.0);
            CGFloat clampedEnd = MIN(screenLocalBounds.size.width, CGRectGetMaxX(localRect) - 6.0);
            if (clampedEnd - clampedStart > 12.0) {
                HorizontalSpan full = { clampedStart, clampedEnd };
                spans = @[ [NSValue valueWithBytes:&full objCType:@encode(HorizontalSpan)] ];
                for (NSValue *frontVal in frontRects) {
                    CGRect front = frontVal.rectValue;
                    if (CGRectGetMinY(front) <= topY + 6.0 && CGRectGetMaxY(front) >= topY - 4.0) {
                        HorizontalSpan cut = { CGRectGetMinX(front), CGRectGetMaxX(front) };
                        spans = [self subtractSpan:cut fromSpans:spans];
                        if (spans.count == 0) break;
                    }
                }
            }
        }

        [frontRects addObject:[NSValue valueWithRect:localRect]];

        CGVector velocity = CGVectorMake(0, 0);
        CGFloat shakeImpulse = 0.0;
        PrevWindowState *prev = _previousWindows[winIDNum];
        if (prev) {
            CFTimeInterval dt = MAX(0.008, now - prev.timestamp);
            CGFloat dx = localRect.origin.x - prev.rect.origin.x;
            CGFloat dy = localRect.origin.y - prev.rect.origin.y;
            CGFloat dw = fabs(localRect.size.width - prev.rect.size.width);
            CGFloat dh = fabs(localRect.size.height - prev.rect.size.height);

            velocity = CGVectorMake(dx / dt, dy / dt);
            CGFloat speed = hypot(velocity.dx, velocity.dy);

            CGFloat dvx = velocity.dx - prev.lastVelocity.dx;
            CGFloat dvy = velocity.dy - prev.lastVelocity.dy;
            CGFloat jerk = hypot(dvx, dvy);

            BOOL reversedX = (velocity.dx * prev.lastVelocity.dx < -12000.0);
            BOOL reversedY = (velocity.dy * prev.lastVelocity.dy < -12000.0);

            if (speed > 300.0) {
                shakeImpulse = MAX(shakeImpulse, MIN(1.0, (speed - 300.0) / 850.0));
            }
            if (jerk > 520.0) {
                shakeImpulse = MAX(shakeImpulse, MIN(1.0, (jerk - 520.0) / 1000.0));
            }
            if (reversedX || reversedY) {
                shakeImpulse = MAX(shakeImpulse, 0.8);
            }
            if (dw > 16.0 || dh > 16.0) {
                shakeImpulse = MAX(shakeImpulse, 0.5);
            }
        }

        PrevWindowState *nextState = [[PrevWindowState alloc] init];
        nextState.rect = localRect;
        nextState.lastVelocity = velocity;
        nextState.timestamp = now;
        _previousWindows[winIDNum] = nextState;
        [seenIDs addObject:winIDNum];

        TrackedWindow *tw = [[TrackedWindow alloc] init];
        tw.windowID = winIDNum.integerValue;
        tw.rect = localRect;
        tw.visibleTopSpans = spans;
        tw.velocity = velocity;
        tw.shakeImpulse = shakeImpulse;
        [result addObject:tw];
    }

    // Add macOS Dock as a front-most snow/cat ledge ONLY if Dock is actually present on this screen!
    if (bottomDockHeight > 8.0 && sawDockWindowOnScreen) {
        CGRect dockRect = detectedDockRect;
        if (CGRectIsEmpty(dockRect)) {
            if (_cachedDockWidth <= 0.0 || (now - _lastDockCalcTime) > 2.5) {
                _cachedDockWidth = [self estimateBottomDockWidthForHeight:bottomDockHeight
                                                              screenWidth:screenLocalBounds.size.width];
                _lastDockCalcTime = now;
            }
            CGFloat dockW = _cachedDockWidth;
            dockRect = CGRectMake((screenLocalBounds.size.width - dockW) * 0.5,
                                  screenLocalBounds.size.height - bottomDockHeight,
                                  dockW,
                                  bottomDockHeight);
        }
        HorizontalSpan dockSpan = { MAX(0.0, CGRectGetMinX(dockRect)),
                                    MIN(screenLocalBounds.size.width, CGRectGetMaxX(dockRect)) };
        TrackedWindow *dockWin = [[TrackedWindow alloc] init];
        dockWin.windowID = kDockWindowID;
        dockWin.rect = dockRect;
        dockWin.visibleTopSpans = @[ [NSValue valueWithBytes:&dockSpan objCType:@encode(HorizontalSpan)] ];
        dockWin.velocity = CGVectorMake(0, 0);
        dockWin.shakeImpulse = 0.0;
        dockWin.isDock = YES;
        [result insertObject:dockWin atIndex:0];
        [seenIDs addObject:@(kDockWindowID)];

        PrevWindowState *dockState = [[PrevWindowState alloc] init];
        dockState.rect = dockRect;
        dockState.lastVelocity = CGVectorMake(0, 0);
        dockState.timestamp = now;
        _previousWindows[@(kDockWindowID)] = dockState;
    }

    NSArray<NSNumber *> *allKeys = [_previousWindows allKeys];
    for (NSNumber *key in allKeys) {
        if (![seenIDs containsObject:key]) {
            [disappearedOut addObject:key];
            [_previousWindows removeObjectForKey:key];
        }
    }

    return result;
}

- (CGFloat)estimateBottomDockWidthForHeight:(CGFloat)dockHeight screenWidth:(CGFloat)screenWidth {
    NSUserDefaults *dockDefaults = [[NSUserDefaults alloc] initWithSuiteName:@"com.apple.dock"];
    NSArray *pinnedApps = [dockDefaults arrayForKey:@"persistent-apps"];
    NSArray *pinnedOthers = [dockDefaults arrayForKey:@"persistent-others"];
    NSArray *recentApps = [dockDefaults arrayForKey:@"recent-apps"];
    BOOL showRecents = [dockDefaults objectForKey:@"show-recents"] ? [dockDefaults boolForKey:@"show-recents"] : YES;

    NSMutableSet<NSString *> *knownBundleIDs = [NSMutableSet set];
    for (NSDictionary *item in pinnedApps) {
        NSString *bid = item[@"tile-data"][@"bundle-identifier"];
        if (bid) [knownBundleIDs addObject:bid];
    }
    if (showRecents) {
        for (NSDictionary *item in recentApps) {
            NSString *bid = item[@"tile-data"][@"bundle-identifier"];
            if (bid) [knownBundleIDs addObject:bid];
        }
    }
    [knownBundleIDs addObject:@"com.apple.finder"];

    NSInteger extraRunning = 0;
    for (NSRunningApplication *app in [NSWorkspace sharedWorkspace].runningApplications) {
        if (app.activationPolicy == NSApplicationActivationPolicyRegular &&
            app.bundleIdentifier &&
            ![knownBundleIDs containsObject:app.bundleIdentifier]) {
            extraRunning++;
        }
    }

    NSInteger recentsCount = showRecents ? (NSInteger)recentApps.count : 0;
    NSInteger totalTiles = (NSInteger)pinnedApps.count + 1 /*Finder*/ + extraRunning + recentsCount + (NSInteger)pinnedOthers.count + 1 /*Trash*/;
    if (totalTiles < 5) {
        return MIN(screenWidth - 80.0, screenWidth * 0.65);
    }

    double tileSize = [dockDefaults doubleForKey:@"tilesize"];
    if (tileSize < 16.0 || tileSize > 128.0) {
        tileSize = MAX(32.0, dockHeight - 21.0);
    }
    // Exact Dock pill width: tileSize + subtle 4.5% spacing + dividers + pill padding
    CGFloat tilePitch = (CGFloat)tileSize * 1.045;
    CGFloat dividers = 16.0 + (recentsCount > 0 ? 14.0 : 0.0);
    CGFloat estimated = (CGFloat)totalTiles * tilePitch + dividers + 12.0;
    return MIN(screenWidth - 16.0, MAX(220.0, estimated));
}

+ (BOOL)isFullscreenForScreenFrame:(CGRect)screenFrame
                      visibleFrame:(CGRect)visibleFrame
               primaryScreenHeight:(CGFloat)primaryHeight
                          infoList:(NSArray<NSDictionary *> *)infoList
                      frontmostPID:(pid_t)frontPID
                frontmostIsRegular:(BOOL)isRegular
                 frontmostBundleID:(NSString *)bundleID
                             myPID:(pid_t)myPID {
    if (!infoList || !isRegular || frontPID <= 0 || frontPID == myPID) {
        return NO;
    }
    if (bundleID && [bundleID isEqualToString:@"com.apple.finder"]) {
        return NO;
    }

    CGFloat sLeft = NSMinX(screenFrame);
    CGFloat sTop = primaryHeight - NSMaxY(screenFrame);
    CGFloat sW = NSWidth(screenFrame);
    CGFloat sH = NSHeight(screenFrame);
    if (sW <= 0.0 || sH <= 0.0) {
        return NO;
    }

    // Note: NSScreen.visibleFrame keeps stale desktop menu bar & Dock insets even inside a native
    // macOS Fullscreen Space! So inspect live CGWindowList geometry instead.
    CGFloat bottomDockHeight = MAX(0.0, NSMinY(visibleFrame) - NSMinY(screenFrame));
    CGFloat liveMenuBarH = 0.0;
    for (NSDictionary *info in infoList) {
        NSInteger layer = [info[(__bridge NSString *)kCGWindowLayer] integerValue];
        if (layer != 24) continue;
        NSString *owner = info[(__bridge NSString *)kCGWindowOwnerName];
        if (![owner isEqualToString:@"Window Server"]) continue;
        NSDictionary *bDict = info[(__bridge NSString *)kCGWindowBounds];
        if (!bDict) continue;
        CGRect mb = CGRectZero;
        if (!CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)bDict, &mb)) continue;
        if (mb.size.height >= 14.0 && mb.size.height <= 50.0 &&
            mb.origin.x <= sLeft + 4.0 && CGRectGetMaxX(mb) >= sLeft + sW - 4.0 &&
            mb.origin.y >= sTop - 2.0 && mb.origin.y <= sTop + 4.0) {
            liveMenuBarH = MAX(liveMenuBarH, mb.size.height);
        }
    }

    for (NSDictionary *info in infoList) {
        NSInteger layer = [info[(__bridge NSString *)kCGWindowLayer] integerValue];
        if (layer != 0) continue;
        pid_t ownerPID = [info[(__bridge NSString *)kCGWindowOwnerPID] intValue];
        if (ownerPID != frontPID) continue;
        NSNumber *onscreen = info[(__bridge NSString *)kCGWindowIsOnscreen];
        if (onscreen && !onscreen.boolValue) continue;
        double alpha = [info[(__bridge NSString *)kCGWindowAlpha] doubleValue];
        if (alpha < 0.5) continue;

        NSDictionary *bDict = info[(__bridge NSString *)kCGWindowBounds];
        if (!bDict) continue;
        CGRect wb = CGRectZero;
        if (!CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)bDict, &wb)) continue;

        BOOL coversWidth = (wb.origin.x <= sLeft + 2.0 && wb.size.width >= sW - 2.0);
        BOOL reachesBottom = (CGRectGetMaxY(wb) >= sTop + sH - 2.0);
        if (!coversWidth || !reachesBottom) continue;

        // Case 1: Covers the entire display from top edge to bottom edge (including menu bar area)
        if (wb.origin.y <= sTop + 2.0 && wb.size.height >= sH - 2.0) {
            return YES;
        }
        // Case 2: Notched MacBook fullscreen (starts below ~37-38pt notch) where either no menu bar
        // is shown OR the window covers the screen's reserved bottom Dock area (impossible for a normal desktop window)
        if (wb.origin.y >= sTop - 2.0 && wb.origin.y <= sTop + 44.0 &&
            wb.size.height >= sH - 46.0 &&
            (liveMenuBarH <= 2.0 || bottomDockHeight > 8.0)) {
            return YES;
        }
    }

    return NO;
}

@end
