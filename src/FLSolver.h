#ifndef FL_SOLVER_H
#define FL_SOLVER_H

#include "FLBoard.h"

typedef struct {
	int found;
	uint8_t src;
	uint8_t dst;
	int rewindSteps;
	int nodes;
} FLSolveResult;

#ifdef __cplusplus
extern "C" {
#endif

/* Weighted A* over the current board. `cancel` may be NULL. */
int fl_solve_board(const FLBoard *board, FLSolveResult *out,
				   int maxNodes, volatile int *cancel);

#ifdef __cplusplus
}
#endif

#endif
