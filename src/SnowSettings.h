#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, GarlandPattern) {
    GarlandPatternTwinkle = 0,
    GarlandPatternWave = 1,
    GarlandPatternChase = 2,
    GarlandPatternPulse = 3,
    GarlandPatternSparkle = 4,
    GarlandPatternSteady = 5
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
    GarlandPaletteCandy = 3,
    GarlandPaletteAurora = 4,
    GarlandPaletteSunset = 5,
    GarlandPaletteNeon = 6,
    GarlandPaletteCustom = 7
};

typedef NS_ENUM(NSInteger, CatCoat) {
    CatCoatBengal = 0,
    CatCoatGinger = 1,
    CatCoatTuxedo = 2,
    CatCoatSnow = 3,
    CatCoatGray = 4
};

typedef NS_ENUM(NSInteger, CatHat) {
    CatHatNone = 0,
    CatHatSanta = 1,
    CatHatBeanie = 2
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
@property (nonatomic, assign) BOOL showSnow;
@property (nonatomic, assign) double intensity;          // 0 .. 1000
@property (nonatomic, assign) double flakeSize;          // 0.6 .. 1.8
@property (nonatomic, assign) double wind;               // -1.0 .. 1.0
@property (nonatomic, assign) double maxDriftHeight;     // 8 .. 140
@property (nonatomic, assign) BOOL accumulateOnWindows;
@property (nonatomic, assign) BOOL accumulateOnBottom;
@property (nonatomic, assign) BOOL cursorInteraction;
@property (nonatomic, assign) BOOL showTree;
@property (nonatomic, assign) BOOL showCornerFrost;

// Garlands
@property (nonatomic, assign) GarlandPreset garlandPreset;
@property (nonatomic, assign) GarlandPattern garlandPattern;
@property (nonatomic, assign) GarlandPalette garlandPalette;
@property (nonatomic, assign) double garlandSag;         // 0.3 .. 2.5
@property (nonatomic, assign) double garlandSpeed;       // 0.2 .. 3.0
@property (nonatomic, assign) double garlandBrightness;  // 0.3 .. 1.5
@property (nonatomic, assign) double garlandBulbSize;    // 0.7 .. 1.5
@property (nonatomic, assign) double garlandCustomR;     // 0.0 .. 1.0
@property (nonatomic, assign) double garlandCustomG;     // 0.0 .. 1.0
@property (nonatomic, assign) double garlandCustomB;     // 0.0 .. 1.0

// Cat
@property (nonatomic, assign) BOOL showCat;
@property (nonatomic, assign) CatCoat catCoat;
@property (nonatomic, assign) CatHat catHat;
@property (nonatomic, assign) CatScarf catScarf;
@property (nonatomic, assign) CatBehavior catBehavior;
@property (nonatomic, assign) BOOL catLaserActive;       // runtime play toggle
@property (nonatomic, assign) BOOL showSquidward;        // Labs experimental toggle

// Ambient Music & Action Sound Effects (independent controls)
@property (nonatomic, assign) AudioMode audioMode;
@property (nonatomic, assign) double audioVolume;        // 0.0 .. 1.0
@property (nonatomic, assign) BOOL soundEffectsEnabled;  // Cat, sleigh bells, tornado, mini-game chimes

// UX State & Smart Pause
@property (nonatomic, assign) NSInteger activePresetIndex; // 0..3 or -1 (Custom)
@property (nonatomic, assign) BOOL pauseInFullscreen;
@property (nonatomic, assign) BOOL pauseOnLowPower;

+ (instancetype)shared;
- (void)applyPreset:(NSInteger)presetIndex; // 0 = Focus, 1 = Cozy, 2 = Aurora, 3 = Blizzard
- (void)resetToCleanSnow;
- (void)save;

@end
