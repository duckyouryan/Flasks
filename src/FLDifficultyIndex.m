#import "FLDifficultyIndex.h"
#import "FLLevels.h"
#import "FLConfig.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>

#define FL_DIFFICULTY_SAMPLE_SCALE 1000000u

static int fl_scan_difficulties(const char *path, int *counts, int *total)
{
	FLLevelsFile file;
	if (!fl_levels_open(&file, path)) return 0;
	for (int d = 0; d <= FL_DIFFICULTY_MAX; d++) counts[d] = 0;
	int level = 0;
	uint8_t difficulty = 0;
	while (fl_levels_read_next_difficulty(&file, &difficulty)) {
		level++;
		if (difficulty >= 1 && difficulty <= FL_DIFFICULTY_MAX) counts[difficulty]++;
	}
	fl_levels_close(&file);
	if (total) *total = level;
	return level > 0;
}

int fl_difficulty_index_build(const char *path, FLDifficultyIndex *out)
{
	if (!out || !path) return 0;
	memset(out, 0, sizeof(*out));
	int total = 0;
	if (!fl_scan_difficulties(path, out->counts, &total)) return 0;
	out->total = total;
	for (int d = 1; d <= FL_DIFFICULTY_MAX; d++) {
		if (out->counts[d] <= 0) continue;
		out->levels[d] = (int32_t *)malloc((size_t)out->counts[d] * sizeof(int32_t));
		if (!out->levels[d]) { fl_difficulty_index_free(out); return 0; }
	}
	FLLevelsFile file;
	if (!fl_levels_open(&file, path)) { fl_difficulty_index_free(out); return 0; }
	int written[FL_DIFFICULTY_MAX + 1];
	memset(written, 0, sizeof(written));
	int level = 0;
	uint8_t difficulty = 0;
	while (fl_levels_read_next_difficulty(&file, &difficulty)) {
		level++;
		if (difficulty >= 1 && difficulty <= FL_DIFFICULTY_MAX
			&& written[difficulty] < out->counts[difficulty]) {
			out->levels[difficulty][written[difficulty]++] = (int32_t)level;
		}
	}
	fl_levels_close(&file);
	return 1;
}

void fl_difficulty_index_free(FLDifficultyIndex *index)
{
	if (!index) return;
	for (int d = 1; d <= FL_DIFFICULTY_MAX; d++) {
		free(index->levels[d]);
		index->levels[d] = NULL;
	}
	memset(index->counts, 0, sizeof(index->counts));
	index->total = 0;
}

static int fl_first_uncompleted(const FLDifficultyIndex *index, int difficulty,
								int (*isCompleted)(int, void *), void *context)
{
	if (difficulty < 1 || difficulty > FL_DIFFICULTY_MAX) return -1;
	for (int i = 0; i < index->counts[difficulty]; i++) {
		int level = (int)index->levels[difficulty][i];
		if (!isCompleted || !isCompleted(level, context)) return level;
	}
	return -1;
}

int fl_difficulty_pick_next(const FLDifficultyIndex *index, int difficultySetting,
							int (*isCompleted)(int level, void *context), void *context)
{
	if (!index || index->total <= 0) return -1;
	if (difficultySetting < FL_DIFFICULTY_LEVEL_MIN) difficultySetting = FL_DIFFICULTY_LEVEL_MIN;
	if (difficultySetting > FL_DIFFICULTY_LEVEL_MAX) difficultySetting = FL_DIFFICULTY_LEVEL_MAX;

	int centre = 10 / difficultySetting;
	if (centre < 1) centre = 1;
	if (centre > FL_DIFFICULTY_MAX) centre = FL_DIFFICULTY_MAX;

	double weights[FL_DIFFICULTY_MAX + 1];
	double sum = 0;
	for (int d = 1; d <= FL_DIFFICULTY_MAX; d++) {
		double z = (double)(d - centre) / FL_DIFFICULTY_SIGMA;
		weights[d] = exp(-0.5 * z * z);
		sum += weights[d];
	}
	uint32_t cumulative[FL_DIFFICULTY_MAX + 1];
	uint32_t running = 0;
	for (int d = 1; d <= FL_DIFFICULTY_MAX; d++) {
		running += (uint32_t)(weights[d] / sum * FL_DIFFICULTY_SAMPLE_SCALE);
		cumulative[d] = running;
	}
	cumulative[FL_DIFFICULTY_MAX] = FL_DIFFICULTY_SAMPLE_SCALE;
	uint32_t pick = arc4random_uniform(FL_DIFFICULTY_SAMPLE_SCALE);
	int target = 1;
	for (int d = 1; d <= FL_DIFFICULTY_MAX; d++) {
		if (pick < cumulative[d]) { target = d; break; }
	}

	int level = fl_first_uncompleted(index, target, isCompleted, context);
	if (level >= 0) return level;
	/* Nearest available difficulty, lower one first on a tie. */
	for (int delta = 1; delta <= FL_DIFFICULTY_MAX; delta++) {
		int lower = target - delta;
		if (lower >= 1) {
			level = fl_first_uncompleted(index, lower, isCompleted, context);
			if (level >= 0) return level;
		}
		int upper = target + delta;
		if (upper <= FL_DIFFICULTY_MAX) {
			level = fl_first_uncompleted(index, upper, isCompleted, context);
			if (level >= 0) return level;
		}
	}
	return -1;
}
