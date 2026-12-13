#import <Foundation/Foundation.h>
#import "SnowSettings.h"

@interface WinterAudioEngine : NSObject

+ (instancetype)shared;
- (void)applySettings:(SnowSettings *)settings;
- (void)playCatPurr;
- (void)playCatMeow;
- (void)playGameChimeWithPitch:(float)pitchHz;
- (void)playSleighBells;
- (void)playSnowplowEngine;
- (void)playTornadoWhoosh;
- (void)stop;

@end
