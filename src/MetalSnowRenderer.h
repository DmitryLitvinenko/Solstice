#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#import "SnowPhysics.h"

/// Hardware-accelerated Metal view rendering all falling snow particles (bokeh, tufts,
/// rotating 6-point crystals, and 6 irregular broken-snow chunk shapes) in a single
/// instanced GPU draw call with continuous per-flake rotation and automatic idle-skip.
@interface MetalSnowView : NSView

@property (nonatomic, assign, readonly) BOOL metalAvailable;

- (instancetype)initWithFrame:(NSRect)frameRect;
- (void)renderFlakes:(const SnowFlake *)flakes count:(NSInteger)count;
- (void)clearIfNeeded;

@end
