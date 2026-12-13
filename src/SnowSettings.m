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
        _showSnow = [d objectForKey:@"snow_showSnow"] ? [d boolForKey:@"snow_showSnow"] : YES;
        _intensity = [d objectForKey:@"snow_intensity"] ? [d doubleForKey:@"snow_intensity"] : 150.0;
        _flakeSize = [d objectForKey:@"snow_flakeSize"] ? [d doubleForKey:@"snow_flakeSize"] : 0.9;
        _wind = [d objectForKey:@"snow_wind"] ? [d doubleForKey:@"snow_wind"] : 0.08;
        _maxDriftHeight = [d objectForKey:@"snow_maxDriftHeight"] ? [d doubleForKey:@"snow_maxDriftHeight"] : 42.0;
        _accumulateOnWindows = [d objectForKey:@"snow_accumulateOnWindows"] ? [d boolForKey:@"snow_accumulateOnWindows"] : YES;
        _accumulateOnBottom = [d objectForKey:@"snow_accumulateOnBottom"] ? [d boolForKey:@"snow_accumulateOnBottom"] : YES;
        _cursorInteraction = [d objectForKey:@"snow_cursorInteraction"] ? [d boolForKey:@"snow_cursorInteraction"] : YES;
        _showTree = [d objectForKey:@"snow_showTree"] ? [d boolForKey:@"snow_showTree"] : NO;
        _showCornerFrost = [d objectForKey:@"snow_showCornerFrost"] ? [d boolForKey:@"snow_showCornerFrost"] : NO;

        _garlandPreset = [d objectForKey:@"snow_garlandPreset"] ? (GarlandPreset)[d integerForKey:@"snow_garlandPreset"] : GarlandPresetTopBar;
        _garlandPattern = [d objectForKey:@"snow_garlandPattern"] ? (GarlandPattern)[d integerForKey:@"snow_garlandPattern"] : GarlandPatternSteady;
        _garlandPalette = [d objectForKey:@"snow_garlandPalette"] ? (GarlandPalette)[d integerForKey:@"snow_garlandPalette"] : GarlandPaletteWarmGold;
        _garlandSag = [d objectForKey:@"snow_garlandSag"] ? [d doubleForKey:@"snow_garlandSag"] : 1.25;
        _garlandSpeed = [d objectForKey:@"snow_garlandSpeed"] ? [d doubleForKey:@"snow_garlandSpeed"] : 0.8;
        _garlandBrightness = [d objectForKey:@"snow_garlandBrightness"] ? [d doubleForKey:@"snow_garlandBrightness"] : 0.82;
        _garlandBulbSize = [d objectForKey:@"snow_garlandBulbSize"] ? [d doubleForKey:@"snow_garlandBulbSize"] : 0.95;
        _garlandCustomR = [d objectForKey:@"snow_garlandCustomR"] ? [d doubleForKey:@"snow_garlandCustomR"] : 1.0;
        _garlandCustomG = [d objectForKey:@"snow_garlandCustomG"] ? [d doubleForKey:@"snow_garlandCustomG"] : 0.72;
        _garlandCustomB = [d objectForKey:@"snow_garlandCustomB"] ? [d doubleForKey:@"snow_garlandCustomB"] : 0.34;

        _showCat = [d objectForKey:@"snow_showCat"] ? [d boolForKey:@"snow_showCat"] : YES;
        _catCoat = CatCoatBengal;
        _catHat = [d objectForKey:@"snow_catHat"] ? (CatHat)[d integerForKey:@"snow_catHat"] : CatHatNone;
        _catScarf = [d objectForKey:@"snow_catScarf"] ? (CatScarf)[d integerForKey:@"snow_catScarf"] : CatScarfRed;
        _catBehavior = [d objectForKey:@"snow_catBehavior"] ? (CatBehavior)[d integerForKey:@"snow_catBehavior"] : CatBehaviorAuto;
        _catLaserActive = NO;
        _showSquidward = [d objectForKey:@"snow_showSquidward"] ? [d boolForKey:@"snow_showSquidward"] : NO;
        _audioMode = [d objectForKey:@"snow_audioMode"] ? (AudioMode)[d integerForKey:@"snow_audioMode"] : AudioModeOff;
        _audioVolume = [d objectForKey:@"snow_audioVolume"] ? [d doubleForKey:@"snow_audioVolume"] : 0.45;
        _soundEffectsEnabled = [d objectForKey:@"snow_soundEffectsEnabled"] ? [d boolForKey:@"snow_soundEffectsEnabled"] : NO;
        _activePresetIndex = [d objectForKey:@"snow_activePresetIndex"] ? [d integerForKey:@"snow_activePresetIndex"] : 0;
        // Opt-in Smart Pause defaults (NO) so overlays ALWAYS appear cleanly out of the box on every macOS version!
        _pauseInFullscreen = [d objectForKey:@"snow_pauseInFullscreen_v2"] ? [d boolForKey:@"snow_pauseInFullscreen_v2"] : NO;
        _pauseOnLowPower = [d objectForKey:@"snow_pauseOnLowPower_v2"] ? [d boolForKey:@"snow_pauseOnLowPower_v2"] : NO;
    }
    return self;
}

- (void)resetToCleanSnow {
    [self applyPreset:0];
    _showSquidward = NO;
    _catCoat = CatCoatBengal;
    _catHat = CatHatNone;
    _catBehavior = CatBehaviorAuto;
    _audioMode = AudioModeOff;
    _soundEffectsEnabled = NO;
    [self save];
}

- (void)applyPreset:(NSInteger)presetIndex {
    _activePresetIndex = presetIndex;
    if (presetIndex == 0) {
        // Focus — calm snow with cozy natural drifts + warm non-blinking top lights + Silver Bengal cat!
        _isEnabled = YES;
        _showSnow = YES;
        _intensity = 150.0;
        _flakeSize = 0.9;
        _wind = 0.08;
        _maxDriftHeight = 42.0;
        _accumulateOnWindows = YES;
        _accumulateOnBottom = YES;
        _showTree = NO;
        _showCat = YES;
        _garlandPreset = GarlandPresetTopBar;
        _garlandPattern = GarlandPatternSteady;
        _garlandPalette = GarlandPaletteWarmGold;
        _garlandSpeed = 0.8;
        _garlandBrightness = 0.82;
        _garlandBulbSize = 0.95;
        _showCornerFrost = NO;
        _catLaserActive = NO;
    } else if (presetIndex == 1) {
        // Cozy — warm golden hearth & holiday atmosphere with tree + cat
        _isEnabled = YES;
        _showSnow = YES;
        _intensity = 240.0;
        _flakeSize = 1.05;
        _wind = 0.14;
        _maxDriftHeight = 52.0;
        _accumulateOnWindows = YES;
        _accumulateOnBottom = YES;
        _showTree = YES;
        _showCat = YES;
        _garlandPreset = GarlandPresetTopAndWindows;
        _garlandPattern = GarlandPatternPulse;
        _garlandPalette = GarlandPaletteWarmGold;
        _garlandSpeed = 0.9;
        _garlandBrightness = 1.1;
        _garlandBulbSize = 1.05;
        _showCornerFrost = YES;
    } else if (presetIndex == 2) {
        // Aurora — mystical northern lights wave framing the screen + gentle snow
        _isEnabled = YES;
        _showSnow = YES;
        _intensity = 175.0;
        _flakeSize = 1.0;
        _wind = -0.18;
        _maxDriftHeight = 36.0;
        _accumulateOnWindows = YES;
        _accumulateOnBottom = YES;
        _showTree = NO;
        _garlandPreset = GarlandPresetFrame;
        _garlandPattern = GarlandPatternWave;
        _garlandPalette = GarlandPaletteAurora;
        _garlandSpeed = 1.1;
        _garlandBrightness = 1.25;
        _garlandBulbSize = 1.1;
        _showCornerFrost = YES;
        _catLaserActive = NO;
    } else {
        // Blizzard — powerful raging winter storm, icy sparkle lights & deep drifts!
        // Preserves user's current Tree toggle (never forces Tree on or off).
        _isEnabled = YES;
        _showSnow = YES;
        _intensity = 920.0;
        _flakeSize = 1.25;
        _wind = 0.96;
        _maxDriftHeight = 125.0;
        _accumulateOnWindows = YES;
        _accumulateOnBottom = YES;
        _garlandPreset = GarlandPresetTopBar;
        _garlandPattern = GarlandPatternSparkle;
        _garlandPalette = GarlandPaletteIceBlue;
        _garlandSpeed = 1.6;
        _garlandBrightness = 1.15;
        _garlandBulbSize = 1.0;
        _showCornerFrost = YES;
    }
    [self save];
}

- (void)save {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d setBool:self.isEnabled forKey:@"snow_isEnabled"];
    [d setBool:self.showSnow forKey:@"snow_showSnow"];
    [d setDouble:self.intensity forKey:@"snow_intensity"];
    [d setDouble:self.flakeSize forKey:@"snow_flakeSize"];
    [d setDouble:self.wind forKey:@"snow_wind"];
    [d setDouble:self.maxDriftHeight forKey:@"snow_maxDriftHeight"];
    [d setBool:self.accumulateOnWindows forKey:@"snow_accumulateOnWindows"];
    [d setBool:self.accumulateOnBottom forKey:@"snow_accumulateOnBottom"];
    [d setBool:self.cursorInteraction forKey:@"snow_cursorInteraction"];
    [d setBool:self.showTree forKey:@"snow_showTree"];
    [d setBool:self.showCornerFrost forKey:@"snow_showCornerFrost"];
    [d setInteger:self.garlandPreset forKey:@"snow_garlandPreset"];
    [d setInteger:self.garlandPattern forKey:@"snow_garlandPattern"];
    [d setInteger:self.garlandPalette forKey:@"snow_garlandPalette"];
    [d setDouble:self.garlandSag forKey:@"snow_garlandSag"];
    [d setDouble:self.garlandSpeed forKey:@"snow_garlandSpeed"];
    [d setDouble:self.garlandBrightness forKey:@"snow_garlandBrightness"];
    [d setDouble:self.garlandBulbSize forKey:@"snow_garlandBulbSize"];
    [d setDouble:self.garlandCustomR forKey:@"snow_garlandCustomR"];
    [d setDouble:self.garlandCustomG forKey:@"snow_garlandCustomG"];
    [d setDouble:self.garlandCustomB forKey:@"snow_garlandCustomB"];
    [d setBool:self.showCat forKey:@"snow_showCat"];
    [d setInteger:self.catCoat forKey:@"snow_catCoat"];
    [d setInteger:self.catHat forKey:@"snow_catHat"];
    [d setInteger:self.catScarf forKey:@"snow_catScarf"];
    [d setInteger:self.catBehavior forKey:@"snow_catBehavior"];
    [d setBool:self.showSquidward forKey:@"snow_showSquidward"];
    [d setInteger:self.audioMode forKey:@"snow_audioMode"];
    [d setDouble:self.audioVolume forKey:@"snow_audioVolume"];
    [d setBool:self.soundEffectsEnabled forKey:@"snow_soundEffectsEnabled"];
    [d setInteger:self.activePresetIndex forKey:@"snow_activePresetIndex"];
    [d setBool:self.pauseInFullscreen forKey:@"snow_pauseInFullscreen_v2"];
    [d setBool:self.pauseOnLowPower forKey:@"snow_pauseOnLowPower_v2"];
}

@end
