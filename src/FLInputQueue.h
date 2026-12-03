#ifndef FL_INPUTQUEUE_H
#define FL_INPUTQUEUE_H

#include "FLConfig.h"

#define FL_EVENT_UNDO 100
#define FL_EVENT_RESERVE 101

typedef struct {
	int items[FL_INPUT_QUEUE_MAX];
	int head;
	int count;
} FLInputQueue;

#ifdef __cplusplus
extern "C" {
#endif

void fl_inputqueue_init(FLInputQueue *q);
int fl_inputqueue_push(FLInputQueue *q, int event); /* 0 = dropped (full) */
int fl_inputqueue_pop(FLInputQueue *q, int *outEvent); /* 1 = event read, 0 = empty */
void fl_inputqueue_clear(FLInputQueue *q);
int fl_inputqueue_count(const FLInputQueue *q);

#ifdef __cplusplus
}
#endif

#endif
