#ifndef FL_BOARD_H
#define FL_BOARD_H

#include <stdint.h>
#include "FLConfig.h"

typedef struct {
	uint8_t color[FL_SLOTS][FL_CAP];
	uint8_t count[FL_SLOTS];
	uint8_t cap[FL_SLOTS];
} FLBoard;

#ifdef __cplusplus
extern "C" {
#endif

int fl_top_color(const FLBoard *b, int t);
int fl_top_block(const FLBoard *b, int t);
int fl_complete(const FLBoard *b, int t);
int fl_can_pour(const FLBoard *b, int src, int dst);
int fl_pour(FLBoard *b, int src, int dst);
void fl_unpour(FLBoard *b, int src, int dst, int amount);
int fl_won(const FLBoard *b);
int fl_has_move(const FLBoard *b);

#ifdef __cplusplus
}
#endif

#endif
