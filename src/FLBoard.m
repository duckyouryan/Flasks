#import "FLBoard.h"
#include <string.h>

static int fl_valid_slot(int t)
{
	return t >= 0 && t < FL_SLOTS;
}

int fl_top_color(const FLBoard *b, int t)
{
	if (!fl_valid_slot(t) || b->count[t] == 0) return 0;
	return b->color[t][b->count[t] - 1];
}

int fl_top_block(const FLBoard *b, int t)
{
	if (!fl_valid_slot(t) || b->count[t] == 0) return 0;
	int c = b->color[t][b->count[t] - 1];
	int n = 0;
	for (int i = b->count[t] - 1; i >= 0 && b->color[t][i] == c; i--) n++;
	return n;
}

int fl_complete(const FLBoard *b, int t)
{
	if (!fl_valid_slot(t) || b->cap[t] != FL_CAP || b->count[t] != FL_CAP) return 0;
	int c = b->color[t][0];
	for (int i = 1; i < FL_CAP; i++) {
		if (b->color[t][i] != c) return 0;
	}
	return 1;
}

int fl_can_pour(const FLBoard *b, int src, int dst)
{
	if (!fl_valid_slot(src) || !fl_valid_slot(dst)) return 0;
	if (src == dst) return 0;
	if (b->cap[dst] <= 0 || b->count[src] <= 0) return 0;
	if (fl_complete(b, src) || fl_complete(b, dst)) return 0;
	if (b->count[dst] >= b->cap[dst]) return 0;
	if (b->count[dst] > 0 && fl_top_color(b, dst) != fl_top_color(b, src)) return 0;
	return 1;
}

int fl_pour(FLBoard *b, int src, int dst)
{
	if (!fl_can_pour(b, src, dst)) return 0;
	int amount = fl_top_block(b, src);
	int room = b->cap[dst] - b->count[dst];
	if (amount > room) amount = room;

	int srcIndex = b->count[src] - amount;
	int oldSrcCount = b->count[src];
	for (int i = 0; i < amount; i++) {
		b->color[dst][b->count[dst] + i] = b->color[src][srcIndex + i];
	}
	b->count[src] = (uint8_t)(b->count[src] - amount);
	b->count[dst] = (uint8_t)(b->count[dst] + amount);
	for (int i = b->count[src]; i < oldSrcCount; i++) b->color[src][i] = 0;
	return amount;
}

void fl_unpour(FLBoard *b, int src, int dst, int amount)
{
	if (!fl_valid_slot(src) || !fl_valid_slot(dst) || amount <= 0) return;
	if (amount > b->count[dst]) amount = b->count[dst];
	int room = (int)b->cap[src] - b->count[src];
	if (amount > room) amount = room;

	int dstIndex = b->count[dst] - amount;
	int oldDstCount = b->count[dst];
	for (int i = 0; i < amount; i++) {
		b->color[src][b->count[src] + i] = b->color[dst][dstIndex + i];
	}
	b->count[src] = (uint8_t)(b->count[src] + amount);
	b->count[dst] = (uint8_t)(b->count[dst] - amount);
	for (int i = b->count[dst]; i < oldDstCount; i++) b->color[dst][i] = 0;
}

int fl_won(const FLBoard *b)
{
	for (int t = 0; t < FL_SLOTS; t++) {
		if (b->count[t] == 0) continue;
		if (!fl_complete(b, t)) return 0;
	}
	return 1;
}

int fl_has_move(const FLBoard *b)
{
	for (int src = 0; src < FL_SLOTS; src++) {
		for (int dst = 0; dst < FL_SLOTS; dst++) {
			if (fl_can_pour(b, src, dst)) return 1;
		}
	}
	return 0;
}
