#ifndef FL_MOVELOG_H
#define FL_MOVELOG_H

#include <stdint.h>

typedef struct {
	uint8_t src;
	uint8_t dst;
	uint8_t amount;
} FLMove;

typedef struct {
	FLMove *items;
	int count;
	int capacity;
} FLMoveLog;

#ifdef __cplusplus
extern "C" {
#endif

void fl_movelog_init(FLMoveLog *log);
int fl_movelog_push(FLMoveLog *log, uint8_t src, uint8_t dst, uint8_t amount);
int fl_movelog_pop(FLMoveLog *log, FLMove *out);
void fl_movelog_clear(FLMoveLog *log);
void fl_movelog_free(FLMoveLog *log);

#ifdef __cplusplus
}
#endif

#endif
