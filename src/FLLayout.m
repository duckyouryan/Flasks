#import "FLLayout.h"
#include <math.h>

typedef struct {
	CGFloat width;
	CGFloat spacing;
	int columns;
	int rows;
} FLLayoutParams;

static int fl_layout_params(int slots, CGRect area, FLLayoutParams *params)
{
	if (!params || slots <= 0 || slots > FL_SLOTS) return 0;
	if (area.size.width <= 0 || area.size.height <= 0) return 0;

	CGFloat width = fmin(FL_FLASK_MAX_WIDTH, area.size.width * FL_LAYOUT_WIDTH_FACTOR);
	if (width < FL_FLASK_MIN_WIDTH) width = FL_FLASK_MIN_WIDTH;

	for (;;) {
		int columns = slots;
		while (columns > 1
			   && columns * width + (columns + 1) * FL_LAYOUT_MIN_GAP > area.size.width) {
			columns--;
		}
		/* With a full row, side margins and horizontal gaps are all `spacing`. */
		CGFloat spacing = (area.size.width - columns * width) / (columns + 1);
		if (spacing < FL_LAYOUT_MIN_GAP) spacing = FL_LAYOUT_MIN_GAP;
		int rows = (slots + columns - 1) / columns;
		if (slots > 6 && rows < 2) rows = 2;
		/* Rows are balanced: the widest row (the top one when odd) sets the column count. */
		columns = (slots + rows - 1) / rows;
		spacing = (area.size.width - columns * width) / (columns + 1);
		if (spacing < FL_LAYOUT_MIN_GAP) spacing = FL_LAYOUT_MIN_GAP;
		CGFloat flaskHeight = FL_CAP * width * FL_SEGMENT_HEIGHT_FACTOR
			+ FL_FLASK_HEADROOM + FL_FLASK_TOP_PAD + FL_FLASK_BOTTOM_PAD;
		CGFloat totalHeight = rows * flaskHeight + (rows - 1) * spacing;
		if (totalHeight <= area.size.height || width <= FL_FLASK_MIN_WIDTH) {
			params->width = width;
			params->spacing = spacing;
			params->columns = columns;
			params->rows = rows;
			return 1;
		}
		width *= FL_LAYOUT_SHRINK_FACTOR;
	}
}

void fl_board_grid(int slots, CGRect area, int *outRows, int *outColumns)
{
	FLLayoutParams params;
	if (!fl_layout_params(slots, area, &params)) {
		if (outRows) *outRows = 1;
		if (outColumns) *outColumns = slots;
		return;
	}
	if (outRows) *outRows = params.rows;
	if (outColumns) *outColumns = params.columns;
}

CGFloat fl_board_spacing(int slots, CGRect area)
{
	FLLayoutParams params;
	if (!fl_layout_params(slots, area, &params)) return 0;
	return params.spacing;
}

int fl_board_layout(int slots, CGRect area, CGRect *out)
{
	if (!out) return 0;
	FLLayoutParams params;
	if (!fl_layout_params(slots, area, &params)) return 0;

	CGFloat flaskHeight = FL_CAP * params.width * FL_SEGMENT_HEIGHT_FACTOR
		+ FL_FLASK_HEADROOM + FL_FLASK_TOP_PAD + FL_FLASK_BOTTOM_PAD;
	CGFloat totalHeight = params.rows * flaskHeight + (params.rows - 1) * params.spacing;
	CGFloat y0 = area.origin.y + (area.size.height - totalHeight) / 2.0;

	for (int i = 0; i < slots; i++) {
		int base = slots / params.rows;
		int extra = slots % params.rows;
		int row = 0;
		int start = 0;
		for (; row < params.rows; row++) {
			int n = base + (row < extra ? 1 : 0);
			if (i < start + n) break;
			start += n;
		}
		int col = i - start;
		int inRow = base + (row < extra ? 1 : 0);
		CGFloat rowWidth = inRow * params.width + (inRow + 1) * params.spacing;
		CGFloat x = area.origin.x + (area.size.width - rowWidth) / 2.0 + params.spacing
					+ col * (params.width + params.spacing);
		CGFloat y = y0 + row * (flaskHeight + params.spacing);
		out[i] = CGRectMake(x, y, params.width, flaskHeight);
	}
	return slots;
}
