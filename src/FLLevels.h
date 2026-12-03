#ifndef FL_LEVELS_H
#define FL_LEVELS_H

#include <stdint.h>
#include <stddef.h>
#include <stdio.h>
#include "FLConfig.h"
#include "FLBoard.h"

typedef struct {
	uint8_t version;
	int count;
	const uint8_t *data;
	size_t length;
} FLLevels;

#ifdef __cplusplus
extern "C" {
#endif

/* Parses the WSLV v1 header. Returns 1 on success. */
int fl_levels_parse(FLLevels *levels, const uint8_t *data, size_t length);
/* 1-based level number; returns a pointer to the 4-byte record-size prefix. */
const uint8_t *fl_levels_record(const FLLevels *levels, int levelNumber);
/* Size of the payload following the 4-byte prefix; 0 when malformed. */
uint32_t fl_record_payload_size(const uint8_t *record);
uint32_t fl_record_total_size(const uint8_t *record);
/* colour_count field of a record payload (0 when the prefix is malformed). */
int fl_board_color_count(const uint8_t *record);
/* Decodes a record prefix into a board. Returns 1 on success. */
int fl_board_load(FLBoard *b, const uint8_t *record, int *outDifficulty, int *outFlasks);
/* Streaming access: only the requested record is read into memory. */
typedef struct {
	FILE *file;
	int count;
	uint8_t version;
} FLLevelsFile;

int fl_levels_open(FLLevelsFile *levels, const char *path);
int fl_levels_file_load_record(FLLevelsFile *levels, int levelNumber,
							   uint8_t *out, size_t capacity);
/* Reads the difficulty byte of the next sequential record and skips its body. */
int fl_levels_read_next_difficulty(FLLevelsFile *levels, uint8_t *outDifficulty);
void fl_levels_close(FLLevelsFile *levels);

/* Debug level (only with -DFL_DEBUG_LEVELS), written as a full WSLV record. */
int fl_levels_debug_record(uint8_t *out);

#ifdef __cplusplus
}
#endif

#endif
