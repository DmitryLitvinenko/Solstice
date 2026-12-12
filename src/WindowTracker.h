#import <Cocoa/Cocoa.h>
#import <CoreGraphics/CoreGraphics.h>

typedef struct {
    CGFloat startX;
    CGFloat endX;
} HorizontalSpan;

static const NSInteger kDockWindowID = -999;

@interface TrackedWindow : NSObject

@property (nonatomic, assign) NSInteger windowID;
@property (nonatomic, assign) CGRect rect;
@property (nonatomic, strong) NSArray<NSValue *> *visibleTopSpans; // NSValue wrapping HorizontalSpan
@property (nonatomic, assign) CGVector velocity;
@property (nonatomic, assign) CGFloat shakeImpulse;
@property (nonatomic, assign) BOOL isDock;

@end

@interface WindowTracker : NSObject

- (NSArray<TrackedWindow *> *)updateForScreen:(NSScreen *)screen
                          primaryScreenHeight:(CGFloat)primaryHeight
                                     infoList:(NSArray<NSDictionary *> *)infoList
                                          now:(CFTimeInterval)now
                               disappearedIDs:(NSMutableArray<NSNumber *> *)disappearedOut;

@end
