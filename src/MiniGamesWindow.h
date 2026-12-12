#import <Cocoa/Cocoa.h>

typedef NS_ENUM(NSInteger, MiniGameKind) {
    MiniGameTicTacToe = 0,
    MiniGameWinterMemory = 1,
    MiniGameCatchFish = 2,
    MiniGameSnowballBreaker = 3
};

/// Floating frosted-glass panel hosting event-driven desktop board games
/// (Tic-Tac-Toe vs Cat & Winter Memory). Captures clicks strictly inside the board
/// without blocking the rest of the desktop, and uses 0% CPU when idle or closed.
@interface MiniGamesWindowController : NSObject

@property (nonatomic, copy) void (^onCatReaction)(NSString *bubbleText, BOOL happy);
@property (nonatomic, copy) void (^onScoresUpdated)(void);

+ (instancetype)shared;
- (void)showGame:(MiniGameKind)kind;
- (void)closePanel;

@end
