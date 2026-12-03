#import "FLGame.h"
#import "FLLevels.h"
#include <string.h>
#include <stdlib.h>

@implementation FLGame {
	uint8_t *_record;
	size_t _recordLength;
	FLBoard _board;
	FLMoveLog _log;
	FLInputQueue _queue;
	int _selected;
	int _difficulty;
	int _flaskCount;
	int _colorCount;
	int _undoCharges;
	int _undoTimerUses;
	FLPopupKind _popup;
	double _popupEndTime;
	double _popupDuration;
	double _popupRemaining;
	FLAnim _anim;
	FLBlink _blink;
	BOOL _paused;
	double _pauseStart;
	BOOL _pendingWin;
	int _stateVersion;
	double _animationScale;
	BOOL _instantRewards;
	FLHint _hint;
	int _hintCharges;
	FLBoard _initialBoard;
	BOOL _hasInitialBoard;
}

- (instancetype)initWithRecord:(const uint8_t *)record
{
	self = [super init];
	if (self) {
		_record = NULL;
		_recordLength = 0;
		_animationScale = 1.0;
		_instantRewards = NO;
		_hint.active = 0;
		_hint.src = -1;
		_hint.dst = -1;
		_hintCharges = FL_HINTS_PER_LEVEL;
		_hasInitialBoard = NO;
		if (record) {
			uint32_t total = fl_record_total_size(record);
			if (total > 0) {
				_record = (uint8_t *)malloc(total);
				if (_record) {
					memcpy(_record, record, total);
					_recordLength = total;
				}
			}
		}
		fl_movelog_init(&_log);
		fl_inputqueue_init(&_queue);
		[self restart];
	}
	return self;
}

- (instancetype)initWithBoard:(const FLBoard *)board
{
	self = [super init];
	if (self) {
		_record = NULL;
		_recordLength = 0;
		_animationScale = 1.0;
		_instantRewards = NO;
		_hint.active = 0;
		_hint.src = -1;
		_hint.dst = -1;
		_hintCharges = FL_HINTS_PER_LEVEL;
		_hasInitialBoard = board != NULL;
		if (board) _initialBoard = *board;
		fl_movelog_init(&_log);
		fl_inputqueue_init(&_queue);
		[self restart];
	}
	return self;
}

- (void)dealloc
{
	fl_movelog_free(&_log);
	free(_record);
}

- (void)restart
{
	if (_record && _recordLength > 0) {
		fl_board_load(&_board, _record, &_difficulty, &_flaskCount);
		_colorCount = fl_board_color_count(_record);
	} else if (_hasInitialBoard) {
		_board = _initialBoard;
		_difficulty = 0;
		_flaskCount = 0;
		_colorCount = 0;
		for (int t = 0; t < FL_RESERVE; t++) {
			if (_board.cap[t] > 0) _flaskCount++;
		}
		for (int t = 0; t < FL_RESERVE; t++) {
			for (int i = 0; i < _board.count[t]; i++) {
				if (_board.color[t][i] > _colorCount) _colorCount = _board.color[t][i];
			}
		}
	} else {
		memset(&_board, 0, sizeof(_board));
		_difficulty = 0;
		_flaskCount = 0;
		_colorCount = 0;
	}
	_board.cap[FL_RESERVE] = FL_RESERVE_START_CAP;
	fl_movelog_clear(&_log);
	fl_inputqueue_clear(&_queue);
	_selected = -1;
	_undoCharges = FLStartingUndoCharges();
	_undoTimerUses = 0;
	_popup = FLPopupNone;
	_popupEndTime = 0;
	_popupDuration = 0;
	_popupRemaining = 0;
	_anim.active = 0;
	_anim.src = -1;
	_anim.dst = -1;
	_anim.amount = 0;
	_anim.startTime = 0;
	_anim.duration = 0;
	_blink.tube = -1;
	_blink.startTime = 0;
	_paused = NO;
	_pauseStart = 0;
	_pendingWin = NO;
	_hint.active = 0;
	_hint.src = -1;
	_hint.dst = -1;
	_hintCharges = FL_HINTS_PER_LEVEL;
	_stateVersion++;
}

- (FLBoard)board { return _board; }
- (FLMoveLog)log { return _log; }
- (int)selected { return _selected; }
- (int)difficulty { return _difficulty; }
- (int)flaskCount { return _flaskCount; }
- (int)colorCount { return _colorCount; }
- (int)undoCharges { return _undoCharges; }
- (int)undoTimerUses { return _undoTimerUses; }
- (FLPopupKind)popup { return _popup; }
- (double)popupEndTime { return _popupEndTime; }
- (double)popupDuration { return _popupDuration; }
- (double)popupRemaining { return _popupRemaining; }
- (FLAnim)anim { return _anim; }
- (FLBlink)blink { return _blink; }
- (BOOL)paused { return _paused; }
- (int)pendingEventCount { return _queue.count; }
- (int)stateVersion { return _stateVersion; }
- (double)animationScale { return _animationScale; }
- (void)setAnimationScale:(double)scale { _animationScale = scale > 0 ? scale : 1.0; }
- (BOOL)instantRewards { return _instantRewards; }
- (void)setInstantRewards:(BOOL)instant { _instantRewards = instant; }
- (FLHint)hint { return _hint; }
- (int)hintCharges { return _hintCharges; }

- (void)enqueue:(int)event
{
	fl_inputqueue_push(&_queue, event);
}

- (void)openPopup:(FLPopupKind)kind duration:(double)duration now:(double)now
{
	_popup = kind;
	_popupDuration = duration;
	_popupEndTime = duration > 0 ? now + duration : 0;
	_popupRemaining = duration;
	fl_inputqueue_clear(&_queue);
}

- (void)closePopup
{
	_popup = FLPopupNone;
	_popupEndTime = 0;
	_popupDuration = 0;
	_popupRemaining = 0;
}

- (void)stopBlinkForTube:(int)tube
{
	if (_blink.tube == tube) _blink.tube = -1;
}

- (void)runChecksNow:(double)now
{
	if (fl_won(&_board)) {
		fl_inputqueue_clear(&_queue);
		if (_anim.active) {
			/* The board is already solved, but let the pour finish visually first. */
			_pendingWin = YES;
		} else {
			[self openPopup:FLPopupWin duration:0 now:now];
		}
	} else if (!fl_has_move(&_board)) {
		fl_inputqueue_clear(&_queue);
		[self openPopup:FLPopupDeadEnd duration:0 now:now];
	}
}

- (BOOL)undoOneStepNow:(double)now
{
	FLMove m;
	if (!fl_movelog_pop(&_log, &m)) return NO;
	fl_unpour(&_board, m.src, m.dst, m.amount);
	_stateVersion++;
	_hint.active = 0;
	_selected = -1;
	[self stopBlinkForTube:m.src];
	[self stopBlinkForTube:m.dst];
	_anim.active = 0;
	(void)now;
	return YES;
}

- (void)processEvent:(int)event now:(double)now
{
	if (event >= 0 && event < FL_SLOTS) {
		if (_board.cap[event] == 0) return;
		if (fl_complete(&_board, event)) return; /* completed flasks ignore all taps */
		if (_selected < 0 && _board.count[event] == 0) return; /* an empty flask cannot be picked as a source */
		if (_selected < 0) {
			[self stopBlinkForTube:event];
			_selected = event;
			return;
		}
		if (event == _selected) {
			[self stopBlinkForTube:event];
			_selected = -1;
			return;
		}
		int src = _selected;
		if (fl_can_pour(&_board, src, event)) {
			int amount = fl_pour(&_board, src, event);
			fl_movelog_push(&_log, (uint8_t)src, (uint8_t)event, (uint8_t)amount);
			_stateVersion++;
			_hint.active = 0;
			_anim.active = 1;
			_anim.src = src;
			_anim.dst = event;
			_anim.amount = amount;
			_anim.startTime = now;
			_anim.duration = (FL_ANIM_BASE_SECONDS + FL_ANIM_PER_SEGMENT_SECONDS * amount)
				* _animationScale;
			_selected = -1;
			[self stopBlinkForTube:src];
			[self stopBlinkForTube:event];
			[self runChecksNow:now];
		} else {
			/* Typo in a fast sequence: red blink and drop the rest of the queue. */
			_blink.tube = _selected;
			_blink.startTime = now;
			fl_inputqueue_clear(&_queue);
		}
		return;
	}

	if (event == FL_EVENT_UNDO) {
		if (_log.count == 0) return;
		if (_undoCharges > 0 || _instantRewards) {
			if (!_instantRewards) _undoCharges--;
			[self undoOneStepNow:now];
			[self runChecksNow:now];
		} else {
			[self openPopup:FLPopupTimerUndo
				   duration:FL_TIMER_UNIT_SECONDS * (_undoTimerUses + 1)
						now:now];
		}
		return;
	}

	if (event == FL_EVENT_RESERVE) {
		if (_board.cap[FL_RESERVE] >= FL_CAP) return;
		if (_instantRewards) {
			_board.cap[FL_RESERVE]++;
			_stateVersion++;
			[self runChecksNow:now];
			return;
		}
		int n = _board.cap[FL_RESERVE] + 1;
		[self openPopup:FLPopupTimerReserve duration:FL_TIMER_UNIT_SECONDS * n now:now];
	}
}

- (void)update:(double)now
{
	if (_paused) return;

	if ((_popup == FLPopupTimerUndo || _popup == FLPopupTimerReserve) && _popupDuration > 0) {
		_popupRemaining = _popupEndTime - now;
		if (_popupRemaining < 0) _popupRemaining = 0;
	}

	/* 1. Timer popups grant their reward. */
	if ((_popup == FLPopupTimerUndo || _popup == FLPopupTimerReserve) && now >= _popupEndTime) {
		FLPopupKind granted = _popup;
		[self closePopup];
		if (granted == FLPopupTimerReserve) {
			if (_board.cap[FL_RESERVE] < FL_CAP) {
				_board.cap[FL_RESERVE]++;
				_stateVersion++;
			}
		} else {
			_undoTimerUses++;
			[self undoOneStepNow:now];
		}
		[self runChecksNow:now];
	}

	/* 2. Animations are visual only; state was applied when they started. */
	if (_anim.active && now >= _anim.startTime + _anim.duration) {
		_anim.active = 0;
		if (_pendingWin) {
			_pendingWin = NO;
			[self openPopup:FLPopupWin duration:0 now:now];
		}
	}

	/* 3. At most one queued event per frame. */
	if (_popup == FLPopupNone && !_anim.active) {
		int event = 0;
		if (fl_inputqueue_pop(&_queue, &event)) [self processEvent:event now:now];
	}

	/* 4. Blink expires on its own. */
	if (_blink.tube >= 0 && now >= _blink.startTime + FL_BLINK_DURATION_SECONDS * _animationScale) {
		_blink.tube = -1;
	}
}

- (void)abortInput
{
	fl_inputqueue_clear(&_queue);
	_anim.active = 0;
}

- (void)pause:(double)now
{
	if (_paused) return;
	_paused = YES;
	_pauseStart = now;
	if (_popup != FLPopupNone && _popupDuration > 0) {
		_popupRemaining = _popupEndTime - now;
	}
}

- (void)resume:(double)now
{
	if (!_paused) return;
	double delta = now - _pauseStart;
	if (_anim.active) _anim.startTime += delta;
	if (_blink.tube >= 0) _blink.startTime += delta;
	if ((_popup == FLPopupTimerUndo || _popup == FLPopupTimerReserve) && _popupDuration > 0) {
		_popupEndTime += delta;
		_popupRemaining = _popupEndTime - now;
	}
	_paused = NO;
}

- (void)cancelPopup
{
	if (_popup == FLPopupTimerUndo || _popup == FLPopupTimerReserve || _popup == FLPopupDeadEnd) {
		[self closePopup];
	}
}

- (NSDictionary *)exportState
{
	NSMutableData *journal = [NSMutableData data];
	for (int i = 0; i < _log.count; i++) {
		[journal appendBytes:&_log.items[i] length:sizeof(FLMove)];
	}
	return @{
		@"board": [NSData dataWithBytes:&_board length:sizeof(FLBoard)],
		@"journal": [journal copy],
		@"undoCharges": @(_undoCharges),
		@"undoTimerUses": @(_undoTimerUses),
		@"hintCharges": @(_hintCharges),
		@"flaskCount": @(_flaskCount)
	};
}

- (void)restoreState:(NSDictionary *)state
{
	NSData *boardData = state[@"board"];
	NSData *journalData = state[@"journal"];
	if (![boardData isKindOfClass:[NSData class]] || boardData.length != sizeof(FLBoard)) return;
	if (![journalData isKindOfClass:[NSData class]]) return;
	if (journalData.length % sizeof(FLMove) != 0) return;
	if ([state[@"flaskCount"] intValue] != _flaskCount) return;

	FLBoard restored;
	memset(&restored, 0, sizeof(restored));
	if (boardData.length == sizeof(FLBoard)) {
		memcpy(&restored, boardData.bytes, sizeof(restored));
	} else if (boardData.length == 54) {
		/* Old 9-slot save: slots 0..7 stay, old reserve slot 8 moves to 15. */
		const uint8_t *oldBytes = boardData.bytes;
		memcpy(restored.color, oldBytes, 8 * FL_CAP);
		memcpy(restored.count, oldBytes + 9 * FL_CAP, 8);
		memcpy(restored.cap, oldBytes + 9 * FL_CAP + 9, 8);
		memcpy(restored.color[FL_RESERVE], oldBytes + 8 * FL_CAP, FL_CAP);
		restored.count[FL_RESERVE] = oldBytes[9 * FL_CAP + 8];
		restored.cap[FL_RESERVE] = oldBytes[9 * FL_CAP + 9 + 8];
	} else {
		return;
	}
	fl_movelog_clear(&_log);
	int moves = (int)(journalData.length / sizeof(FLMove));
	for (int i = 0; i < moves; i++) {
		FLMove m;
		memcpy(&m, (const uint8_t *)journalData.bytes + i * sizeof(FLMove), sizeof(m));
		fl_movelog_push(&_log, m.src, m.dst, m.amount);
	}
	_board = restored;
	_undoCharges = MAX(0, [state[@"undoCharges"] intValue]);
	_undoTimerUses = MAX(0, [state[@"undoTimerUses"] intValue]);
	int hintCharges = [state[@"hintCharges"] intValue];
	_hintCharges = hintCharges > 0 ? hintCharges : FL_HINTS_PER_LEVEL;
	_hint.active = 0;
	fl_inputqueue_clear(&_queue);
	_selected = -1;
	_anim.active = 0;
	_blink.tube = -1;
	[self closePopup];
	_stateVersion++;
}

- (void)consumeHintCharge
{
	if (_instantRewards || _hintCharges <= 0) return;
	_hintCharges--;
	_stateVersion++;
}

- (void)executePourFrom:(int)src dst:(int)dst now:(double)now
{
	if (_paused || !fl_can_pour(&_board, src, dst)) return;
	int amount = fl_pour(&_board, src, dst);
	fl_movelog_push(&_log, (uint8_t)src, (uint8_t)dst, (uint8_t)amount);
	_stateVersion++;
	_hint.active = 0;
	_anim.active = 1;
	_anim.src = src;
	_anim.dst = dst;
	_anim.amount = amount;
	_anim.startTime = now;
	_anim.duration = (FL_ANIM_BASE_SECONDS + FL_ANIM_PER_SEGMENT_SECONDS * amount)
		* _animationScale;
	_selected = -1;
	[self stopBlinkForTube:src];
	[self stopBlinkForTube:dst];
	[self runChecksNow:now];
}

- (void)requestHint
{
	if (_paused) return;
	if (!_instantRewards && _hintCharges <= 0) return;
	for (int src = 0; src < FL_SLOTS; src++) {
		for (int dst = 0; dst < FL_SLOTS; dst++) {
			if (!fl_can_pour(&_board, src, dst)) continue;
			_hint.active = 1;
			_hint.src = src;
			_hint.dst = dst;
			if (!_instantRewards) _hintCharges--;
			return;
		}
	}
}

@end
