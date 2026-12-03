#import <Foundation/Foundation.h>
#import "FLBoard.h"
#import "FLMoveLog.h"
#import "FLInputQueue.h"
#import "FLLevels.h"
#import "FLSave.h"
#import "FLSolver.h"
#import "FLDifficultyIndex.h"
#import "FLLevelGenerator.h"
#import "FLGame.h"
#include <stdio.h>
#include <string.h>

static int gChecks = 0;
static int gFailures = 0;

#define CHECK(cond, ...) do { \
	gChecks++; \
	if (!(cond)) { \
		gFailures++; \
		printf("FAIL %s:%d: ", __FILE__, __LINE__); \
		printf(__VA_ARGS__); \
		printf("\n"); \
	} \
} while (0)

static void bset(FLBoard *b, int t, int i, int color)
{
	b->color[t][i] = (uint8_t)color;
	b->count[t] = (uint8_t)(i + 1);
	b->cap[t] = FL_CAP;
}

static void bclear(FLBoard *b)
{
	memset(b, 0, sizeof(*b));
	for (int t = 0; t < FL_SLOTS; t++) b->cap[t] = FL_CAP;
}

static uint64_t gRng = 0x9E3779B97F4A7C15ull;
static uint32_t rnd(void)
{
	gRng ^= gRng << 13;
	gRng ^= gRng >> 7;
	gRng ^= gRng << 17;
	return (uint32_t)(gRng >> 16);
}

static void test_pour_table(void)
{
	FLBoard b;
	bclear(&b);
	bset(&b, 0, 0, 1); bset(&b, 0, 1, 1); bset(&b, 0, 2, 2); bset(&b, 0, 3, 2);
	bset(&b, 1, 0, 2);
	bset(&b, 2, 0, 3); bset(&b, 2, 1, 3); bset(&b, 2, 2, 3); bset(&b, 2, 3, 3);
	bset(&b, 3, 0, 1); bset(&b, 3, 1, 1); bset(&b, 3, 2, 1);
	bset(&b, 4, 0, 2); bset(&b, 4, 1, 2); bset(&b, 4, 2, 2); bset(&b, 4, 3, 2);
	bset(&b, 5, 0, 1); bset(&b, 5, 1, 1); bset(&b, 5, 2, 2); bset(&b, 5, 3, 1);
	b.cap[7] = 0;

	CHECK(fl_can_pour(&b, 0, 6) == 1, "empty destination");
	CHECK(fl_can_pour(&b, 0, 1) == 1, "same colour destination");
	CHECK(fl_can_pour(&b, 0, 3) == 0, "wrong top colour");
	CHECK(fl_can_pour(&b, 3, 2) == 0, "complete destination");
	CHECK(fl_can_pour(&b, 0, 4) == 0, "source complete");
	CHECK(fl_can_pour(&b, 3, 5) == 0, "full mixed destination");
	CHECK(fl_can_pour(&b, 0, 0) == 0, "src == dst");
	CHECK(fl_can_pour(&b, 0, 7) == 0, "nonexistent destination");
	CHECK(fl_can_pour(&b, 7, 0) == 0, "nonexistent source");

	FLBoard c = b;
	CHECK(fl_pour(&c, 0, 6) == 2, "full top block amount");
	CHECK(c.count[0] == 2 && c.count[6] == 2, "amount moved to empty");
	c = b;
	CHECK(fl_pour(&c, 0, 1) == 2, "same colour partial room");
	CHECK(c.count[1] == 3 && fl_top_color(&c, 1) == 2, "stacked colour 2");
	c = b;
	bset(&c, 6, 0, 2); bset(&c, 6, 1, 2); bset(&c, 6, 2, 2);
	CHECK(fl_pour(&c, 0, 6) == 1, "partial amount = min(block, room)");
	CHECK(c.count[0] == 3 && c.count[6] == 4, "partial counts");

	for (int cap = 0; cap <= FL_CAP; cap++) {
		FLBoard r = b;
		r.cap[FL_RESERVE] = (uint8_t)cap;
		CHECK(fl_can_pour(&r, 0, FL_RESERVE) == (cap > 0 ? 1 : 0),
			  "reserve cap %d as destination", cap);
		if (cap > 0) {
			bset(&r, FL_RESERVE, 0, 2);
			CHECK(fl_can_pour(&r, FL_RESERVE, 1) == 1, "reserve cap %d as source", cap);
			bset(&r, FL_RESERVE, 1, 2); bset(&r, FL_RESERVE, 2, 2); bset(&r, FL_RESERVE, 3, 2);
			CHECK(fl_can_pour(&r, 0, FL_RESERVE) == 0, "reserve full at cap %d", cap);
		}
	}
}

static void test_journal(void)
{
	FLBoard initial;
	bclear(&initial);
	const int colors[8][4] = {
		{1,1,2,2}, {2,2,3,3}, {3,3,1,1}, {1,2,3,1},
		{2,3,1,2}, {3,1,2,3}, {1,1,1,2}, {2,2,2,1}
	};
	for (int t = 0; t < 8; t++) {
		for (int i = 0; i < 4; i++) initial.color[t][i] = (uint8_t)colors[t][i];
		initial.count[t] = 4;
	}
	initial.count[6] = 0;
	initial.count[7] = 0; /* two empty flasks */
	memset(initial.color[6], 0, FL_CAP);
	memset(initial.color[7], 0, FL_CAP);
	FLBoard b = initial;
	FLMoveLog log;
	fl_movelog_init(&log);
	int done = 0;
	for (int step = 0; step < 60; step++) {
		int pairs[FL_SLOTS * FL_SLOTS][2];
		int n = 0;
		for (int s = 0; s < FL_SLOTS; s++) {
			for (int d = 0; d < FL_SLOTS; d++) {
				if (fl_can_pour(&b, s, d)) { pairs[n][0] = s; pairs[n][1] = d; n++; }
			}
		}
		if (n == 0) break;
		int pick = rnd() % (uint32_t)n;
		int s = pairs[pick][0], d = pairs[pick][1];
		int amount = fl_pour(&b, s, d);
		CHECK(amount > 0, "random pour %d moved segments", step);
		fl_movelog_push(&log, (uint8_t)s, (uint8_t)d, (uint8_t)amount);
		done++;
	}
	CHECK(done >= 10, "made %d random legal pours", done);
	while (log.count > 0) {
		FLMove m;
		CHECK(fl_movelog_pop(&log, &m) == 1, "journal pop");
		fl_unpour(&b, m.src, m.dst, m.amount);
	}
	CHECK(memcmp(&b, &initial, sizeof(FLBoard)) == 0, "undo restores exact board");
	fl_movelog_free(&log);
}

static void test_win_deadend(void)
{
	FLBoard b;
	bclear(&b);
	for (int t = 0; t < 4; t++) {
		for (int i = 0; i < 4; i++) b.color[t][i] = (uint8_t)(t + 1);
		b.count[t] = 4;
	}
	CHECK(fl_won(&b) == 1, "four complete flasks is a win");
	b.cap[FL_RESERVE] = 2;
	bset(&b, FL_RESERVE, 0, 5);
	CHECK(fl_won(&b) == 0, "reserve cap<4 with liquid blocks win");
	b.cap[FL_RESERVE] = 4;
	bset(&b, FL_RESERVE, 1, 5); bset(&b, FL_RESERVE, 2, 5); bset(&b, FL_RESERVE, 3, 5);
	CHECK(fl_won(&b) == 1, "complete reserve is a win");

	bclear(&b);
	int dead[4][4] = { {1,2,1,2}, {2,1,2,1}, {1,2,1,2}, {2,1,2,1} };
	for (int t = 0; t < 4; t++) {
		for (int i = 0; i < 4; i++) b.color[t][i] = (uint8_t)dead[t][i];
		b.count[t] = 4;
	}
	for (int t = 4; t < FL_SLOTS; t++) b.cap[t] = 0; /* no other flasks exist */
	CHECK(fl_has_move(&b) == 0 && !fl_won(&b), "dead end with no legal pour");
	b.cap[FL_RESERVE] = 1;
	CHECK(fl_has_move(&b) == 1, "growing reserve creates a move");
}

static NSData *loadLevels(void)
{
	NSString *path = [[NSProcessInfo processInfo].arguments count] > 1
		? [NSProcessInfo processInfo].arguments[1] : @"Resources/levels.bin";
	return [NSData dataWithContentsOfFile:path];
}

static void test_levels(void)
{
	NSData *data = loadLevels();
	CHECK(data != nil, "levels.bin exists");
	if (!data) return;
	FLLevels levels;
	CHECK(fl_levels_parse(&levels, data.bytes, data.length) == 1, "parse levels.bin");
	CHECK(levels.version == 1 && levels.count >= 200,
		  "WSLV header version/count = %d/%d", levels.version, levels.count);
	int testCount = MIN(levels.count, 200);
	for (int level = 1; level <= testCount; level++) {
		const uint8_t *record = fl_levels_record(&levels, level);
		CHECK(record != NULL, "record %d present", level);
		if (!record) continue;
		FLBoard b;
		int difficulty = 0, flasks = 0;
		CHECK(fl_board_load(&b, record, &difficulty, &flasks) == 1, "decode level %d", level);
		int colorCount = record[6];
		CHECK(difficulty >= 1 && difficulty <= 10, "level %d difficulty %d", level, difficulty);
		CHECK(flasks >= 5 && flasks <= 15, "level %d flasks %d", level, flasks);
		int empty = 0, full = 0;
		int counts[32] = {0};
		BOOL trailingEmpty = NO;
		for (int t = 0; t < flasks; t++) {
			CHECK(!trailingEmpty || b.count[t] == 0,
				  "level %d empty flasks are last", level);
			if (b.count[t] == 0) {
				empty++;
				trailingEmpty = YES;
			}
			else if (b.count[t] == 4) full++;
			for (int i = 0; i < b.count[t]; i++) {
				CHECK(b.color[t][i] >= 1 && b.color[t][i] <= colorCount,
					  "level %d colour index in range", level);
				counts[b.color[t][i]]++;
			}
		}
		CHECK(empty == 2 && full == flasks - 2, "level %d: %d empty, %d full", level, empty, full);
		int bad = 0;
		for (int c = 1; c <= colorCount; c++) if (counts[c] != 4) bad++;
		CHECK(bad == 0, "level %d: every colour exactly 4 segments", level);
	}
	const uint8_t *lastRecord = fl_levels_record(&levels, levels.count);
	CHECK(lastRecord != NULL, "last level record present");
	if (lastRecord) {
		FLBoard b;
		int difficulty = 0, flasks = 0;
		CHECK(fl_board_load(&b, lastRecord, &difficulty, &flasks) == 1, "last level decodes");
	}
	CHECK(fl_levels_record(&levels, 0) == NULL && fl_levels_record(&levels, levels.count + 1) == NULL,
		  "out of range level rejected");

	uint8_t bad[12];
	memcpy(bad, data.bytes, sizeof(bad));
	bad[0] = 'X';
	CHECK(fl_levels_parse(&levels, bad, sizeof(bad)) == 0, "corrupt magic rejected");
	memcpy(bad, data.bytes, sizeof(bad));
	bad[4] = 9;
	CHECK(fl_levels_parse(&levels, bad, sizeof(bad)) == 0, "corrupt version rejected");
	CHECK(fl_levels_parse(&levels, bad, 8) == 0, "truncated header rejected");

	/* Streaming reader must reach arbitrary records without loading the whole file. */
	NSString *path = [[NSProcessInfo processInfo].arguments count] > 1
		? [NSProcessInfo processInfo].arguments[1] : @"Resources/levels.bin";
	FLLevelsFile stream;
	if (fl_levels_open(&stream, [path UTF8String])) {
		CHECK(stream.count == levels.count, "stream header count matches");
		uint8_t first[FL_MAX_RECORD_BYTES];
		uint8_t last[FL_MAX_RECORD_BYTES];
		CHECK(fl_levels_file_load_record(&stream, 1, first, sizeof(first)) == 1,
			  "stream reads first record");
		if (fl_levels_record(&levels, 1)) {
			CHECK(memcmp(first, fl_levels_record(&levels, 1), 16) == 0,
				  "streamed first record matches parsed bytes");
		}
		CHECK(fl_levels_file_load_record(&stream, stream.count, last, sizeof(last)) == 1,
			  "stream reads last record");
		FLBoard streamBoard;
		int streamDifficulty = 0, streamFlasks = 0;
		CHECK(fl_board_load(&streamBoard, last, &streamDifficulty, &streamFlasks) == 1,
			  "streamed last record decodes");
		fl_levels_close(&stream);
	} else {
		CHECK(0, "stream open failed");
	}
}

static void test_queue(void)
{
	FLInputQueue q;
	fl_inputqueue_init(&q);
	for (int i = 0; i < FL_INPUT_QUEUE_MAX; i++) CHECK(fl_inputqueue_push(&q, i == 0 ? 0 : i) == 1, "push %d", i);
	CHECK(fl_inputqueue_push(&q, 999) == 0, "overflow drops new event");
	for (int expect = 0; expect < FL_INPUT_QUEUE_MAX; expect++) {
		int ev = -1;
		CHECK(fl_inputqueue_pop(&q, &ev) == 1 && ev == expect, "FIFO %d got %d", expect, ev);
	}
	int ev = -1;
	CHECK(fl_inputqueue_pop(&q, &ev) == 0, "empty queue");
	for (int i = 0; i < 3; i++) fl_inputqueue_push(&q, i);
	fl_inputqueue_clear(&q);
	CHECK(fl_inputqueue_count(&q) == 0, "clear");
}

/* Encodes a test board into the WSLV v1 record format (0 = empty slot). */
static int fl_encode_record(uint8_t *out, int difficulty, const int tubes[8][4])
{
	const int flasks = 8;
	const int colorCount = 8;
	const int bits = 3;
	int fills[8];
	int total = 0;
	for (int t = 0; t < flasks; t++) {
		int n = 0;
		while (n < FL_CAP && tubes[t][n] != 0) n++;
		fills[t] = n;
		total += n;
	}
	int packed = (total * bits + 7) / 8;
	int payload = 4 + flasks + packed;
	memset(out, 0, 4 + payload);
	out[0] = (uint8_t)(payload >> 24); out[1] = (uint8_t)(payload >> 16);
	out[2] = (uint8_t)(payload >> 8); out[3] = (uint8_t)payload;
	out[4] = (uint8_t)difficulty;
	out[5] = (uint8_t)flasks;
	out[6] = (uint8_t)colorCount;
	out[7] = (uint8_t)FL_CAP;
	uint8_t *fillBytes = out + 8;
	uint8_t *stream = fillBytes + flasks;
	for (int t = 0; t < flasks; t++) fillBytes[t] = (uint8_t)fills[t];
	int bitPos = 0;
	for (int t = 0; t < flasks; t++) {
		for (int i = 0; i < fills[t]; i++) {
			int value = tubes[t][i] - 1;
			if (value < 0 || value >= colorCount) value = 0;
			for (int b = bits - 1; b >= 0; b--) {
				int bit = bitPos++;
				if ((value >> b) & 1) stream[bit / 8] |= (uint8_t)(1u << (7 - (bit % 8)));
			}
		}
	}
	return 4 + payload;
}

static const uint8_t *gameRecord(void)
{
	static uint8_t record[64];
	static int built = 0;
	if (!built) {
		/* 0..2: full, 3: [3,3,4,4], 4: [4,4,4,_], 5: [1,1,2,2],
		   6: empty, 7: [2,2,_,_] */
		const int f[8][4] = {
			{1,1,1,1}, {2,2,2,2}, {3,3,3,3}, {3,3,4,4},
			{4,4,4,0}, {1,1,2,2}, {2,2,0,0}, {0,0,0,0}
		};
		fl_encode_record(record, 5, f);
		built = 1;
	}
	return record;
}

static void drain(FLGame *game, double now)
{
	for (int i = 0; i < 4; i++) [game update:now + i];
}

static void playPair(FLGame *game, int src, int dst, double now)
{
	[game enqueue:src];
	[game enqueue:dst];
	drain(game, now);
}

static const uint8_t *winRecord(void)
{
	static uint8_t record[64];
	static int built = 0;
	if (!built) {
		const int f[8][4] = {
			{1,1,1,0}, {1,0,0,0}, {2,2,2,2}, {3,3,3,3},
			{4,4,4,4}, {5,5,5,5}, {6,6,6,6}, {0,0,0,0}
		};
		fl_encode_record(record, 1, f);
		built = 1;
	}
	return record;
}

static void test_game(void)
{
	FLGame *game = [[FLGame alloc] initWithRecord:gameRecord()];
	int taps[] = {5, 6, 3, 4};
	for (int i = 0; i < 4; i++) [game enqueue:taps[i]];
	CHECK(game.pendingEventCount == 4, "four taps queued");
	[game update:0];  /* select 5 */
	CHECK(game.selected == 5 && !game.anim.active, "tap 5 selects");
	[game update:1];  /* pour 5 -> 7 */
	CHECK(game.anim.active && game.anim.src == 5 && game.anim.dst == 6 && game.anim.amount == 2,
		  "tap 6 pours 5->6 amount=2");
	CHECK(game.log.count == 1, "journal has one move");
	[game update:2];  /* animation ends, select 3 */
	CHECK(!game.anim.active && game.selected == 3, "animation ended, tap 3 selects");
	[game update:3];  /* pour 3 -> 4 */
	CHECK(game.anim.active && game.anim.src == 3 && game.anim.dst == 4 && game.anim.amount == 1,
		  "second animation 3->4 strictly after first");
	CHECK(game.log.count == 2, "journal has two moves");

	/* Illegal pour blinks and drops the rest of the queue. */
	FLGame *g2 = [[FLGame alloc] initWithRecord:gameRecord()];
	[g2 enqueue:0]; [g2 enqueue:6]; [g2 enqueue:3]; [g2 enqueue:5];
	[g2 update:0];
	CHECK(g2.selected == -1, "complete flask cannot be selected");
	[g2 update:1];
	CHECK(g2.selected == 6, "empty flask selected");
	[g2 enqueue:5]; [g2 enqueue:4];
	[g2 update:2]; /* tap 3: illegal pour from empty slot 6 */
	CHECK(g2.blink.tube == 6 && g2.selected == 6, "illegal attempt blinks and keeps selection");
	CHECK(g2.pendingEventCount == 0, "illegal pour clears queue");

	/* Four pours, three charged undos, then the timer undo. */
	FLGame *g3 = [[FLGame alloc] initWithRecord:gameRecord()];
	playPair(g3, 5, 6, 0);
	playPair(g3, 3, 4, 10);
	playPair(g3, 5, 7, 20);
	playPair(g3, 7, 5, 30);
	CHECK(g3.log.count == 4, "four pours recorded");
	for (int i = 0; i < 3; i++) {
		[g3 enqueue:FL_EVENT_UNDO];
		[g3 update:100 + i];
	}
	CHECK(g3.undoCharges == 0 && g3.log.count == 1, "three charged undos consumed");
	[g3 enqueue:FL_EVENT_UNDO];
	[g3 update:200];
	CHECK(g3.popup == FLPopupTimerUndo, "undo with 0 charges opens timer popup");
	CHECK(g3.popupDuration == 10.0, "undo timer N=1 is 10s");
	[g3 update:205];
	CHECK(fabs(g3.popupRemaining - 5.0) < 0.01, "timer remaining counts down");
	[g3 update:209.9];
	CHECK(g3.popup == FLPopupTimerUndo, "timer not finished before 10s");
	[g3 update:210];
	CHECK(g3.popup == FLPopupNone && g3.undoTimerUses == 1, "timer undo fires at 10s");
	CHECK(g3.log.count == 0, "timer undo undid one step");

	/* Reserve starts empty; purchases cost 10/20/30/40 seconds. */
	FLGame *g4 = [[FLGame alloc] initWithRecord:gameRecord()];
	CHECK(g4.board.cap[FL_RESERVE] == 0, "reserve starts empty");
	for (int step = 1; step <= 5; step++) {
		int cap = g4.board.cap[FL_RESERVE];
		int n = cap + 1;
		double t = step * 100;
		[g4 enqueue:FL_EVENT_RESERVE];
		[g4 update:t];
		CHECK(g4.popup == FLPopupTimerReserve, "reserve popup step %d", step);
		CHECK(g4.popupDuration == 10.0 * n, "reserve timer %d = %.0fs", n, 10.0 * n);
		if (step == 2) {
			[g4 cancelPopup];
			[g4 update:t + 100];
			CHECK(g4.popup == FLPopupNone && g4.board.cap[FL_RESERVE] == cap,
				  "cancel grants nothing");
			continue;
		}
		[g4 update:t + 10 * n - 0.1];
		CHECK(g4.popup == FLPopupTimerReserve, "reserve %d not early", n);
		[g4 update:t + 10 * n];
		CHECK(g4.board.cap[FL_RESERVE] == cap + 1, "reserve cap grows to %d", cap + 1);
	}
	CHECK(g4.board.cap[FL_RESERVE] == 4, "reserve reaches cap 4");
	[g4 enqueue:FL_EVENT_RESERVE]; [g4 update:2000];
	CHECK(g4.popup == FLPopupNone, "reserve button ignored at cap 4");

	FLGame *g5 = [[FLGame alloc] initWithRecord:gameRecord()];
	FLBoard initial = g5.board;
	[g5 enqueue:FL_EVENT_RESERVE];
	[g5 update:0];
	CHECK(g5.popupDuration == 10.0, "first purchase costs 10s");
	[g5 pause:5];
	CHECK(g5.popupRemaining == 5.0, "remaining captured on pause");
	[g5 update:50];
	CHECK(g5.popup == FLPopupTimerReserve, "paused timer does not advance");
	[g5 resume:100];
	[g5 update:104.9];
	CHECK(g5.popup == FLPopupTimerReserve, "shifted timer not done at 4.9s");
	[g5 update:105];
	CHECK(g5.board.cap[FL_RESERVE] == 1, "shifted timer fires at 105s");

	[g5 restart];
	FLBoard afterRestart = g5.board;
	CHECK(memcmp(&afterRestart, &initial, sizeof(FLBoard)) == 0, "restart restores level");
	CHECK(g5.log.count == 0 && g5.undoCharges == FLStartingUndoCharges()
		  && g5.undoTimerUses == 0 && g5.selected == -1 && g5.popup == FLPopupNone
		  && !g5.anim.active && g5.blink.tube == -1 && g5.pendingEventCount == 0,
		  "restart clears journal/charges/timers/selection/popup/anim/blink/queue");

	/* Full state export/restore. */
	FLGame *g8 = [[FLGame alloc] initWithRecord:gameRecord()];
	playPair(g8, 5, 6, 0);
	[g8 enqueue:FL_EVENT_RESERVE]; [g8 update:10]; [g8 update:20];
	NSDictionary *savedState = [g8 exportState];
	FLGame *g9 = [[FLGame alloc] initWithRecord:gameRecord()];
	[g9 restoreState:savedState];
	FLBoard b8 = g8.board;
	FLBoard b9 = g9.board;
	CHECK(memcmp(&b8, &b9, sizeof(FLBoard)) == 0, "restored board matches");
	CHECK(g9.log.count == g8.log.count && g9.undoCharges == g8.undoCharges
		  && g9.undoTimerUses == g8.undoTimerUses, "restored journal and counters");

	/* Popup opening and win both clear the queue. */
	FLGame *g6 = [[FLGame alloc] initWithRecord:gameRecord()];
	[g6 enqueue:FL_EVENT_RESERVE];
	[g6 enqueue:3];
	[g6 enqueue:4];
	[g6 update:0];
	CHECK(g6.popup == FLPopupTimerReserve && g6.pendingEventCount == 0,
		  "popup opening clears queue");

	FLGame *g7 = [[FLGame alloc] initWithRecord:winRecord()];
	[g7 enqueue:0]; [g7 enqueue:1]; [g7 enqueue:5]; [g7 enqueue:7];
	[g7 update:0];
	[g7 update:1];
	CHECK(g7.popup == FLPopupNone && g7.anim.active, "win popup waits for pour animation");
	CHECK(g7.pendingEventCount == 0, "win clears queue immediately");
	[g7 update:1.31];
	CHECK(g7.popup == FLPopupWin && !g7.anim.active, "win popup opens after animation");
}

static void test_save(void)
{
	uint8_t bits[4] = {0};
	CHECK(fl_bitset_test(bits, sizeof(bits), 0) == 0, "bit starts clear");
	fl_bitset_set(bits, sizeof(bits), 0);
	fl_bitset_set(bits, sizeof(bits), 9);
	fl_bitset_set(bits, sizeof(bits), 31);
	CHECK(fl_bitset_test(bits, sizeof(bits), 0) == 1 && fl_bitset_test(bits, sizeof(bits), 9) == 1
		  && fl_bitset_test(bits, sizeof(bits), 31) == 1, "bitset round trip");
	fl_bitset_set(bits, 1, 31);
	CHECK(fl_bitset_test(bits, 1, 31) == 0, "shorter bitset tolerates missing bits");

	NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:@"flasks-save-test.plist"];
	[[NSFileManager defaultManager] removeItemAtPath:path error:NULL];
	FLSave *save = [FLSave loadFromPath:path];
	CHECK([save completed:5] == NO, "no progress initially");
	[save setCompleted:5];
	[save setCompleted:12];
	[save setLanguage:1];
	save.storage[@"inventory"] = @{ @"undo": @7 };
	CHECK([save save] == YES, "save written");

	FLSave *read = [FLSave loadFromPath:path];
	CHECK([read completed:5] && [read completed:12] && ![read completed:13], "bitset survives plist");
	CHECK([read language] == 1, "language survives plist");
	CHECK([read.storage[@"inventory"][@"undo"] intValue] == 7, "unknown key preserved");

	/* Shorter bitset in a future-compatible save. */
	NSMutableDictionary *small = [read.storage mutableCopy];
	small[@"completed"] = [read.storage[@"completed"] subdataWithRange:NSMakeRange(0, 1)];
	[small writeToFile:path atomically:YES];
	FLSave *tol = [FLSave loadFromPath:path];
	CHECK([tol completed:5] == YES && [tol completed:12] == NO,
		  "shorter bitset keeps present bits and reads missing bits as zero");
	[[NSFileManager defaultManager] removeItemAtPath:path error:NULL];
}

static NSString *boardKey(const FLBoard *b)
{
	NSMutableString *s = [NSMutableString string];
	for (int t = 0; t < FL_SLOTS; t++) {
		[s appendFormat:@"%d,%d:", b->cap[t], b->count[t]];
		for (int i = 0; i < b->count[t]; i++) [s appendFormat:@"%d", b->color[t][i]];
		[s appendString:@"|"];
	}
	return s;
}

static int dfsBoard(FLBoard *b, NSMutableSet *seen, int depth)
{
	if (fl_won(b)) return 1;
	if (depth > 160) return 0;
	NSString *key = boardKey(b);
	if ([seen containsObject:key]) return 0;
	[seen addObject:key];
	for (int src = 0; src < FL_SLOTS; src++) {
		for (int dst = 0; dst < FL_SLOTS; dst++) {
			if (!fl_can_pour(b, src, dst)) continue;
			FLBoard next = *b;
			fl_pour(&next, src, dst);
			if (dfsBoard(&next, seen, depth + 1)) return 1;
		}
	}
	return 0;
}

static void test_debug_level(void)
{
	uint8_t record[64];
	if (!fl_levels_debug_record(record)) {
		printf("SKIP debug level (compile with -DFL_DEBUG_LEVELS)\n");
		return;
	}
	FLBoard b;
	int d = 0, k = 0;
	CHECK(fl_board_load(&b, record, &d, &k) == 1, "debug record decodes");
	CHECK(k == 5 && d == 1, "debug record 3 colours + 2 empty");
	CHECK(dfsBoard(&b, [NSMutableSet set], 0) == 1, "debug level solvable (DFS)");
}

static void test_solver(void)
{
	uint8_t record[64];
	if (!fl_levels_debug_record(record)) return;
	FLBoard board;
	CHECK(fl_board_load(&board, record, NULL, NULL) == 1, "solver test board decodes");
	FLSolveResult result;
	memset(&result, 0, sizeof(result));
	CHECK(fl_solve_board(&board, &result, 40000, NULL) == 1, "solver finds a move");
	CHECK(result.found && result.src >= 0 && result.dst >= 0, "solver returns a valid move");
	CHECK(fl_can_pour(&board, result.src, result.dst) == 1, "suggested move is legal");
	volatile int cancel = 1;
	CHECK(fl_solve_board(&board, &result, 40000, &cancel) == 0, "solver honours cancel");
}

static int fl_completed_none(int level, void *context)
{
	(void)level; (void)context;
	return 0;
}

static void test_difficulty_index(void)
{
	NSString *path = [[NSProcessInfo processInfo].arguments count] > 1
		? [NSProcessInfo processInfo].arguments[1] : @"Resources/levels.bin";
	FLDifficultyIndex index;
	CHECK(fl_difficulty_index_build([path UTF8String], &index) == 1, "difficulty index builds");
	CHECK(index.total >= 1000000, "index covers all levels (%d)", index.total);
	int sum = 0;
	for (int d = 1; d <= FL_DIFFICULTY_MAX; d++) sum += index.counts[d];
	CHECK(sum == index.total, "difficulty buckets cover every level");
	for (int n = 1; n <= 4; n++) {
		int level = fl_difficulty_pick_next(&index, n, fl_completed_none, NULL);
		CHECK(level >= 1 && level <= index.total, "difficulty %d picks a level", n);
	}
	fl_difficulty_index_free(&index);
}

static void test_on_device_generator(void)
{
	for (int d = 1; d <= 10; d++) {
		uint64_t seed = fl_level_seed(0, d);
		FLBoard a, b;
		int attempts = 0;
		CHECK(fl_generate_level(seed, d, &a, &attempts) == 1,
			  "generated level for difficulty %d", d);
		CHECK(fl_generate_level(seed, d, &b, NULL) == 1,
			  "regenerated level for difficulty %d", d);
		CHECK(memcmp(&a, &b, sizeof(FLBoard)) == 0,
			  "difficulty %d is deterministic", d);
		FLSolveResult result;
		CHECK(fl_solve_board(&a, &result, 200000, NULL) == 1,
			  "generated difficulty %d is solvable", d);
		int empty = 0;
		for (int t = 0; t < FL_SLOTS; t++) {
			if (a.cap[t] && a.count[t] == 0) empty++;
		}
		CHECK(empty == 2, "difficulty %d starts with two empty flasks", d);
		CHECK(attempts > 0, "difficulty %d reports attempts", d);
	}
	CHECK(fl_mix64(0) == 0xE220A8397B1DCDAFull, "SplitMix64 reference value");
}

int main(int argc, const char *argv[])
{
	@autoreleasepool {
		test_pour_table();
		test_journal();
		test_win_deadend();
		test_levels();
		test_queue();
		test_game();
		test_save();
		test_debug_level();
		test_solver();
		test_difficulty_index();
		test_on_device_generator();
		printf("logic-test: %d checks, %d failures\n", gChecks, gFailures);
	}
	return gFailures == 0 ? 0 : 1;
}
