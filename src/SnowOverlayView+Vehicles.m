#import "SnowOverlayView+Subrenderers.h"
#import <math.h>

@implementation SnowOverlayView (VehicleRenderer)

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

#pragma mark - Winter Express Snowplow Train (Locomotive + Cozy Lit Carriages)

- (void)drawTrainGarlandFromX:(CGFloat)x1 toX:(CGFloat)x2 y:(CGFloat)y droop:(CGFloat)droop count:(int)count phase:(CGFloat)phase inContext:(CGContextRef)ctx {
    CGContextSetRGBStrokeColor(ctx, 0.14, 0.34, 0.18, 0.92);
    CGContextSetLineWidth(ctx, 1.15);
    CGContextMoveToPoint(ctx, x1, y);
    CGContextAddQuadCurveToPoint(ctx, (x1 + x2) * 0.5, y + droop, x2, y);
    CGContextStrokePath(ctx);

    static const CGFloat bulbs[5][3] = {
        {1.0, 0.28, 0.28}, {1.0, 0.86, 0.24}, {0.30, 0.94, 0.56},
        {0.38, 0.82, 1.0}, {1.0, 0.46, 0.82}
    };
    for (int i = 0; i < count; i++) {
        CGFloat u = ((CGFloat)i + 0.5) / (CGFloat)count;
        CGFloat inv = 1.0 - u;
        CGFloat bx = inv * inv * x1 + 2.0 * inv * u * ((x1 + x2) * 0.5) + u * u * x2;
        CGFloat by = inv * inv * y  + 2.0 * inv * u * (y + droop)        + u * u * y + 1.1;
        CGFloat pulse = 0.58 + 0.42 * sin(phase * 0.85 + i * 1.3);
        const CGFloat *c = bulbs[i % 5];
        CGContextSetRGBFillColor(ctx, c[0], c[1], c[2], 0.38 * pulse);
        CGContextFillEllipseInRect(ctx, CGRectMake(bx - 3.3, by - 3.3, 6.6, 6.6));
        CGContextSetRGBFillColor(ctx, c[0], c[1], c[2], 0.98);
        CGContextFillEllipseInRect(ctx, CGRectMake(bx - 1.4, by - 1.4, 2.8, 2.8));
    }
}

- (void)drawTrainCarriageAtX:(CGFloat)cx
                        bodyR:(CGFloat)br bodyG:(CGFloat)bg bodyB:(CGFloat)bb
                        phase:(CGFloat)phase
                   wheelPhase:(CGFloat)wheelPhase
                    inContext:(CGContextRef)ctx {
    CGFloat w = 74.0;
    CGFloat left = cx - w * 0.5;

    // Brass coupling bar to the car ahead
    CGContextSetRGBStrokeColor(ctx, 0.22, 0.24, 0.28, 1.0);
    CGContextSetLineWidth(ctx, 2.4);
    CGContextMoveToPoint(ctx, cx + w * 0.5, -8.5);
    CGContextAddLineToPoint(ctx, cx + w * 0.5 + 10.0, -8.5);
    CGContextStrokePath(ctx);

    // Carriage body with rounded corners
    CGPathRef body = CGPathCreateWithRoundedRect(CGRectMake(left, -30.0, w, 22.5), 3.0, 3.0, NULL);
    CGContextSetRGBFillColor(ctx, br, bg, bb, 1.0);
    CGContextAddPath(ctx, body);
    CGContextFillPath(ctx);
    CGPathRelease(body);

    // Classic golden holiday stripe along the lower side
    CGContextSetRGBFillColor(ctx, 0.95, 0.78, 0.26, 0.90);
    CGContextFillRect(ctx, CGRectMake(left + 1.5, -13.5, w - 3.0, 2.0));

    // Iron undercarriage frame
    CGContextSetRGBFillColor(ctx, 0.16, 0.18, 0.22, 1.0);
    CGContextFillRect(ctx, CGRectMake(left - 1.5, -8.2, w + 3.0, 3.2));

    // 4 Warm, cozy lit passenger windows with golden glow & wood panes!
    for (int i = 0; i < 4; i++) {
        CGFloat wx = left + 7.0 + i * 16.2;
        CGFloat wy = -25.2;
        CGFloat ww = 11.4, wh = 9.4;

        // Soft warm radiance spilling outside the window
        CGContextSetRGBFillColor(ctx, 1.0, 0.84, 0.36, 0.22);
        CGContextFillEllipseInRect(ctx, CGRectMake(wx - 4.5, wy - 3.5, ww + 9.0, wh + 7.0));

        // Cozy warm amber-gold interior light
        CGPathRef winP = CGPathCreateWithRoundedRect(CGRectMake(wx, wy, ww, wh), 2.0, 2.0, NULL);
        CGContextSetRGBFillColor(ctx, 1.0, 0.88, 0.46, 0.98);
        CGContextAddPath(ctx, winP);
        CGContextFillPath(ctx);

        // Subtle cozy curtain drape on left & right corners of window
        CGContextSetRGBFillColor(ctx, 0.74, 0.22, 0.18, 0.65);
        CGContextFillRect(ctx, CGRectMake(wx, wy, 2.2, wh * 0.65));
        CGContextFillRect(ctx, CGRectMake(wx + ww - 2.2, wy, 2.2, wh * 0.65));

        // Crisp dark window frame & cross mullion
        CGContextSetRGBStrokeColor(ctx, 0.36, 0.22, 0.10, 0.88);
        CGContextSetLineWidth(ctx, 0.9);
        CGContextAddPath(ctx, winP);
        CGContextStrokePath(ctx);
        CGContextMoveToPoint(ctx, wx + ww * 0.5, wy);
        CGContextAddLineToPoint(ctx, wx + ww * 0.5, wy + wh);
        CGContextStrokePath(ctx);
        CGPathRelease(winP);
    }

    // Curved carriage roof + thick white snow blanket on top!
    CGPathRef roof = CGPathCreateWithRoundedRect(CGRectMake(left - 2.0, -33.2, w + 4.0, 4.2), 2.2, 2.2, NULL);
    CGContextSetRGBFillColor(ctx, 0.20, 0.22, 0.26, 1.0);
    CGContextAddPath(ctx, roof);
    CGContextFillPath(ctx);
    CGPathRelease(roof);
    CGPathRef snowCap = CGPathCreateWithRoundedRect(CGRectMake(left - 1.5, -35.2, w + 3.0, 3.2), 1.6, 1.6, NULL);
    CGContextSetRGBFillColor(ctx, 0.96, 0.99, 1.0, 0.98);
    CGContextAddPath(ctx, snowCap);
    CGContextFillPath(ctx);
    CGPathRelease(snowCap);

    // Twinkling Christmas garland scalloped along the carriage eaves!
    [self drawTrainGarlandFromX:(left + 2.0) toX:cx y:-29.5 droop:4.2 count:4 phase:phase inContext:ctx];
    [self drawTrainGarlandFromX:cx toX:(left + w - 2.0) y:-29.5 droop:4.2 count:4 phase:(phase + 1.5) inContext:ctx];

    // Two bogie wheel pairs underneath
    const CGFloat bogieX[4] = { cx - 26.0, cx - 15.0, cx + 15.0, cx + 26.0 };
    for (int k = 0; k < 4; k++) {
        CGFloat bx = bogieX[k];
        CGFloat by = -4.5;
        CGContextSetRGBFillColor(ctx, 0.14, 0.15, 0.18, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(bx - 4.4, by - 4.4, 8.8, 8.8));
        CGContextSetRGBFillColor(ctx, 0.86, 0.68, 0.24, 0.95);
        CGContextFillEllipseInRect(ctx, CGRectMake(bx - 1.7, by - 1.7, 3.4, 3.4));
        CGFloat sx = bx + cos(wheelPhase * 1.4) * 2.5;
        CGFloat sy = by + sin(wheelPhase * 1.4) * 2.5;
        CGContextSetRGBFillColor(ctx, 0.92, 0.95, 1.0, 0.9);
        CGContextFillEllipseInRect(ctx, CGRectMake(sx - 0.7, sy - 0.7, 1.4, 1.4));
    }
}

- (void)drawSnowPlow:(SnowPlow *)p inContext:(CGContextRef)ctx {
    CGContextSaveGState(ctx);

    CGContextTranslateCTM(ctx, p.x, p.baseY);
    CGContextScaleCTM(ctx, p.dir * 1.24, 1.24);

    // 1. Two cozy lit holiday passenger carriages trailing smoothly behind the locomotive!
    [self drawTrainCarriageAtX:-166.0 bodyR:0.12 bodyG:0.34 bodyB:0.22 phase:(p.beaconPhase + 2.0) wheelPhase:p.wheelPhase inContext:ctx];
    [self drawTrainCarriageAtX:-84.0  bodyR:0.54 bodyG:0.11 bodyB:0.15 phase:p.beaconPhase         wheelPhase:p.wheelPhase inContext:ctx];

    // 2. Billowing translucent white steam puffs drifting up & back from the chimney!
    for (int s = 0; s < 6; s++) {
        CGFloat u = fmod(p.beaconPhase * 0.16 + s * 0.166, 1.0);
        CGFloat sx = 12.0 - u * 54.0 + sin(p.beaconPhase * 0.6 + s * 1.8) * 3.0;
        CGFloat sy = -38.0 - u * 30.0;
        CGFloat sr = 4.2 + u * 10.5;
        CGFloat sa = sin(u * M_PI) * 0.42;
        CGContextSetRGBFillColor(ctx, 0.95, 0.98, 1.0, sa);
        CGContextFillEllipseInRect(ctx, CGRectMake(sx - sr, sy - sr * 0.75, sr * 2.0, sr * 1.5));
    }

    // 3. Steam Locomotive Boiler (classic charcoal-iron with brass trim bands!)
    CGPathRef boiler = CGPathCreateWithRoundedRect(CGRectMake(-16.0, -25.5, 38.0, 16.5), 4.0, 4.0, NULL);
    CGContextSetRGBFillColor(ctx, 0.16, 0.18, 0.22, 1.0);
    CGContextAddPath(ctx, boiler);
    CGContextFillPath(ctx);
    CGPathRelease(boiler);

    // Gleaming brass boiler bands & steam dome
    CGContextSetRGBFillColor(ctx, 0.96, 0.78, 0.24, 0.95);
    CGContextFillRect(ctx, CGRectMake(-8.0, -25.5, 2.0, 16.5));
    CGContextFillRect(ctx, CGRectMake(3.5, -25.5, 2.0, 16.5));
    CGContextFillRect(ctx, CGRectMake(15.0, -25.5, 2.0, 16.5));
    // Brass steam dome on top of boiler
    CGContextSetRGBFillColor(ctx, 0.92, 0.72, 0.18, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(-4.0, -30.5, 8.5, 8.0));

    // Flared vintage iron smokestack at front of boiler
    CGMutablePathRef stack = CGPathCreateMutable();
    CGPathMoveToPoint(stack, NULL, 9.5, -25.0);
    CGPathAddLineToPoint(stack, NULL, 15.0, -25.0);
    CGPathAddLineToPoint(stack, NULL, 16.8, -36.5);
    CGPathAddLineToPoint(stack, NULL, 7.7, -36.5);
    CGPathCloseSubpath(stack);
    CGContextSetRGBFillColor(ctx, 0.14, 0.16, 0.20, 1.0);
    CGContextAddPath(ctx, stack);
    CGContextFillPath(ctx);
    CGPathRelease(stack);
    CGContextSetRGBFillColor(ctx, 0.96, 0.78, 0.24, 1.0);
    CGContextFillRect(ctx, CGRectMake(7.2, -37.2, 10.1, 2.0));

    // Warm golden front locomotive lantern (cozy glow only — no harsh beam!)
    CGContextSetRGBFillColor(ctx, 1.0, 0.88, 0.42, 0.35);
    CGContextFillEllipseInRect(ctx, CGRectMake(18.5, -26.0, 11.0, 11.0));
    CGContextSetRGBFillColor(ctx, 1.0, 0.95, 0.70, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(21.5, -23.0, 4.8, 4.8));

    // 4. Crimson Engineer Cab with warm glowing arched window & snowy roof!
    CGPathRef cab = CGPathCreateWithRoundedRect(CGRectMake(-40.0, -33.0, 25.0, 24.5), 2.5, 2.5, NULL);
    CGContextSetRGBFillColor(ctx, 0.68, 0.12, 0.16, 1.0);
    CGContextAddPath(ctx, cab);
    CGContextFillPath(ctx);
    CGPathRelease(cab);

    // Warm glowing engineer cab window
    CGContextSetRGBFillColor(ctx, 1.0, 0.84, 0.36, 0.26);
    CGContextFillEllipseInRect(ctx, CGRectMake(-37.0, -31.5, 19.0, 16.0));
    CGPathRef cabWin = CGPathCreateWithRoundedRect(CGRectMake(-34.0, -29.0, 13.0, 10.5), 3.0, 3.0, NULL);
    CGContextSetRGBFillColor(ctx, 1.0, 0.89, 0.48, 0.98);
    CGContextAddPath(ctx, cabWin);
    CGContextFillPath(ctx);
    CGContextSetRGBStrokeColor(ctx, 0.96, 0.78, 0.24, 0.95);
    CGContextSetLineWidth(ctx, 1.1);
    CGContextAddPath(ctx, cabWin);
    CGContextStrokePath(ctx);
    CGPathRelease(cabWin);

    // Cab roof & snow cap
    CGPathRef cabRoof = CGPathCreateWithRoundedRect(CGRectMake(-43.0, -36.0, 31.0, 4.0), 2.0, 2.0, NULL);
    CGContextSetRGBFillColor(ctx, 0.18, 0.20, 0.24, 1.0);
    CGContextAddPath(ctx, cabRoof);
    CGContextFillPath(ctx);
    CGPathRelease(cabRoof);
    CGPathRef cabSnow = CGPathCreateWithRoundedRect(CGRectMake(-42.0, -37.8, 29.0, 2.8), 1.4, 1.4, NULL);
    CGContextSetRGBFillColor(ctx, 0.96, 0.99, 1.0, 0.98);
    CGContextAddPath(ctx, cabSnow);
    CGContextFillPath(ctx);
    CGPathRelease(cabSnow);

    // Twinkling Christmas garland draped along the cab & boiler!
    [self drawTrainGarlandFromX:-40.0 toX:-14.0 y:-32.0 droop:3.2 count:3 phase:(p.beaconPhase + 0.6) inContext:ctx];
    [self drawTrainGarlandFromX:-14.0 toX:20.0  y:-23.5 droop:4.5 count:5 phase:(p.beaconPhase + 1.8) inContext:ctx];

    // Heavy iron chassis rail
    CGContextSetRGBFillColor(ctx, 0.62, 0.10, 0.14, 1.0);
    CGContextFillRect(ctx, CGRectMake(-41.0, -9.8, 65.0, 3.6));

    // 5. Heavy Curved Winter V-Snowplow Cowcatcher on the nose (scales 1.0x .. 2.0x with snow depth!)
    CGFloat bs = MAX(1.0, MIN(2.0, p.bladeScale > 0.1 ? p.bladeScale : 1.0));
    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx, 22.0, -1.5);
    CGContextScaleCTM(ctx, bs, bs);
    CGContextTranslateCTM(ctx, -22.0, 1.5);

    CGMutablePathRef plow = CGPathCreateMutable();
    CGPathMoveToPoint(plow, NULL, 21.0, -16.5);
    CGPathAddQuadCurveToPoint(plow, NULL, 25.5, -8.5, 34.5, -1.2);
    CGPathAddLineToPoint(plow, NULL, 21.0, -1.2);
    CGPathCloseSubpath(plow);
    CGContextSetRGBFillColor(ctx, 0.78, 0.16, 0.18, 1.0);
    CGContextAddPath(ctx, plow);
    CGContextFillPath(ctx);
    CGContextSetRGBStrokeColor(ctx, 0.96, 0.80, 0.28, 0.95);
    CGContextSetLineWidth(ctx, 1.5);
    CGContextAddPath(ctx, plow);
    CGContextStrokePath(ctx);
    CGPathRelease(plow);
    // Steel cowcatcher snow-cutter bars
    CGContextSetRGBStrokeColor(ctx, 0.92, 0.95, 0.98, 0.85);
    CGContextSetLineWidth(ctx, 1.1);
    CGContextMoveToPoint(ctx, 23.0, -12.0); CGContextAddLineToPoint(ctx, 29.5, -1.5);
    CGContextMoveToPoint(ctx, 22.0, -7.0);  CGContextAddLineToPoint(ctx, 26.0, -1.5);
    CGContextStrokePath(ctx);
    CGContextRestoreGState(ctx);

    // 6. Growing rolling snowball pushed right in front of the train plow!
    if (p.bladeSnowLoad > 0.4) {
        CGFloat ballR = MIN(18.0, 3.8 + p.bladeSnowLoad * 0.56);
        CGFloat bladeTipX = 22.0 + 12.5 * bs;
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

    // 7. Crimson spoked locomotive drive wheels + animated brass connecting rod!
    const CGFloat driveX[3] = { -29.0, -11.0, 8.0 };
    const CGFloat driveR[3] = { 7.6, 7.6, 5.4 };
    for (int w = 0; w < 3; w++) {
        CGFloat wx = driveX[w];
        CGFloat wr = driveR[w];
        CGFloat wy = -wr;
        CGContextSetRGBFillColor(ctx, 0.14, 0.15, 0.18, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(wx - wr, wy - wr, wr * 2.0, wr * 2.0));
        CGContextSetRGBFillColor(ctx, 0.78, 0.16, 0.18, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(wx - wr * 0.76, wy - wr * 0.76, wr * 1.52, wr * 1.52));
        // Spokes
        CGContextSetRGBStrokeColor(ctx, 0.96, 0.80, 0.28, 0.92);
        CGContextSetLineWidth(ctx, 1.0);
        for (int sp = 0; sp < 4; sp++) {
            CGFloat ang = p.wheelPhase + sp * (M_PI * 0.25);
            CGContextMoveToPoint(ctx, wx - cos(ang) * wr * 0.7, wy - sin(ang) * wr * 0.7);
            CGContextAddLineToPoint(ctx, wx + cos(ang) * wr * 0.7, wy + sin(ang) * wr * 0.7);
        }
        CGContextStrokePath(ctx);
        CGContextSetRGBFillColor(ctx, 0.98, 0.86, 0.42, 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(wx - 1.8, wy - 1.8, 3.6, 3.6));
    }

    // Animated brass piston drive rod linking the big drive wheels!
    CGFloat rodDx = cos(p.wheelPhase) * 3.8;
    CGFloat rodDy = sin(p.wheelPhase) * 3.8;
    CGContextSetRGBStrokeColor(ctx, 0.96, 0.82, 0.34, 0.96);
    CGContextSetLineWidth(ctx, 2.0);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextMoveToPoint(ctx, -29.0 + rodDx, -7.6 + rodDy);
    CGContextAddLineToPoint(ctx, -11.0 + rodDx, -7.6 + rodDy);
    CGContextStrokePath(ctx);

    CGContextRestoreGState(ctx);
}


@end
