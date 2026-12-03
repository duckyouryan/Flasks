#ifndef FL_GAME_H
#define FL_GAME_H

#import <Foundation/Foundation.h>
#import "FLBoard.h"
#import "FLMoveLog.h"
#import "FLInputQueue.h"

typedef NS_ENUM(NSInteger, FLPopupKind) {
	FLPopupNone = 0,
	FLPopupTimerUndo,
	FLPopupTimerReserve,
	FLPopupDeadEnd,
	FLPopupWin
};

typedef struct {
	int active;
	int src;
	int dst;
	int amount;
	double startTime;
	double duration;
} FLAnim;

typedef struct {
	int tube;
	double startTime;
} FLBlink;

typedef struct {
	int active;
	int src;
	int dst;
} FLHint;

@interface FLGame : NSObject

- (instancetype)initWithRecord:(const uint8_t *)record;
- (instancetype)initWithBoard:(const FLBoard *)board;

@property (nonatomic, readonly) FLBoard board;
@property (nonatomic, readonly) FLMoveLog log;
@property (nonatomic, readonly) int selected;
@property (nonatomic, readonly) int difficulty;
@property (nonatomic, readonly) int flaskCount;
@property (nonatomic, readonly) int colorCount;
@property (nonatomic, readonly) int undoCharges;
@property (nonatomic, readonly) int undoTimerUses;
@property (nonatomic, readonly) FLPopupKind popup;
@property (nonatomic, readonly) double popupEndTime;
@property (nonatomic, readonly) double popupDuration;
@property (nonatomic, readonly) double popupRemaining;
@property (nonatomic, readonly) FLAnim anim;
@property (nonatomic, readonly) FLBlink blink;
@property (nonatomic, readonly) BOOL paused;
@property (nonatomic, readonly) int pendingEventCount;
@property (nonatomic, readonly) int stateVersion;
@property (nonatomic, readonly) FLHint hint;
@property (nonatomic, readonly) int hintCharges;
@property (nonatomic) double animationScale;
@property (nonatomic) BOOL instantRewards;

- (void)update:(double)now;
- (void)enqueue:(int)event;
- (void)abortInput;
- (void)pause:(double)now;
- (void)resume:(double)now;
- (void)restart;
- (void)cancelPopup;
- (void)requestHint;
- (void)consumeHintCharge;
- (void)executePourFrom:(int)src dst:(int)dst now:(double)now;

/* Full in-progress state for persistence. */
- (NSDictionary *)exportState;
- (void)restoreState:(NSDictionary *)state;

@end

#endif
