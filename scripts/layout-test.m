#import <Foundation/Foundation.h>
#import "FLLayout.h"
#include <stdio.h>

static int failures = 0;
#define CHECK(cond, ...) do { if (!(cond)) { failures++; printf("FAIL: "); printf(__VA_ARGS__); printf("\n"); } } while (0)

static void test_area(const char *name, CGRect area)
{
	printf("%s %-6s %-7s %-7s %-7s %-8s %-8s %s\n", name,
		   "slots", "grid", "W", "segH", "gap N", "flaskH", "row margins");
	for (int slots = 5; slots <= FL_SLOTS; slots++) {
		CGRect frames[FL_SLOTS];
		int rows = 0, cols = 0;
		fl_board_grid(slots, area, &rows, &cols);
		CGFloat gap = fl_board_spacing(slots, area);
		CHECK(fl_board_layout(slots, area, frames) == slots, "%s: %d slots laid out", name, slots);
		for (int i = 0; i < slots; i++) {
			CHECK(CGRectContainsRect(area, frames[i]), "%s: slot %d inside area", name, i);
			for (int j = i + 1; j < slots; j++) {
				CHECK(!CGRectIntersectsRect(frames[i], frames[j]),
					  "%s: slots %d/%d do not overlap", name, i, j);
			}
		}
		for (int i = 0; i + 1 < slots; i++) {
			if (fabs(frames[i].origin.y - frames[i + 1].origin.y) < 0.01) {
				CGFloat actualGap = frames[i + 1].origin.x - CGRectGetMaxX(frames[i]);
				CHECK(fabs(actualGap - gap) < 0.01,
					  "%s: slot %d gap %.1f == N %.1f", name, i, actualGap, gap);
			}
		}
		CGFloat leftMargin = frames[0].origin.x - area.origin.x;
		CGFloat rightMargin = CGRectGetMaxX(area)
			- CGRectGetMaxX(frames[cols - 1 < slots ? cols - 1 : slots - 1]);
		CHECK(fabs(leftMargin - gap) < 0.01 && fabs(rightMargin - gap) < 0.01,
			  "%s: full row margins %.1f/%.1f == N %.1f", name, leftMargin, rightMargin, gap);
		printf("  %-6d %dx%-5d %-7.1f %-7.1f %-7.1f %-8.1f %.1f/%.1f\n",
			   slots, rows, cols, frames[0].size.width,
			   (frames[0].size.height - FL_FLASK_TOP_PAD - FL_FLASK_BOTTOM_PAD
				- FL_FLASK_HEADROOM) / FL_CAP,
			   gap, frames[0].size.height, leftMargin, rightMargin);
	}
}

int main(void)
{
	@autoreleasepool {
		/* iPad landscape and portrait minus status bar and navigation bar. */
		test_area("landscape", CGRectMake(0, 0, 1024, 704));
		test_area("portrait ", CGRectMake(0, 0, 768, 960));
		printf("layout-test: %s\n", failures == 0 ? "PASS" : "FAIL");
	}
	return failures == 0 ? 0 : 1;
}
