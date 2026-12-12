#import "SnowSettings.h"

@implementation SnowSettings

+ (instancetype)shared {
    static SnowSettings *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SnowSettings alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
        _isEnabled = [d objectForKey:@"snow_isEnabled"] ? [d boolForKey:@"snow_isEnabled"] : YES;
        _intensity = [d objectForKey:@"snow_intensity"] ? [d doubleForKey:@"snow_intensity"] : 240.0;
        _flakeSize = [d objectForKey:@"snow_flakeSize"] ? [d doubleForKey:@"snow_flakeSize"] : 1.0;
        _wind = [d objectForKey:@"snow_wind"] ? [d doubleForKey:@"snow_wind"] : 0.15;
        _maxDriftHeight = [d objectForKey:@"snow_maxDriftHeight"] ? [d doubleForKey:@"snow_maxDriftHeight"] : 48.0;
        _accumulateOnWindows = [d objectForKey:@"snow_accumulateOnWindows"] ? [d boolForKey:@"snow_accumulateOnWindows"] : YES;
        _accumulateOnBottom = [d objectForKey:@"snow_accumulateOnBottom"] ? [d boolForKey:@"snow_accumulateOnBottom"] : YES;
        _cursorInteraction = [d objectForKey:@"snow_cursorInteraction"] ? [d boolForKey:@"snow_cursorInteraction"] : YES;
        _showTree = [d objectForKey:@"snow_showTree"] ? [d boolForKey:@"snow_showTree"] : YES;
        _showIcicles = [d objectForKey:@"snow_showIcicles"] ? [d boolForKey:@"snow_showIcicles"] : NO;
        _showCornerFrost = [d objectForKey:@"snow_showCornerFrost"] ? [d boolForKey:@"snow_showCornerFrost"] : YES;

        _garlandPreset = [d objectForKey:@"snow_garlandPreset"] ? (GarlandPreset)[d integerForKey:@"snow_garlandPreset"] : GarlandPresetTopBar;
        _garlandPattern = [d objectForKey:@"snow_garlandPattern"] ? (GarlandPattern)[d integerForKey:@"snow_garlandPattern"] : GarlandPatternTwinkle;
        _garlandPalette = [d objectForKey:@"snow_garlandPalette"] ? (GarlandPalette)[d integerForKey:@"snow_garlandPalette"] : GarlandPaletteClassic;
        _garlandSag = [d objectForKey:@"snow_garlandSag"] ? [d doubleForKey:@"snow_garlandSag"] : 1.25;

        _showCat = [d objectForKey:@"snow_showCat"] ? [d boolForKey:@"snow_showCat"] : YES;
        _catCoat = [d objectForKey:@"snow_catCoat"] ? (CatCoat)[d integerForKey:@"snow_catCoat"] : CatCoatGinger;
        _catScarf = [d objectForKey:@"snow_catScarf"] ? (CatScarf)[d integerForKey:@"snow_catScarf"] : CatScarfRed;
        _catBehavior = [d objectForKey:@"snow_catBehavior"] ? (CatBehavior)[d integerForKey:@"snow_catBehavior"] : CatBehaviorAuto;
        _catLaserActive = NO;
        _showSquidward = [d objectForKey:@"snow_showSquidward"] ? [d boolForKey:@"snow_showSquidward"] : NO;
        _audioMode = [d objectForKey:@"snow_audioMode"] ? (AudioMode)[d integerForKey:@"snow_audioMode"] : AudioModeOff;
        _audioVolume = [d objectForKey:@"snow_audioVolume"] ? [d doubleForKey:@"snow_audioVolume"] : 0.45;
    }
    return self;
}

- (void)applyPreset:(NSInteger)presetIndex {
    if (presetIndex == 0) {
        // Only Snow — clean pure snowfall & organic drifts, zero clutter
        _isEnabled = YES;
        _intensity = 240.0;
        _flakeSize = 1.0;
        _wind = 0.14;
        _maxDriftHeight = 46.0;
        _accumulateOnWindows = YES;
        _accumulateOnBottom = YES;
        _showTree = NO;
        _showCat = NO;
        _garlandPreset = GarlandPresetOff;
        _showIcicles = NO;
        _showCornerFrost = NO;
        _catLaserActive = NO;
    } else if (presetIndex == 1) {
        // Focus — subtle gentle snow + warm minimal top lights
        _isEnabled = YES;
        _intensity = 85.0;
        _flakeSize = 0.8;
        _wind = 0.05;
        _maxDriftHeight = 18.0;
        _accumulateOnWindows = NO;
        _accumulateOnBottom = YES;
        _showTree = NO;
        _showCat = NO;
        _garlandPreset = GarlandPresetTopBar;
        _garlandPattern = GarlandPatternWarmGlow;
        _garlandPalette = GarlandPaletteWarmGold;
        _showIcicles = NO;
        _showCornerFrost = NO;
        _catLaserActive = NO;
    } else if (presetIndex == 2) {
        // Christmas — warm, cozy golden holiday atmosphere
        _isEnabled = YES;
        _intensity = 240.0;
        _flakeSize = 1.05;
        _wind = 0.14;
        _maxDriftHeight = 52.0;
        _accumulateOnWindows = YES;
        _accumulateOnBottom = YES;
        _showTree = YES;
        _showCat = YES;
        _garlandPreset = GarlandPresetTopAndWindows;
        _garlandPattern = GarlandPatternWarmGlow;
        _garlandPalette = GarlandPaletteWarmGold;
        _showIcicles = NO;
        _showCornerFrost = YES;
    } else {
        // Blizzard — powerful raging winter storm, strong gusts & deep drifts!
        _isEnabled = YES;
        _intensity = 920.0;
        _flakeSize = 1.25;
        _wind = 0.96;
        _maxDriftHeight = 125.0;
        _accumulateOnWindows = YES;
        _accumulateOnBottom = YES;
        _garlandPreset = GarlandPresetTopBar;
        _garlandPattern = GarlandPatternTwinkle;
        _garlandPalette = GarlandPaletteIceBlue;
        _showIcicles = YES;
        _showCornerFrost = YES;
    }
    [self save];
}

- (void)save {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d setBool:self.isEnabled forKey:@"snow_isEnabled"];
    [d setDouble:self.intensity forKey:@"snow_intensity"];
    [d setDouble:self.flakeSize forKey:@"snow_flakeSize"];
    [d setDouble:self.wind forKey:@"snow_wind"];
    [d setDouble:self.maxDriftHeight forKey:@"snow_maxDriftHeight"];
    [d setBool:self.accumulateOnWindows forKey:@"snow_accumulateOnWindows"];
    [d setBool:self.accumulateOnBottom forKey:@"snow_accumulateOnBottom"];
    [d setBool:self.cursorInteraction forKey:@"snow_cursorInteraction"];
    [d setBool:self.showTree forKey:@"snow_showTree"];
    [d setBool:self.showIcicles forKey:@"snow_showIcicles"];
    [d setBool:self.showCornerFrost forKey:@"snow_showCornerFrost"];
    [d setInteger:self.garlandPreset forKey:@"snow_garlandPreset"];
    [d setInteger:self.garlandPattern forKey:@"snow_garlandPattern"];
    [d setInteger:self.garlandPalette forKey:@"snow_garlandPalette"];
    [d setDouble:self.garlandSag forKey:@"snow_garlandSag"];
    [d setBool:self.showCat forKey:@"snow_showCat"];
    [d setInteger:self.catCoat forKey:@"snow_catCoat"];
    [d setInteger:self.catScarf forKey:@"snow_catScarf"];
    [d setInteger:self.catBehavior forKey:@"snow_catBehavior"];
    [d setBool:self.showSquidward forKey:@"snow_showSquidward"];
    [d setInteger:self.audioMode forKey:@"snow_audioMode"];
    [d setDouble:self.audioVolume forKey:@"snow_audioVolume"];
}

@end
