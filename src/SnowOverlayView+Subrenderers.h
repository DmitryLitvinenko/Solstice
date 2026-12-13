#import "SnowOverlayView.h"

@interface SnowOverlayView (SharedHelpers)
- (void)drawSnowballAt:(CGPoint)pt radius:(CGFloat)r inContext:(CGContextRef)ctx;
@end

@interface SnowOverlayView (CatRenderer)
- (void)drawCatTreat:(CatTreat *)t inContext:(CGContextRef)ctx;
- (void)drawLaserDotAt:(CGPoint)pt inContext:(CGContextRef)ctx;
- (void)drawCat:(SnowCat *)c settings:(SnowSettings *)settings inContext:(CGContextRef)ctx;
@end

@interface SnowOverlayView (VehicleRenderer)
- (void)drawSantaSleigh:(SnowHelicopter *)h inContext:(CGContextRef)ctx;
- (void)drawSnowPlow:(SnowPlow *)p inContext:(CGContextRef)ctx;
@end
