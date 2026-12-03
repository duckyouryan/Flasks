#ifndef FL_LEVEL_GENERATOR_H
#define FL_LEVEL_GENERATOR_H

#include <stdint.h>
#include "FLBoard.h"

#ifdef __cplusplus
extern "C" {
#endif

uint64_t fl_mix64(uint64_t value);
uint64_t fl_level_seed(uint64_t counter, int difficulty);
/* Deterministic solvable level for a difficulty and seed. Returns 1 on success. */
int fl_generate_level(uint64_t seed, int difficulty, FLBoard *out, int *outAttempts);
/* Samples generator difficulty 1..10 from the discrete Gaussian setting. */
int fl_sample_difficulty(int difficultySetting);

#ifdef __cplusplus
}
#endif

#endif
