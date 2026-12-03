#import "FLInputQueue.h"

void fl_inputqueue_init(FLInputQueue *q)
{
	q->head = 0;
	q->count = 0;
}

int fl_inputqueue_push(FLInputQueue *q, int event)
{
	if (q->count >= FL_INPUT_QUEUE_MAX) return 0;
	int tail = (q->head + q->count) % FL_INPUT_QUEUE_MAX;
	q->items[tail] = event;
	q->count++;
	return 1;
}

int fl_inputqueue_pop(FLInputQueue *q, int *outEvent)
{
	if (q->count == 0) return 0;
	int event = q->items[q->head];
	q->head = (q->head + 1) % FL_INPUT_QUEUE_MAX;
	q->count--;
	if (outEvent) *outEvent = event;
	return 1;
}

void fl_inputqueue_clear(FLInputQueue *q)
{
	q->head = 0;
	q->count = 0;
}

int fl_inputqueue_count(const FLInputQueue *q)
{
	return q->count;
}
