#import "MetalSnowRenderer.h"
#import <Metal/Metal.h>
#import <simd/simd.h>
#import <math.h>

static const NSInteger kMaxMetalInstances = 3072;
static const int kAtlasGrid = 4;       // 4x4 grid = 16 sprite slots
static const int kCellPx    = 64;      // 64x64 high-DPI pixels per sprite
static const int kAtlasPx   = kAtlasGrid * kCellPx; // 256x256 RGBA8 texture

typedef struct __attribute__((aligned(16))) {
    float x;
    float y;
    float size;
    float angle;
    float alpha;
    float uvMinX;
    float uvMinY;
    float pad;
} MetalSnowInstance;

typedef struct {
    simd_float2 viewportSize;
    float uvCellSize;
    float pad;
} MetalSnowUniforms;

static NSString *const kSnowShaderSource = @""
"#include <metal_stdlib>\n"
"using namespace metal;\n"
"\n"
"struct SnowInstance {\n"
"    float x;\n"
"    float y;\n"
"    float size;\n"
"    float angle;\n"
"    float alpha;\n"
"    float uvMinX;\n"
"    float uvMinY;\n"
"    float pad;\n"
"};\n"
"\n"
"struct SnowUniforms {\n"
"    float2 viewportSize;\n"
"    float uvCellSize;\n"
"    float pad;\n"
"};\n"
"\n"
"struct VertexOut {\n"
"    float4 position [[position]];\n"
"    float2 uv;\n"
"    float alpha;\n"
"};\n"
"\n"
"constant float2 kQuadPos[6] = {\n"
"    float2(-0.5, -0.5), float2( 0.5, -0.5), float2(-0.5,  0.5),\n"
"    float2( 0.5, -0.5), float2( 0.5,  0.5), float2(-0.5,  0.5)\n"
"};\n"
"\n"
"constant float2 kQuadUV[6] = {\n"
"    float2(0.0, 0.0), float2(1.0, 0.0), float2(0.0, 1.0),\n"
"    float2(1.0, 0.0), float2(1.0, 1.0), float2(0.0, 1.0)\n"
"};\n"
"\n"
"vertex VertexOut snow_vertex(uint vid [[vertex_id]],\n"
"                             uint iid [[instance_id]],\n"
"                             const device SnowInstance *instances [[buffer(0)]],\n"
"                             constant SnowUniforms &u [[buffer(1)]]) {\n"
"    SnowInstance inst = instances[iid];\n"
"    float2 local = kQuadPos[vid] * inst.size;\n"
"    float c = cos(inst.angle);\n"
"    float s = sin(inst.angle);\n"
"    float2 rotated = float2(local.x * c - local.y * s,\n"
"                            local.x * s + local.y * c);\n"
"    float2 world = float2(inst.x, inst.y) + rotated;\n"
"\n"
"    float2 ndc;\n"
"    ndc.x = (world.x / u.viewportSize.x) * 2.0 - 1.0;\n"
"    ndc.y = 1.0 - (world.y / u.viewportSize.y) * 2.0;\n"
"\n"
"    VertexOut out;\n"
"    out.position = float4(ndc, 0.0, 1.0);\n"
"    // Inset UV slightly inside cell to avoid atlas edge bleeding under linear filtering\n"
"    float inset = 0.008;\n"
"    float2 cellUV = mix(float2(inset), float2(1.0 - inset), kQuadUV[vid]);\n"
"    out.uv = float2(inst.uvMinX, inst.uvMinY) + cellUV * u.uvCellSize;\n"
"    out.alpha = inst.alpha;\n"
"    return out;\n"
"}\n"
"\n"
"fragment float4 snow_fragment(VertexOut in [[stage_in]],\n"
"                              texture2d<float> atlas [[texture(0)]]) {\n"
"    constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);\n"
"    float4 tex = atlas.sample(s, in.uv);\n"
"    // Texture is premultiplied alpha; scale all 4 channels by instance alpha\n"
"    return tex * in.alpha;\n"
"}\n";

// Shared GPU device/pipeline/atlas across all monitors so multi-monitor setup uses minimal VRAM & startup time!
@interface MetalSharedResources : NSObject
@property (nonatomic, strong) id<MTLDevice> device;
@property (nonatomic, strong) id<MTLCommandQueue> queue;
@property (nonatomic, strong) id<MTLRenderPipelineState> pipeline;
@property (nonatomic, strong) id<MTLTexture> atlas;
+ (instancetype)shared;
@end

@implementation MetalSharedResources

+ (instancetype)shared {
    static MetalSharedResources *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[MetalSharedResources alloc] init];
    });
    return inst;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _device = MTLCreateSystemDefaultDevice();
        if (!_device) return self;

        _queue = [_device newCommandQueue];
        if (!_queue) { _device = nil; return self; }

        NSError *err = nil;
        id<MTLLibrary> lib = [_device newLibraryWithSource:kSnowShaderSource options:nil error:&err];
        if (!lib) {
            NSLog(@"[Solstice Metal] Shader compile failed: %@", err);
            _device = nil;
            return self;
        }

        id<MTLFunction> vertFn = [lib newFunctionWithName:@"snow_vertex"];
        id<MTLFunction> fragFn = [lib newFunctionWithName:@"snow_fragment"];

        MTLRenderPipelineDescriptor *desc = [[MTLRenderPipelineDescriptor alloc] init];
        desc.vertexFunction = vertFn;
        desc.fragmentFunction = fragFn;
        MTLRenderPipelineColorAttachmentDescriptor *att = desc.colorAttachments[0];
        att.pixelFormat = MTLPixelFormatBGRA8Unorm;
        att.blendingEnabled = YES;
        att.rgbBlendOperation = MTLBlendOperationAdd;
        att.alphaBlendOperation = MTLBlendOperationAdd;
        att.sourceRGBBlendFactor = MTLBlendFactorOne;
        att.destinationRGBBlendFactor = MTLBlendFactorOneMinusSourceAlpha;
        att.sourceAlphaBlendFactor = MTLBlendFactorOne;
        att.destinationAlphaBlendFactor = MTLBlendFactorOneMinusSourceAlpha;

        _pipeline = [_device newRenderPipelineStateWithDescriptor:desc error:&err];
        if (!_pipeline) {
            NSLog(@"[Solstice Metal] Pipeline failed: %@", err);
            _device = nil;
            return self;
        }

        _atlas = [self buildSpriteAtlasTexture];
        if (!_atlas) {
            _device = nil;
            return self;
        }
    }
    return self;
}

- (void)drawSpriteSlot:(int)slot inContext:(CGContextRef)ctx drawBlock:(void (^)(CGFloat s))block {
    int col = slot % kAtlasGrid;
    int row = slot / kAtlasGrid;
    CGFloat x0 = (CGFloat)(col * kCellPx);
    CGFloat y0 = (CGFloat)(row * kCellPx);
    CGContextSaveGState(ctx);
    CGContextClipToRect(ctx, CGRectMake(x0, y0, kCellPx, kCellPx));
    CGContextTranslateCTM(ctx, x0, y0);
    block((CGFloat)kCellPx);
    CGContextRestoreGState(ctx);
}

- (id<MTLTexture>)buildSpriteAtlasTexture {
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    size_t bytesPerRow = (size_t)kAtlasPx * 4;
    void *pixels = calloc((size_t)kAtlasPx * (size_t)kAtlasPx, 4);
    if (!pixels) { CGColorSpaceRelease(cs); return nil; }

    CGContextRef ctx = CGBitmapContextCreate(
        pixels, (size_t)kAtlasPx, (size_t)kAtlasPx, 8, bytesPerRow, cs,
        kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big
    );
    if (!ctx) {
        free(pixels);
        CGColorSpaceRelease(cs);
        return nil;
    }

    // Flip context so row 0 in memory is y=0 (matching Metal UV top-left origin)
    CGContextTranslateCTM(ctx, 0, kAtlasPx);
    CGContextScaleCTM(ctx, 1.0, -1.0);

    // Slot 0: Soft bokeh snow dot
    [self drawSpriteSlot:0 inContext:ctx drawBlock:^(CGFloat s) {
        CGFloat comps[12] = {
            1.0, 1.0, 1.0, 1.0,
            0.94, 0.97, 1.0, 0.85,
            0.88, 0.95, 1.0, 0.0
        };
        CGFloat locs[3] = { 0.0, 0.45, 1.0 };
        CGGradientRef grad = CGGradientCreateWithColorComponents(cs, comps, locs, 3);
        CGPoint center = CGPointMake(s * 0.5, s * 0.5);
        CGContextDrawRadialGradient(ctx, grad, center, 0, center, s * 0.46, 0);
        CGGradientRelease(grad);
    }];

    // Slot 1: Fluffy irregular 4-lobe snow tuft (ambient tufts & powder mist)
    [self drawSpriteSlot:1 inContext:ctx drawBlock:^(CGFloat s) {
        CGContextSetRGBFillColor(ctx, 0.96, 0.98, 1.0, 0.88);
        CGContextFillEllipseInRect(ctx, CGRectMake(s * 0.22, s * 0.20, s * 0.44, s * 0.42));
        CGContextFillEllipseInRect(ctx, CGRectMake(s * 0.36, s * 0.32, s * 0.44, s * 0.40));
        CGContextFillEllipseInRect(ctx, CGRectMake(s * 0.16, s * 0.38, s * 0.38, s * 0.38));
        CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, 0.96);
        CGContextFillEllipseInRect(ctx, CGRectMake(s * 0.28, s * 0.26, s * 0.40, s * 0.38));
    }];

    // Slot 2: Crisp 6-pointed dendrite crystal
    [self drawSpriteSlot:2 inContext:ctx drawBlock:^(CGFloat s) {
        CGFloat c = s * 0.5;
        CGFloat arm = s * 0.41;
        CGContextSetRGBFillColor(ctx, 0.92, 0.97, 1.0, 0.45);
        CGContextFillEllipseInRect(ctx, CGRectMake(c - arm * 0.45, c - arm * 0.45, arm * 0.9, arm * 0.9));

        CGContextSetRGBStrokeColor(ctx, 1.0, 1.0, 1.0, 0.97);
        CGContextSetLineCap(ctx, kCGLineCapRound);
        for (int i = 0; i < 6; i++) {
            CGFloat ang = i * (M_PI / 3.0);
            CGFloat dx = cos(ang);
            CGFloat dy = sin(ang);
            CGContextSetLineWidth(ctx, 2.5);
            CGContextMoveToPoint(ctx, c, c);
            CGContextAddLineToPoint(ctx, c + dx * arm, c + dy * arm);
            CGContextStrokePath(ctx);

            CGFloat bx = c + dx * arm * 0.62;
            CGFloat by = c + dy * arm * 0.62;
            CGFloat bLen = arm * 0.30;
            CGContextSetLineWidth(ctx, 1.8);
            CGContextMoveToPoint(ctx, bx, by);
            CGContextAddLineToPoint(ctx, bx + cos(ang + 0.72) * bLen, by + sin(ang + 0.72) * bLen);
            CGContextMoveToPoint(ctx, bx, by);
            CGContextAddLineToPoint(ctx, bx + cos(ang - 0.72) * bLen, by + sin(ang - 0.72) * bLen);
            CGContextStrokePath(ctx);
        }
    }];

    // Slots 3..8: 6 distinct irregular broken-snow slab/chunk shapes
    for (int v = 0; v < 6; v++) {
        [self drawSpriteSlot:(3 + v) inContext:ctx drawBlock:^(CGFloat s) {
            CGMutablePathRef path = CGPathCreateMutable();
            switch (v) {
                case 0: // Wide broken roof-snow slab (elongated & jagged)
                    CGPathMoveToPoint(path, NULL, s * 0.08, s * 0.56);
                    CGPathAddLineToPoint(path, NULL, s * 0.22, s * 0.32);
                    CGPathAddLineToPoint(path, NULL, s * 0.52, s * 0.28);
                    CGPathAddLineToPoint(path, NULL, s * 0.78, s * 0.34);
                    CGPathAddLineToPoint(path, NULL, s * 0.92, s * 0.50);
                    CGPathAddLineToPoint(path, NULL, s * 0.84, s * 0.68);
                    CGPathAddLineToPoint(path, NULL, s * 0.56, s * 0.72);
                    CGPathAddLineToPoint(path, NULL, s * 0.28, s * 0.66);
                    CGPathAddLineToPoint(path, NULL, s * 0.12, s * 0.68);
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
                    CGPathMoveToPoint(path, NULL, s * 0.06, s * 0.44);
                    CGPathAddLineToPoint(path, NULL, s * 0.30, s * 0.36);
                    CGPathAddLineToPoint(path, NULL, s * 0.68, s * 0.32);
                    CGPathAddLineToPoint(path, NULL, s * 0.94, s * 0.40);
                    CGPathAddLineToPoint(path, NULL, s * 0.90, s * 0.58);
                    CGPathAddLineToPoint(path, NULL, s * 0.60, s * 0.56);
                    CGPathAddLineToPoint(path, NULL, s * 0.36, s * 0.64);
                    CGPathAddLineToPoint(path, NULL, s * 0.10, s * 0.58);
                    break;
                case 3: // Asymmetric bumpy drift chunk
                    CGPathMoveToPoint(path, NULL, s * 0.12, s * 0.52);
                    CGPathAddLineToPoint(path, NULL, s * 0.24, s * 0.22);
                    CGPathAddLineToPoint(path, NULL, s * 0.48, s * 0.14);
                    CGPathAddLineToPoint(path, NULL, s * 0.70, s * 0.28);
                    CGPathAddLineToPoint(path, NULL, s * 0.88, s * 0.46);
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
                default: // Ragged crumbling cluster of snow bits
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

            CGContextSetRGBFillColor(ctx, 0.95, 0.98, 1.0, 0.96);
            CGContextAddPath(ctx, path);
            CGContextFillPath(ctx);

            CGContextSaveGState(ctx);
            CGContextAddPath(ctx, path);
            CGContextClip(ctx);
            CGContextSetRGBFillColor(ctx, 0.78, 0.88, 0.98, 0.52);
            CGContextFillRect(ctx, CGRectMake(0, s * 0.56, s, s * 0.44));
            CGContextRestoreGState(ctx);

            CGContextSetRGBStrokeColor(ctx, 1.0, 1.0, 1.0, 0.92);
            CGContextSetLineWidth(ctx, 1.8);
            CGContextSetLineJoin(ctx, kCGLineJoinRound);
            CGContextAddPath(ctx, path);
            CGContextStrokePath(ctx);
            CGPathRelease(path);
        }];
    }

    MTLTextureDescriptor *texDesc = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm
                                                                                       width:(NSUInteger)kAtlasPx
                                                                                      height:(NSUInteger)kAtlasPx
                                                                                   mipmapped:NO];
    texDesc.usage = MTLTextureUsageShaderRead;
    id<MTLTexture> tex = [_device newTextureWithDescriptor:texDesc];
    if (tex) {
        [tex replaceRegion:MTLRegionMake2D(0, 0, (NSUInteger)kAtlasPx, (NSUInteger)kAtlasPx)
               mipmapLevel:0
                 withBytes:pixels
               bytesPerRow:bytesPerRow];
    }

    CGContextRelease(ctx);
    free(pixels);
    CGColorSpaceRelease(cs);
    return tex;
}

@end

@implementation MetalSnowView {
    CAMetalLayer *_metalLayer;
    id<MTLBuffer> _instanceBuffers[3];
    NSUInteger _bufferIndex;
    BOOL _isClear;
    CGSize _lastDrawableSize;
    NSInteger _consecutiveNilDrawables;
}

- (CAMetalLayer *)buildMetalLayer {
    CAMetalLayer *layer = [CAMetalLayer layer];
    MetalSharedResources *res = [MetalSharedResources shared];
    if (res.device) {
        layer.device = res.device;
        layer.pixelFormat = MTLPixelFormatBGRA8Unorm;
        layer.framebufferOnly = YES;
        layer.opaque = NO;
        layer.backgroundColor = [NSColor clearColor].CGColor;
        CGColorSpaceRef srgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        if (srgb) {
            layer.colorspace = srgb;
            CGColorSpaceRelease(srgb);
        }
        if (@available(macOS 10.15, *)) {
            layer.wantsExtendedDynamicRangeContent = NO;
        }
        layer.presentsWithTransaction = NO;
        layer.displaySyncEnabled = NO;
        layer.maximumDrawableCount = 3; // 3 prevents drawable starvation on newer macOS compositors
        layer.allowsNextDrawableTimeout = YES;
    }
    return layer;
}

- (BOOL)isOpaque { return NO; }
- (NSView *)hitTest:(NSPoint)point { return nil; }

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        MetalSharedResources *res = [MetalSharedResources shared];
        BOOL disableMetal = [[NSUserDefaults standardUserDefaults] boolForKey:@"snow_disableMetal"];
        _metalAvailable = (!disableMetal && res.device != nil && res.pipeline != nil && res.atlas != nil);
        if (_metalAvailable) {
            // Explicit Apple layer-hosting pattern: set self.layer BEFORE self.wantsLayer = YES
            // so AppKit NEVER replaces our CAMetalLayer or resets opaque=NO across macOS versions!
            _metalLayer = [self buildMetalLayer];
            self.layer = _metalLayer;
            self.wantsLayer = YES;
            self.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;

            NSUInteger bufSize = (NSUInteger)kMaxMetalInstances * sizeof(MetalSnowInstance);
            for (int i = 0; i < 3; i++) {
                _instanceBuffers[i] = [res.device newBufferWithLength:bufSize options:MTLResourceStorageModeShared];
            }
            [self syncDrawableSize];
        }
        _isClear = NO;
        _consecutiveNilDrawables = 0;
    }
    return self;
}

- (void)syncDrawableSize {
    if (!_metalLayer) return;
    _metalLayer.frame = self.bounds;
    CGFloat scale = self.window.backingScaleFactor;
    if (scale <= 0.0) scale = [NSScreen mainScreen].backingScaleFactor;
    if (scale <= 0.0) scale = 2.0;
    _metalLayer.contentsScale = scale;
    CGSize target = CGSizeMake(MAX(1.0, round(self.bounds.size.width * scale)),
                               MAX(1.0, round(self.bounds.size.height * scale)));
    if (!CGSizeEqualToSize(target, _lastDrawableSize)) {
        _metalLayer.drawableSize = target;
        _lastDrawableSize = target;
    }
}

- (void)layout {
    [super layout];
    [self syncDrawableSize];
}

- (void)viewDidMoveToWindow {
    [super viewDidMoveToWindow];
    [self syncDrawableSize];
}

- (void)viewDidChangeBackingProperties {
    [super viewDidChangeBackingProperties];
    [self syncDrawableSize];
}

- (void)clearIfNeeded {
    if (!_metalAvailable || _isClear) return;
    [self renderFlakes:NULL count:0];
}

- (void)renderFlakes:(const SnowFlake *)flakes count:(NSInteger)count {
    if (!_metalAvailable || !_metalLayer) return;
    if (count <= 0 && _isClear) return;

    [self syncDrawableSize];

    @autoreleasepool {
        id<CAMetalDrawable> drawable = [_metalLayer nextDrawable];
        if (!drawable) {
            _consecutiveNilDrawables++;
            // If Metal drawables fail repeatedly (e.g. VM or future macOS compositor quirk),
            // cleanly fall back to the CoreGraphics snow sprite renderer!
            if (_consecutiveNilDrawables >= 15) {
                NSLog(@"[Solstice Metal] Repeated nil drawables — switching to CoreGraphics fallback.");
                _metalAvailable = NO;
                self.hidden = YES;
            }
            return;
        }
        _consecutiveNilDrawables = 0;

        MetalSharedResources *res = [MetalSharedResources shared];
        id<MTLCommandBuffer> cmdBuf = [res.queue commandBuffer];
        if (!cmdBuf) return;

        MTLRenderPassDescriptor *rpd = [MTLRenderPassDescriptor renderPassDescriptor];
        rpd.colorAttachments[0].texture = drawable.texture;
        rpd.colorAttachments[0].loadAction = MTLLoadActionClear;
        rpd.colorAttachments[0].storeAction = MTLStoreActionStore;
        rpd.colorAttachments[0].clearColor = MTLClearColorMake(0.0, 0.0, 0.0, 0.0);

        id<MTLRenderCommandEncoder> enc = [cmdBuf renderCommandEncoderWithDescriptor:rpd];
        if (!enc) return;

        NSInteger drawCount = MIN(count, kMaxMetalInstances);
        if (drawCount > 0 && flakes != NULL) {
            id<MTLBuffer> instBuf = _instanceBuffers[_bufferIndex];
            _bufferIndex = (_bufferIndex + 1) % 3;
            MetalSnowInstance *dst = (MetalSnowInstance *)instBuf.contents;

            const float cellStep = 1.0f / (float)kAtlasGrid;
            for (NSInteger i = 0; i < drawCount; i++) {
                SnowFlake f = flakes[i];
                int slot = 0;
                float scaleMul = 2.4f;
                float angle = 0.0f;

                if (f.kind == FlakeKindCrystal) {
                    slot = 2;
                    scaleMul = 2.8f;
                    angle = (float)f.angle;
                } else if (f.kind == FlakeKindTuft || f.kind == FlakeKindPowder) {
                    slot = 1;
                    scaleMul = 2.4f;
                } else if (f.kind == FlakeKindClod) {
                    slot = 3 + (f.variant % 6);
                    scaleMul = 2.9f;
                    angle = (float)f.angle;
                }

                int col = slot % kAtlasGrid;
                int row = slot / kAtlasGrid;
                dst[i].x = (float)f.x;
                dst[i].y = (float)f.y;
                dst[i].size = (float)(f.radius * scaleMul);
                dst[i].angle = angle;
                dst[i].alpha = (float)f.alpha;
                dst[i].uvMinX = (float)col * cellStep;
                dst[i].uvMinY = (float)row * cellStep;
                dst[i].pad = 0.0f;
            }

            MetalSnowUniforms uniforms;
            uniforms.viewportSize = simd_make_float2((float)MAX(1.0, self.bounds.size.width),
                                                     (float)MAX(1.0, self.bounds.size.height));
            uniforms.uvCellSize = cellStep;
            uniforms.pad = 0.0f;

            [enc setRenderPipelineState:res.pipeline];
            [enc setVertexBuffer:instBuf offset:0 atIndex:0];
            [enc setVertexBytes:&uniforms length:sizeof(uniforms) atIndex:1];
            [enc setFragmentTexture:res.atlas atIndex:0];
            [enc drawPrimitives:MTLPrimitiveTypeTriangle
                    vertexStart:0
                    vertexCount:6
                  instanceCount:(NSUInteger)drawCount];
            _isClear = NO;
        } else {
            _isClear = YES;
        }

        [enc endEncoding];
        [cmdBuf presentDrawable:drawable];
        [cmdBuf commit];
    }
}

@end
