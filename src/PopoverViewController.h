#import <Cocoa/Cocoa.h>
#import "SnowSettings.h"

@interface PopoverViewController : NSViewController

@property (nonatomic, copy) void (^onShakeAll)(void);
@property (nonatomic, copy) void (^onClearSnow)(void);
@property (nonatomic, copy) void (^onRemoveAll)(void);
@property (nonatomic, copy) void (^onRandomSurprise)(void);
@property (nonatomic, copy) void (^onResetDefaults)(void);
@property (nonatomic, copy) void (^onLaunchPlows)(void);
@property (nonatomic, copy) void (^onSculptSnowman)(void);
@property (nonatomic, copy) void (^onSnowballFight)(void);
@property (nonatomic, copy) void (^onTicTacToe)(void);
@property (nonatomic, copy) void (^onWinterMemory)(void);
@property (nonatomic, copy) void (^onCatchFish)(void);
@property (nonatomic, copy) void (^onSnowballBreaker)(void);
@property (nonatomic, copy) void (^onHangGarland)(void);
@property (nonatomic, copy) void (^onClearCustomGarlands)(void);
@property (nonatomic, copy) void (^onDropTreat)(void);
@property (nonatomic, copy) void (^onSnowTornado)(void);
@property (nonatomic, copy) void (^onSnowExplosion)(void);
@property (nonatomic, copy) void (^onSummonPatrick)(void);
@property (nonatomic, copy) void (^onCollabPatrickSquidward)(void);
@property (nonatomic, copy) void (^onPresetApplied)(void);
@property (nonatomic, copy) void (^onQuit)(void);

- (void)refreshGameScores;

@end
