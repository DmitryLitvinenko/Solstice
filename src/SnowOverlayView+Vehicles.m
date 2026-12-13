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

    // Festive twinkling Christmas garland draped across the snowplow bed & cab!
    CGContextSetRGBStrokeColor(ctx, 0.14, 0.34, 0.18, 0.92);
    CGContextSetLineWidth(ctx, 1.2);
    CGContextMoveToPoint(ctx, -23.0, -20.5);
    CGContextAddQuadCurveToPoint(ctx, -11.5, -13.5, 0.5, -24.5);
    CGContextAddLineToPoint(ctx, 13.0, -24.8);
    CGContextStrokePath(ctx);
    static const CGFloat plowBulbs[7][3] = {
        {1.0, 0.28, 0.28}, {1.0, 0.86, 0.22}, {0.28, 0.94, 0.54},
        {0.34, 0.82, 1.0}, {1.0, 0.44, 0.82}, {1.0, 0.86, 0.24}, {0.28, 0.94, 0.54}
    };
    const CGFloat bulbPts[7][2] = {
        {-20.5, -18.5}, {-15.0, -16.2}, {-9.2, -16.8}, {-3.8, -20.2},
        {2.2, -24.2}, {7.2, -24.2}, {12.0, -24.4}
    };
    for (int b = 0; b < 7; b++) {
        CGFloat pulse = 0.55 + 0.45 * sin(p.beaconPhase * 0.9 + b * 1.2);
        const CGFloat *c = plowBulbs[b];
        CGContextSetRGBFillColor(ctx, c[0], c[1], c[2], 0.36 * pulse);
        CGContextFillEllipseInRect(ctx, CGRectMake(bulbPts[b][0] - 3.4, bulbPts[b][1] - 3.4, 6.8, 6.8));
        CGContextSetRGBFillColor(ctx, c[0], c[1], c[2], 0.98);
        CGContextFillEllipseInRect(ctx, CGRectMake(bulbPts[b][0] - 1.5, bulbPts[b][1] - 1.5, 3.0, 3.0));
    }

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


@end
