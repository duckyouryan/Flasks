#import "FLLevelGenerator.h"
#import "FLConfig.h"
#import "FLSolver.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>

#define FL_PRNG_GAMMA 0x9E3779B97F4A7C15ull
#define FL_PRNG_M1 0xBF58476D1CE4E5B9ull
#define FL_PRNG_M2 0x94D049BB133111EBull

typedef struct { uint64_t state; } FLRandom;

uint64_t fl_mix64(uint64_t value)
{
	uint64_t state = value + FL_PRNG_GAMMA;
	uint64_t z = state;
	z = (z ^ (z >> 30)) * FL_PRNG_M1;
	z = (z ^ (z >> 27)) * FL_PRNG_M2;
	return z ^ (z >> 31);
}

static void fl_random_init(FLRandom *rng, uint64_t seed) { rng->state = seed; }

static uint64_t fl_random_next(FLRandom *rng)
{
	rng->state += FL_PRNG_GAMMA;
	uint64_t z = rng->state;
	z = (z ^ (z >> 30)) * FL_PRNG_M1;
	z = (z ^ (z >> 27)) * FL_PRNG_M2;
	return z ^ (z >> 31);
}

static uint32_t fl_random_below(FLRandom *rng, uint32_t n)
{
	return n > 0 ? (uint32_t)(fl_random_next(rng) % n) : 0;
}

static void fl_shuffle(uint8_t *items, int count, FLRandom *rng)
{
	for (int i = count - 1; i > 0; i--) {
		int j = (int)fl_random_below(rng, (uint32_t)(i + 1));
		uint8_t tmp = items[i];
		items[i] = items[j];
		items[j] = tmp;
	}
}

uint64_t fl_level_seed(uint64_t counter, int difficulty)
{
	return fl_mix64(counter ^ ((uint64_t)difficulty * FL_LEVEL_SEED_SALT));
}

static int fl_tube_complete(const uint8_t tube[FL_CAP])
{
	if (tube[0] == 0xFF) return 0;
	for (int i = 1; i < FL_CAP; i++) if (tube[i] != tube[0]) return 0;
	return 1;
}

static int fl_has_meaningful_move(const FLBoard *board)
{
	for (int src = 0; src < FL_SLOTS; src++) {
		if (board->cap[src] == 0 || !fl_can_pour(board, src, 0)) continue;
		int uniform = fl_top_block(board, src) == board->count[src];
		for (int dst = 0; dst < FL_SLOTS; dst++) {
			if (!fl_can_pour(board, src, dst)) continue;
			if (!(uniform && board->count[dst] == 0)) return 1;
		}
	}
	return 0;
}

int fl_generate_level(uint64_t seed, int difficulty, FLBoard *out, int *outAttempts)
{
	if (!out || difficulty < 1 || difficulty > 10) return 0;
	int colors = FL_DIFFICULTY_COLORS[difficulty];
	int flasks = colors + 2;
	if (flasks > FL_LEVEL_MAX_TUBES) return 0;

	for (int attempt = 0; attempt < FL_LEVEL_GENERATOR_MAX_ATTEMPTS; attempt++) {
		FLRandom rng;
		fl_random_init(&rng, fl_mix64(seed + (uint64_t)attempt * FL_PRNG_GAMMA));
		uint8_t segments[FL_LEVEL_MAX_TUBES * FL_CAP];
		int total = 0;
		for (int c = 0; c < colors; c++) {
			for (int i = 0; i < FL_CAP; i++) segments[total++] = (uint8_t)c;
		}
		fl_shuffle(segments, total, &rng);

		uint8_t tubes[FL_LEVEL_MAX_TUBES][FL_CAP];
		memset(tubes, 0xFF, sizeof(tubes)); /* 0xFF marks an empty slot internally */
		for (int t = 0; t < colors; t++) {
			memcpy(tubes[t], segments + t * FL_CAP, FL_CAP);
		}
		for (int t = 0; t < flasks; t++) {
			int j = (int)fl_random_below(&rng, (uint32_t)flasks);
			uint8_t tmp[FL_CAP];
			memcpy(tmp, tubes[t], FL_CAP);
			memcpy(tubes[t], tubes[j], FL_CAP);
			memcpy(tubes[j], tmp, FL_CAP);
		}

		int invalid = 0;
		for (int t = 0; t < flasks; t++) {
			if (fl_tube_complete(tubes[t])) { invalid = 1; break; }
		}
		if (invalid) continue;

		memset(out, 0, sizeof(*out));
		for (int t = 0; t < flasks; t++) {
			out->cap[t] = FL_CAP;
			int count = 0;
			for (int i = 0; i < FL_CAP; i++) {
				if (tubes[t][i] == 0xFF) break;
				out->color[t][i] = (uint8_t)(tubes[t][i] + 1);
				count++;
			}
			out->count[t] = (uint8_t)count;
		}
		if (!fl_has_meaningful_move(out)) continue;

		FLSolveResult result;
		if (fl_solve_board(out, &result, FL_LEVEL_GENERATOR_MAX_NODES, NULL)) {
			if (outAttempts) *outAttempts = attempt + 1;
			return 1;
		}
	}
	return 0;
}

int fl_sample_difficulty(int difficultySetting)
{
	if (difficultySetting < FL_DIFFICULTY_LEVEL_MIN) difficultySetting = FL_DIFFICULTY_LEVEL_MIN;
	if (difficultySetting > FL_DIFFICULTY_LEVEL_MAX) difficultySetting = FL_DIFFICULTY_LEVEL_MAX;
	int centre = 10 / difficultySetting;
	if (centre < 1) centre = 1;
	if (centre > 10) centre = 10;
	double weights[11];
	double sum = 0;
	for (int d = 1; d <= 10; d++) {
		double z = (double)(d - centre) / FL_DIFFICULTY_SIGMA;
		weights[d] = exp(-0.5 * z * z);
		sum += weights[d];
	}
	uint32_t cumulative[11];
	uint32_t running = 0;
	for (int d = 1; d <= 10; d++) {
		running += (uint32_t)(weights[d] / sum * 1000000.0);
		cumulative[d] = running;
	}
	cumulative[10] = 1000000;
	uint32_t pick = arc4random_uniform(1000000);
	for (int d = 1; d <= 10; d++) {
		if (pick < cumulative[d]) return d;
	}
	return 10;
}
