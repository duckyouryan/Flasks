#import "FLSolver.h"
#include <stdlib.h>
#include <string.h>

#define FL_SOLVER_HEAP_FACTOR 4
#define FL_SOLVER_MAX_HASH_CAPACITY (1 << 20)
#define FL_SOLVER_WEIGHT 2

typedef struct {
	uint32_t tube[FL_SLOTS];
} FLCompact;

typedef struct {
	FLCompact compact;
	int parent;
	uint8_t firstSrc, firstDst;
	uint8_t lastSrc, lastDst;
	int g;
} FLNode;

typedef struct {
	int node;
	int f;
	int g;
} FLHeapItem;

typedef struct {
	uint32_t *keys;
	int keyWords;
	int capacity;
	int count;
} FLKeySet;

typedef struct {
	uint8_t cap[FL_SLOTS];
	int slots[FL_SLOTS];
	int slotCount;
} FLSolverContext;

static void fl_encode(const FLBoard *board, const FLSolverContext *ctx, FLCompact *out)
{
	memset(out, 0, sizeof(*out));
	for (int i = 0; i < ctx->slotCount; i++) {
		int t = ctx->slots[i];
		uint32_t code = (uint32_t)board->count[t] << 16;
		for (int j = 0; j < board->count[t]; j++) {
			code |= ((uint32_t)board->color[t][j] & 0xF) << (4 * j);
		}
		out->tube[i] = code;
	}
}

static void fl_decode(const FLCompact *compact, const FLSolverContext *ctx, FLBoard *board)
{
	memset(board, 0, sizeof(*board));
	for (int i = 0; i < FL_SLOTS; i++) board->cap[i] = ctx->cap[i];
	for (int i = 0; i < ctx->slotCount; i++) {
		int t = ctx->slots[i];
		uint32_t code = compact->tube[i];
		int count = (int)(code >> 16);
		if (count > FL_CAP) count = FL_CAP;
		board->count[t] = (uint8_t)count;
		for (int j = 0; j < count; j++) {
			board->color[t][j] = (uint8_t)((code >> (4 * j)) & 0xF);
		}
	}
	for (int t = 0; t < FL_SLOTS; t++) {
		if (board->cap[t] == 0) board->count[t] = 0;
	}
}

static void fl_canonical(const FLCompact *compact, const FLSolverContext *ctx, uint32_t *out)
{
	for (int i = 0; i < ctx->slotCount; i++) out[i] = compact->tube[i];
	for (int i = 1; i < ctx->slotCount; i++) {
		uint32_t value = out[i];
		int j = i - 1;
		while (j >= 0 && out[j] > value) { out[j + 1] = out[j]; j--; }
		out[j + 1] = value;
	}
}

static uint32_t fl_hash_key(const uint32_t *key, int words)
{
	uint32_t hash = 2166136261u;
	for (int i = 0; i < words; i++) {
		hash ^= key[i];
		hash *= 16777619u;
	}
	return hash;
}

static int fl_set_init(FLKeySet *set, int words, int maxNodes)
{
	int capacity = 16;
	while (capacity < maxNodes * 2 && capacity < FL_SOLVER_MAX_HASH_CAPACITY) capacity <<= 1;
	set->keys = (uint32_t *)calloc((size_t)capacity * words, sizeof(uint32_t));
	if (!set->keys) return 0;
	set->keyWords = words;
	set->capacity = capacity;
	set->count = 0;
	return 1;
}

static void fl_set_free(FLKeySet *set) { free(set->keys); set->keys = NULL; }

static int fl_set_contains_or_insert(FLKeySet *set, const uint32_t *key)
{
	uint32_t index = fl_hash_key(key, set->keyWords) & (uint32_t)(set->capacity - 1);
	for (;;) {
		uint32_t *slot = set->keys + (size_t)index * set->keyWords;
		int empty = 1;
		for (int i = 0; i < set->keyWords; i++) {
			if (slot[i] != 0) { empty = 0; break; }
		}
		if (empty) {
			memcpy(slot, key, (size_t)set->keyWords * sizeof(uint32_t));
			set->count++;
			return 1;
		}
		if (memcmp(slot, key, (size_t)set->keyWords * sizeof(uint32_t)) == 0) return 0;
		index = (index + 1) & (uint32_t)(set->capacity - 1);
	}
}

static int fl_heuristic(const FLCompact *compact, const FLSolverContext *ctx)
{
	int score = 0;
	uint8_t seen[256] = {0};
	uint8_t inTube[FL_CAP];
	for (int i = 0; i < ctx->slotCount; i++) {
		uint32_t code = compact->tube[i];
		int count = (int)(code >> 16);
		int distinct = 0;
		for (int j = 0; j < count; j++) {
			uint8_t c = (uint8_t)((code >> (4 * j)) & 0xF);
			if (j > 0 && c != (uint8_t)((code >> (4 * (j - 1))) & 0xF)) score++;
			int known = 0;
			for (int k = 0; k < distinct; k++) if (inTube[k] == c) { known = 1; break; }
			if (!known) {
				inTube[distinct++] = c;
				if (seen[c] < 255) seen[c]++;
			}
		}
	}
	for (int c = 1; c < 256; c++) if (seen[c] > 1) score += seen[c] - 1;
	return score;
}

static int fl_heap_less(const FLHeapItem *a, const FLHeapItem *b)
{
	if (a->f != b->f) return a->f < b->f;
	return a->g < b->g;
}

static void fl_heap_push(FLHeapItem *heap, int *count, FLHeapItem item)
{
	int i = (*count)++;
	while (i > 0) {
		int parent = (i - 1) / 2;
		if (!fl_heap_less(&item, &heap[parent])) break;
		heap[i] = heap[parent];
		i = parent;
	}
	heap[i] = item;
}

static FLHeapItem fl_heap_pop(FLHeapItem *heap, int *count)
{
	FLHeapItem root = heap[0];
	FLHeapItem last = heap[--(*count)];
	if (*count > 0) {
		int i = 0;
		for (;;) {
			int left = 2 * i + 1;
			if (left >= *count) break;
			int right = left + 1;
			int child = (right < *count && fl_heap_less(&heap[right], &heap[left])) ? right : left;
			if (!fl_heap_less(&heap[child], &last)) break;
			heap[i] = heap[child];
			i = child;
		}
		heap[i] = last;
	}
	return root;
}

int fl_solve_board(const FLBoard *board, FLSolveResult *out, int maxNodes, volatile int *cancel)
{
	if (!out) return 0;
	memset(out, 0, sizeof(*out));
	if (!board || maxNodes < 1) return 0;

	FLSolverContext ctx;
	memset(&ctx, 0, sizeof(ctx));
	ctx.slotCount = 0;
	for (int t = 0; t < FL_SLOTS; t++) {
		ctx.cap[t] = board->cap[t];
		if (board->cap[t] > 0) ctx.slots[ctx.slotCount++] = t;
	}
	if (ctx.slotCount < 2) return 0;

	FLNode *nodes = (FLNode *)malloc((size_t)maxNodes * sizeof(FLNode));
	FLHeapItem *heap = (FLHeapItem *)malloc((size_t)maxNodes * FL_SOLVER_HEAP_FACTOR * sizeof(FLHeapItem));
	FLKeySet set;
	if (!nodes || !heap || !fl_set_init(&set, ctx.slotCount, maxNodes)) {
		free(nodes); free(heap); fl_set_free(&set);
		return 0;
	}
	int nodeCount = 0, heapCount = 0;
	FLCompact start;
	fl_encode(board, &ctx, &start);
	nodes[0].compact = start;
	nodes[0].parent = -1;
	nodes[0].firstSrc = nodes[0].firstDst = 0xFF;
	nodes[0].lastSrc = nodes[0].lastDst = 0xFF;
	nodes[0].g = 0;
	nodeCount = 1;
	uint32_t key[FL_SLOTS];
	fl_canonical(&start, &ctx, key);
	fl_set_contains_or_insert(&set, key);
	int h0 = fl_heuristic(&start, &ctx);
	fl_heap_push(heap, &heapCount, (FLHeapItem){ 0, FL_SOLVER_WEIGHT * h0, 0 });

	int expanded = 0;
	int found = 0;
	while (heapCount > 0 && expanded < maxNodes && nodeCount < maxNodes) {
		if (cancel && (expanded & 127) == 0 && *cancel) break;
		FLHeapItem item = fl_heap_pop(heap, &heapCount);
		FLNode *node = &nodes[item.node];
		FLBoard current;
		fl_decode(&node->compact, &ctx, &current);
		expanded++;
		if (fl_won(&current)) {
			if (node->firstSrc != 0xFF) {
				out->found = 1;
				out->src = node->firstSrc;
				out->dst = node->firstDst;
			}
			found = 1;
			break;
		}

		int firstEmpty = -1;
		for (int i = 0; i < ctx.slotCount; i++) {
			if (current.count[ctx.slots[i]] == 0) { firstEmpty = i; break; }
		}
		for (int si = 0; si < ctx.slotCount; si++) {
			int src = ctx.slots[si];
			if (current.count[src] == 0 || fl_complete(&current, src)) continue;
			int uniform = fl_top_block(&current, src) == current.count[src];
			for (int di = 0; di < ctx.slotCount; di++) {
				int dst = ctx.slots[di];
				if (!fl_can_pour(&current, src, dst)) continue;
				if (uniform && current.count[dst] == 0) continue;
				if (di != firstEmpty && current.count[dst] == 0) continue;
				if (node->lastSrc == src && node->lastDst == dst) continue;
				if (nodeCount >= maxNodes || heapCount >= maxNodes * FL_SOLVER_HEAP_FACTOR) break;
				FLBoard next = current;
				fl_pour(&next, src, dst);
				FLCompact compact;
				fl_encode(&next, &ctx, &compact);
				fl_canonical(&compact, &ctx, key);
				if (!fl_set_contains_or_insert(&set, key)) continue;
				FLNode *child = &nodes[nodeCount];
				child->compact = compact;
				child->parent = item.node;
				if (node->parent < 0) {
					child->firstSrc = (uint8_t)src;
					child->firstDst = (uint8_t)dst;
				} else {
					child->firstSrc = node->firstSrc;
					child->firstDst = node->firstDst;
				}
				child->lastSrc = (uint8_t)src;
				child->lastDst = (uint8_t)dst;
				child->g = node->g + 1;
				int h = fl_heuristic(&compact, &ctx);
				int f = child->g + FL_SOLVER_WEIGHT * h;
				fl_heap_push(heap, &heapCount, (FLHeapItem){ nodeCount, f, child->g });
				nodeCount++;
			}
		}
	}
	out->nodes = expanded;
	free(nodes); free(heap); fl_set_free(&set);
	return found;
}
