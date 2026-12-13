#import "SnowOverlayView+Subrenderers.h"
#import <math.h>

@implementation SnowOverlayView (CatRenderer)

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
    CGFloat pulse = 0.8 + 0.2 * sin(self.scene.time * 18.0);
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


@end
