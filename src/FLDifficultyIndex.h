#ifndef FL_DIFFICULTY_INDEX_H
#define FL_DIFFICULTY_INDEX_H

#include <stdint.h>

#define FL_DIFFICULTY_MAX 10

typedef struct {
	int32_t *levels[FL_DIFFICULTY_MAX + 1];
	int counts[FL_DIFFICULTY_MAX + 1];
	int total;
} FLDifficultyIndex;

#ifdef __cplusplus
extern "C" {
#endif

/* Builds level-number lists per generator difficulty (1..10) from levels.bin. */
int fl_difficulty_index_build(const char *path, FLDifficultyIndex *out);
void fl_difficulty_index_free(FLDifficultyIndex *index);
/* Samples the next difficulty and returns an uncompleted level number, or -1. */
int fl_difficulty_pick_next(const FLDifficultyIndex *index, int difficultySetting,
							int (*isCompleted)(int level, void *context), void *context);

#ifdef __cplusplus
}
#endif

#endif
