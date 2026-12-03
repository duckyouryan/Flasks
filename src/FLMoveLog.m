#import "FLMoveLog.h"
#include "FLConfig.h"
#include <stdlib.h>
#include <string.h>

void fl_movelog_init(FLMoveLog *log)
{
	log->capacity = FL_MOVELOG_INITIAL_CAPACITY;
	log->count = 0;
	log->items = (FLMove *)malloc((size_t)log->capacity * sizeof(FLMove));
}

int fl_movelog_push(FLMoveLog *log, uint8_t src, uint8_t dst, uint8_t amount)
{
	if (log->count == log->capacity) {
		int next = log->capacity * 2;
		FLMove *grown = (FLMove *)realloc(log->items, (size_t)next * sizeof(FLMove));
		if (!grown) return 0;
		log->items = grown;
		log->capacity = next;
	}
	FLMove *m = &log->items[log->count++];
	m->src = src;
	m->dst = dst;
	m->amount = amount;
	return 1;
}

int fl_movelog_pop(FLMoveLog *log, FLMove *out)
{
	if (log->count == 0) return 0;
	FLMove m = log->items[--log->count];
	if (out) *out = m;
	return 1;
}

void fl_movelog_clear(FLMoveLog *log)
{
	log->count = 0;
}

void fl_movelog_free(FLMoveLog *log)
{
	free(log->items);
	log->items = NULL;
	log->count = 0;
	log->capacity = 0;
}
