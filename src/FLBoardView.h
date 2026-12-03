#import <GLKit/GLKit.h>
@class FLGame;

extern NSString *const FLBoardViewInputNotification;

@interface FLBoardView : GLKView <GLKViewDelegate>
@property (nonatomic, weak) FLGame *game;
@property (nonatomic) double animationScale;
- (void)setSelectedSlot:(int)slot now:(double)now;
- (BOOL)updateSelectionAnimation:(double)now;
- (BOOL)selectionAnimating;
- (void)reloadPalette;
- (void)reloadTheme;
@end
