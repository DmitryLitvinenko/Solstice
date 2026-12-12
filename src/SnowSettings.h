#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, GarlandPattern) {
    GarlandPatternTwinkle = 0,
    GarlandPatternWave = 1,
    GarlandPatternChase = 2,
    GarlandPatternWarmGlow = 3
};

typedef NS_ENUM(NSInteger, GarlandPreset) {
    GarlandPresetTopBar = 0,
    GarlandPresetAllWindows = 1,
    GarlandPresetTopAndWindows = 2,
    GarlandPresetFrame = 3,
    GarlandPresetOff = 4
};

typedef NS_ENUM(NSInteger, GarlandPalette) {
    GarlandPaletteClassic = 0,
    GarlandPaletteWarmGold = 1,
    GarlandPaletteIceBlue = 2,
    GarlandPaletteCandy = 3
};

typedef NS_ENUM(NSInteger, CatCoat) {
    CatCoatGinger = 0,
    CatCoatTuxedo = 1,
    CatCoatSnow = 2,
    CatCoatGray = 3
};

typedef NS_ENUM(NSInteger, CatScarf) {
    CatScarfRed = 0,
    CatScarfBlue = 1,
    CatScarfGreen = 2,
    CatScarfNone = 3
};

typedef NS_ENUM(NSInteger, CatBehavior) {
    CatBehaviorAuto = 0,
    CatBehaviorFollowCursor = 1,
    CatBehaviorBottomOnly = 2,
    CatBehaviorSleep = 3
};

typedef NS_ENUM(NSInteger, AudioMode) {
    AudioModeOff = 0,
    AudioModeHearth = 1,   // Fireplace + Winter Wind
    AudioModeCosmic = 2,   // Deep Space Relax Ambient
    AudioModeChimes = 3    // Gentle Winter Music Box
};

@interface SnowSettings : NSObject

@property (nonatomic, assign) BOOL isEnabled;
@property (nonatomic, assign) double intensity;          // 50 .. 550
@property (nonatomic, assign) double flakeSize;          // 0.6 .. 1.8
@property (nonatomic, assign) double wind;               // -1.0 .. 1.0
@property (nonatomic, assign) double maxDriftHeight;     // 8 .. 140
@property (nonatomic, assign) BOOL accumulateOnWindows;
@property (nonatomic, assign) BOOL accumulateOnBottom;
@property (nonatomic, assign) BOOL cursorInteraction;
@property (nonatomic, assign) BOOL showTree;
@property (nonatomic, assign) BOOL showIcicles;
@property (nonatomic, assign) BOOL showCornerFrost;

// Garlands
@property (nonatomic, assign) GarlandPreset garlandPreset;
@property (nonatomic, assign) GarlandPattern garlandPattern;
@property (nonatomic, assign) GarlandPalette garlandPalette;
@property (nonatomic, assign) double garlandSag;         // 0.5 .. 2.2

// Cat
@property (nonatomic, assign) BOOL showCat;
@property (nonatomic, assign) CatCoat catCoat;
@property (nonatomic, assign) CatScarf catScarf;
@property (nonatomic, assign) CatBehavior catBehavior;
@property (nonatomic, assign) BOOL catLaserActive;       // runtime play toggle
@property (nonatomic, assign) BOOL showSquidward;        // Labs experimental toggle

// Ambient Audio
@property (nonatomic, assign) AudioMode audioMode;
@property (nonatomic, assign) double audioVolume;        // 0.0 .. 1.0

+ (instancetype)shared;
- (void)applyPreset:(NSInteger)presetIndex; // 0 = Only Snow, 1 = Focus, 2 = Christmas, 3 = Blizzard
- (void)save;

@end
