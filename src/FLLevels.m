#import "FLLevels.h"
#include <string.h>

static uint32_t fl_be32(const uint8_t *p)
{
	return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16)
		 | ((uint32_t)p[2] << 8) | (uint32_t)p[3];
}

static int fl_bits_per_color(int colorCount)
{
	int bits = 1;
	while ((1 << bits) < colorCount) bits++;
	return bits > 8 ? 8 : bits;
}

uint32_t fl_record_payload_size(const uint8_t *record)
{
	if (!record) return 0;
	return fl_be32(record);
}

uint32_t fl_record_total_size(const uint8_t *record)
{
	uint32_t payload = fl_record_payload_size(record);
	if (payload == 0 || payload > FL_MAX_RECORD_BYTES) return 0;
	return payload + 4;
}

int fl_levels_parse(FLLevels *levels, const uint8_t *data, size_t length)
{
	if (!levels || !data || length < 9) return 0;
	if (memcmp(data, "WSLV", 4) != 0) return 0;
	if (data[4] != 1) return 0;
	uint32_t count = fl_be32(data + 5);
	if (count == 0 || count > FL_LEVELS_MAX_RECORDS) return 0;
	if (length < 9) return 0;

	levels->version = data[4];
	levels->count = (int)count;
	levels->data = data;
	levels->length = length;
	return 1;
}

const uint8_t *fl_levels_record(const FLLevels *levels, int levelNumber)
{
	if (!levels || !levels->data) return NULL;
	if (levelNumber < 1 || levelNumber > levels->count) return NULL;
	const uint8_t *p = levels->data + 9;
	const uint8_t *end = levels->data + levels->length;
	for (int level = 1; level <= levelNumber; level++) {
		if (p + 4 > end) return NULL;
		uint32_t payload = fl_be32(p);
		if (payload < 4 || payload > FL_MAX_RECORD_BYTES) return NULL;
		if (p + 4 + payload > end) return NULL;
		if (level == levelNumber) return p;
		p += 4 + payload;
	}
	return NULL;
}

int fl_board_color_count(const uint8_t *record)
{
	uint32_t payload = fl_record_payload_size(record);
	if (payload < 4) return 0;
	return record[4 + 2];
}

int fl_board_load(FLBoard *b, const uint8_t *record, int *outDifficulty, int *outFlasks)
{
	if (!b || !record) return 0;
	memset(b, 0, sizeof(*b));
	if (outDifficulty) *outDifficulty = 0;
	if (outFlasks) *outFlasks = 0;

	uint32_t payload = fl_record_payload_size(record);
	if (payload < 4 || payload > FL_MAX_RECORD_BYTES) return 0;
	const uint8_t *p = record + 4;
	int difficulty = p[0];
	int flasks = p[1];
	int colorCount = p[2];
	int capacity = p[3];
	if (difficulty < 1 || difficulty > 10) return 0;
	if (flasks < 1 || flasks > FL_SLOTS - 1) return 0;
	if (colorCount < 1 || colorCount > 255) return 0;
	if (capacity != FL_CAP) return 0;
	if (payload < 4 + (uint32_t)flasks) return 0;

	const uint8_t *fills = p + 4;
	int totalSegments = 0;
	for (int t = 0; t < flasks; t++) {
		if (fills[t] > FL_CAP) return 0;
		totalSegments += fills[t];
		b->cap[t] = FL_CAP;
		b->count[t] = fills[t];
	}
	int bits = fl_bits_per_color(colorCount);
	size_t packedSize = ((size_t)totalSegments * bits + 7) / 8;
	if (payload < 4 + (uint32_t)flasks + packedSize) return 0;

	const uint8_t *stream = fills + flasks;
	int bitPos = 0;
	for (int t = 0; t < flasks; t++) {
		for (int i = 0; i < b->count[t]; i++) {
			uint32_t value = 0;
			for (int bit = 0; bit < bits; bit++) {
				int absolute = bitPos + bit;
				uint8_t byte = stream[absolute / 8];
				uint32_t one = (byte >> (7 - (absolute % 8))) & 1;
				value = (value << 1) | one;
			}
			bitPos += bits;
			if (value >= (uint32_t)colorCount) return 0;
			b->color[t][i] = (uint8_t)(value + 1); /* internal palette is 1-based */
		}
	}
	size_t usedBits = (size_t)totalSegments * bits;
	for (size_t bit = usedBits; bit < packedSize * 8; bit++) {
		uint8_t byte = stream[bit / 8];
		if ((byte >> (7 - (bit % 8))) & 1) return 0; /* padding must be zero */
	}

	/* App-side presentation rule: empty flasks are always the last ones. */
	{
		FLBoard decoded = *b;
		uint8_t emptyColors[FL_SLOTS][FL_CAP];
		uint8_t emptyCounts[FL_SLOTS];
		int emptyCount = 0;
		int write = 0;
		for (int t = 0; t < flasks; t++) {
			if (decoded.count[t] == 0) {
				memcpy(emptyColors[emptyCount], decoded.color[t], FL_CAP);
				emptyCounts[emptyCount] = decoded.count[t];
				emptyCount++;
			} else {
				memcpy(b->color[write], decoded.color[t], FL_CAP);
				b->count[write] = decoded.count[t];
				b->cap[write] = decoded.cap[t];
				write++;
			}
		}
		for (int i = 0; i < emptyCount; i++) {
			memcpy(b->color[write], emptyColors[i], FL_CAP);
			b->count[write] = emptyCounts[i];
			b->cap[write] = FL_CAP;
			write++;
		}
		for (int t = write; t < FL_SLOTS; t++) {
			memset(b->color[t], 0, FL_CAP);
			b->count[t] = 0;
			b->cap[t] = 0;
		}
	}

	if (outDifficulty) *outDifficulty = difficulty;
	if (outFlasks) *outFlasks = flasks;
	return 1;
}

int fl_levels_open(FLLevelsFile *levels, const char *path)
{
	if (!levels || !path) return 0;
	levels->file = NULL;
	levels->count = 0;
	levels->version = 0;
	FILE *file = fopen(path, "rb");
	if (!file) return 0;
	uint8_t header[9];
	if (fread(header, 1, sizeof(header), file) != sizeof(header)) {
		fclose(file);
		return 0;
	}
	if (memcmp(header, "WSLV", 4) != 0 || header[4] != 1) {
		fclose(file);
		return 0;
	}
	uint32_t count = fl_be32(header + 5);
	if (count == 0 || count > FL_LEVELS_MAX_RECORDS) {
		fclose(file);
		return 0;
	}
	levels->file = file;
	levels->count = (int)count;
	levels->version = header[4];
	return 1;
}

int fl_levels_file_load_record(FLLevelsFile *levels, int levelNumber,
							   uint8_t *out, size_t capacity)
{
	if (!levels || !levels->file || !out) return 0;
	if (levelNumber < 1 || levelNumber > levels->count) return 0;
	if (fseek(levels->file, 9, SEEK_SET) != 0) return 0;
	for (int level = 1; level <= levelNumber; level++) {
		uint8_t sizeBytes[4];
		if (fread(sizeBytes, 1, 4, levels->file) != 4) return 0;
		uint32_t payload = fl_be32(sizeBytes);
		if (payload < 4 || payload > FL_MAX_RECORD_BYTES) return 0;
		size_t total = 4 + (size_t)payload;
		if (total > capacity) return 0;
		if (level == levelNumber) {
			memcpy(out, sizeBytes, 4);
			if (fread(out + 4, 1, payload, levels->file) != payload) return 0;
			return 1;
		}
		if (fseek(levels->file, (long)payload, SEEK_CUR) != 0) return 0;
	}
	return 0;
}

int fl_levels_read_next_difficulty(FLLevelsFile *levels, uint8_t *outDifficulty)
{
	if (!levels || !levels->file || !outDifficulty) return 0;
	uint8_t sizeBytes[4];
	if (fread(sizeBytes, 1, 4, levels->file) != 4) return 0;
	uint32_t payload = fl_be32(sizeBytes);
	if (payload < 4 || payload > FL_MAX_RECORD_BYTES) return 0;
	uint8_t difficulty = 0;
	if (fread(&difficulty, 1, 1, levels->file) != 1) return 0;
	if (fseek(levels->file, (long)(payload - 1), SEEK_CUR) != 0) return 0;
	*outDifficulty = difficulty;
	return 1;
}

void fl_levels_close(FLLevelsFile *levels)
{
	if (!levels || !levels->file) return;
	fclose(levels->file);
	levels->file = NULL;
	levels->count = 0;
}

int fl_levels_debug_record(uint8_t *out)
{
#ifndef FL_DEBUG_LEVELS
	(void)out;
	return 0;
#else
	/* difficulty 1, 5 flasks, 3 colours, cap 4; colours 0..2, one empty slot pair. */
	static const uint8_t record[] = {
		0x00, 0x00, 0x00, 0x0C,
		0x01, 0x05, 0x03, 0x04,
		0x04, 0x04, 0x04, 0x00, 0x00,
		0x18, 0x61, 0x86
	};
	if (!out) return 0;
	memcpy(out, record, sizeof(record));
	return 1;
#endif
}
