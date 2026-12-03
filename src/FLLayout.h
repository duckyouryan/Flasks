#ifndef FL_LAYOUT_H
#define FL_LAYOUT_H

#include <CoreGraphics/CGGeometry.h>
#include "FLConfig.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Fills out[0..n-1] with flask frames in the board area's coordinate space.
   Returns the number of slots laid out (0 when the area is too small). */
int fl_board_layout(int slots, CGRect area, CGRect *out);
void fl_board_grid(int slots, CGRect area, int *outRows, int *outColumns);
/* Gap between rows and between flasks in a row (also the side margin). */
CGFloat fl_board_spacing(int slots, CGRect area);

#ifdef __cplusplus
}
#endif

#endif
