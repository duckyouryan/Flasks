#import "FLBoardView.h"
#import "FLGame.h"
#import "FLPalette.h"
#import "FLConfig.h"
#import "FLLayout.h"
#import <QuartzCore/QuartzCore.h>
#include <math.h>
#include <stdlib.h>
#include <stddef.h>

NSString *const FLBoardViewInputNotification = @"FLBoardViewInputNotification";

#define FL_GL_MAX_VERTICES 8192

typedef struct { GLfloat r, g, b, a; } FLGLColor;
typedef struct { GLfloat x, y, r, g, b, a; } FLVertex;
typedef struct { GLfloat x, y, u, v; } FLTexVertex;

static const char *fl_vertex_shader =
	"attribute vec4 a_position;\n"
	"attribute vec4 a_color;\n"
	"varying vec4 v_color;\n"
	"uniform mat4 u_projection;\n"
	"void main() {\n"
	"  v_color = a_color;\n"
	"  gl_Position = u_projection * a_position;\n"
	"}\n";

static const char *fl_fragment_shader =
	"precision mediump float;\n"
	"varying vec4 v_color;\n"
	"void main() { gl_FragColor = v_color; }\n";

static const char *fl_tex_vertex_shader =
	"attribute vec4 a_position;\n"
	"attribute vec2 a_tex;\n"
	"varying vec2 v_tex;\n"
	"uniform mat4 u_projection;\n"
	"void main() {\n"
	"  v_tex = a_tex;\n"
	"  gl_Position = u_projection * a_position;\n"
	"}\n";

static const char *fl_tex_fragment_shader =
	"precision mediump float;\n"
	"varying vec2 v_tex;\n"
	"uniform sampler2D u_texture;\n"
	"uniform vec4 u_tint;\n"
	"void main() {\n"
	"  vec4 texel = texture2D(u_texture, v_tex);\n"
	"  gl_FragColor = vec4(u_tint.rgb, texel.a * u_tint.a);\n"
	"}\n";

static GLuint fl_compile_shader(GLenum type, const char *source)
{
	GLuint shader = glCreateShader(type);
	glShaderSource(shader, 1, &source, NULL);
	glCompileShader(shader);
	GLint compiled = 0;
	glGetShaderiv(shader, GL_COMPILE_STATUS, &compiled);
	if (!compiled) {
		GLchar log[512];
		glGetShaderInfoLog(shader, sizeof(log), NULL, log);
		NSLog(@"FLBoardView shader error: %s", log);
		glDeleteShader(shader);
		return 0;
	}
	return shader;
}

static GLuint fl_make_program(const char *vertexSource, const char *fragmentSource)
{
	GLuint vertex = fl_compile_shader(GL_VERTEX_SHADER, vertexSource);
	GLuint fragment = fl_compile_shader(GL_FRAGMENT_SHADER, fragmentSource);
	if (!vertex || !fragment) return 0;
	GLuint program = glCreateProgram();
	glAttachShader(program, vertex);
	glAttachShader(program, fragment);
	glLinkProgram(program);
	GLint linked = 0;
	glGetProgramiv(program, GL_LINK_STATUS, &linked);
	if (!linked) {
		GLchar log[512];
		glGetProgramInfoLog(program, sizeof(log), NULL, log);
		NSLog(@"FLBoardView program error: %s", log);
		glDeleteProgram(program);
		program = 0;
	}
	glDeleteShader(vertex);
	glDeleteShader(fragment);
	return program;
}

static FLGLColor fl_gl_color(UIColor *color)
{
	CGFloat r = 0, g = 0, b = 0, a = 1;
	[color getRed:&r green:&g blue:&b alpha:&a];
	return (FLGLColor){ (GLfloat)r, (GLfloat)g, (GLfloat)b, (GLfloat)a };
}

static void fl_set_projection(GLfloat *m, CGFloat width, CGFloat height)
{
	for (int i = 0; i < 16; i++) m[i] = 0;
	if (width <= 0 || height <= 0) return;
	m[0] = 2.0f / (GLfloat)width;
	m[5] = -2.0f / (GLfloat)height;
	m[10] = -1.0f;
	m[12] = -1.0f;
	m[13] = 1.0f;
	m[15] = 1.0f;
}

static int fl_append_vertex(FLVertex *vertices, int count, CGPoint point, FLGLColor color)
{
	if (count >= FL_GL_MAX_VERTICES) return count;
	vertices[count] = (FLVertex){
		(GLfloat)point.x, (GLfloat)point.y,
		color.r, color.g, color.b, color.a
	};
	return count + 1;
}

static int fl_append_triangle(FLVertex *vertices, int count,
							  CGPoint a, CGPoint b, CGPoint c, FLGLColor color)
{
	count = fl_append_vertex(vertices, count, a, color);
	count = fl_append_vertex(vertices, count, b, color);
	return fl_append_vertex(vertices, count, c, color);
}

static int fl_append_quad(FLVertex *vertices, int count,
						  CGPoint a, CGPoint b, CGPoint c, CGPoint d, FLGLColor color)
{
	count = fl_append_triangle(vertices, count, a, b, c, color);
	return fl_append_triangle(vertices, count, a, c, d, color);
}

static int fl_append_rect(FLVertex *vertices, int count, CGRect rect, FLGLColor color)
{
	CGPoint a = CGPointMake(CGRectGetMinX(rect), CGRectGetMinY(rect));
	CGPoint b = CGPointMake(CGRectGetMaxX(rect), CGRectGetMinY(rect));
	CGPoint c = CGPointMake(CGRectGetMaxX(rect), CGRectGetMaxY(rect));
	CGPoint d = CGPointMake(CGRectGetMinX(rect), CGRectGetMaxY(rect));
	return fl_append_quad(vertices, count, a, b, c, d, color);
}

/* Path of the flask: flat top, vertical sides, two quarter-arcs at the bottom. */
static int fl_rounded_points(CGRect rect, CGFloat radius, CGPoint points[], int capacity)
{
	CGFloat r = MIN(radius, rect.size.width / 2);
	if (r <= 0) return 0;
	const int segments = FL_GL_ARC_SEGMENTS;
	int n = 0;
	if (capacity < 3 + 2 * (segments + 1) + 1) return 0;
	points[n++] = CGPointMake(CGRectGetMinX(rect), CGRectGetMinY(rect));
	points[n++] = CGPointMake(CGRectGetMaxX(rect), CGRectGetMinY(rect));
	points[n++] = CGPointMake(CGRectGetMaxX(rect), CGRectGetMaxY(rect) - r);
	for (int i = 0; i <= segments; i++) {
		CGFloat angle = (CGFloat)i * M_PI_2 / segments;
		points[n++] = CGPointMake(CGRectGetMaxX(rect) - r + r * cos(angle),
								  CGRectGetMaxY(rect) - r + r * sin(angle));
	}
	points[n++] = CGPointMake(CGRectGetMinX(rect) + r, CGRectGetMaxY(rect));
	for (int i = 0; i <= segments; i++) {
		CGFloat angle = M_PI_2 + (CGFloat)i * M_PI_2 / segments;
		points[n++] = CGPointMake(CGRectGetMinX(rect) + r + r * cos(angle),
								  CGRectGetMaxY(rect) - r + r * sin(angle));
	}
	return n;
}

/* Filled rounded-bottom shape (used for the stencil mask). */
static int fl_append_rounded(FLVertex *vertices, int count, CGRect rect,
							 CGFloat radius, FLGLColor color)
{
	CGPoint points[64];
	int n = fl_rounded_points(rect, radius, points, 64);
	if (n < 3) return fl_append_rect(vertices, count, rect, color);
	CGPoint center = CGPointMake(CGRectGetMidX(rect), CGRectGetMidY(rect));
	for (int i = 0; i < n - 1; i++) {
		count = fl_append_triangle(vertices, count, center, points[i], points[i + 1], color);
	}
	return fl_append_triangle(vertices, count, center, points[n - 1], points[0], color);
}

/* Stroke as the region between two concentric rounded-bottom paths. */
static int fl_append_ring(FLVertex *vertices, int count, CGRect outer, CGRect inner,
						  CGFloat outerRadius, CGFloat innerRadius, FLGLColor color)
{
	CGPoint outerPoints[64];
	CGPoint innerPoints[64];
	int n = fl_rounded_points(outer, outerRadius, outerPoints, 64);
	int m = fl_rounded_points(inner, innerRadius, innerPoints, 64);
	if (n < 3 || m != n) return count;
	for (int i = 0; i < n - 1; i++) {
		count = fl_append_quad(vertices, count, outerPoints[i], outerPoints[i + 1],
							   innerPoints[i + 1], innerPoints[i], color);
	}
	return fl_append_quad(vertices, count, outerPoints[n - 1], outerPoints[0],
						  innerPoints[0], innerPoints[n - 1], color);
}

@interface FLBoardView () {
	EAGLContext *_glContext;
	GLuint _program;
	GLuint _colorBuffer;
	GLuint _textureProgram;
	GLuint _textureBuffer;
	GLuint _plusTexture;
	GLint _positionSlot;
	GLint _colorSlot;
	GLint _projectionSlot;
	GLint _texPositionSlot;
	GLint _texCoordSlot;
	GLint _texProjectionSlot;
	GLint _texSamplerSlot;
	GLint _texTintSlot;
	GLfloat _projection[16];
	FLVertex _vertices[FL_GL_MAX_VERTICES];
	FLTexVertex _texVertices[6];
	FLGLColor _palette[FL_PALETTE_COUNT];
	int _paletteCount;
	FLGLColor _background;
	FLGLColor _glass;
	FLGLColor _outline;
	FLGLColor _border;
	FLGLColor _topLine;
	FLGLColor _selection;
	FLGLColor _selectionDark;
	FLGLColor _blinkColor;
	FLGLColor _separator;
	FLGLColor _dim;
	FLGLColor _gloss;
	FLGLColor _buyTint;
	FLGLColor _hintColor;
	int _selectedSlot;
	double _animationScale;
	CGFloat _lift[FL_SLOTS];
	CGFloat _liftFrom[FL_SLOTS];
	CGFloat _liftTarget[FL_SLOTS];
	double _liftStart[FL_SLOTS];
	BOOL _liftAnimating[FL_SLOTS];
}
@end

@implementation FLBoardView

- (instancetype)initWithFrame:(CGRect)frame
{
	EAGLContext *context = [[EAGLContext alloc] initWithAPI:kEAGLRenderingAPIOpenGLES2];
	self = [super initWithFrame:frame context:context];
	if (self) {
		_glContext = context;
		self.context = context;
		self.delegate = self;
		self.drawableStencilFormat = GLKViewDrawableStencilFormat8;
		self.drawableMultisample = GLKViewDrawableMultisample4X;
		self.enableSetNeedsDisplay = YES;
		self.opaque = YES;
		self.multipleTouchEnabled = NO;
		_selectedSlot = -1;
		_animationScale = 1.0;
		[self setupGL];
	}
	return self;
}

- (void)dealloc
{
	[EAGLContext setCurrentContext:_glContext];
	if (_program) glDeleteProgram(_program);
	if (_textureProgram) glDeleteProgram(_textureProgram);
	if (_colorBuffer) glDeleteBuffers(1, &_colorBuffer);
	if (_textureBuffer) glDeleteBuffers(1, &_textureBuffer);
	if (_plusTexture) glDeleteTextures(1, &_plusTexture);
}

- (void)setupGL
{
	[EAGLContext setCurrentContext:_glContext];
	glClearStencil(0);
	_program = fl_make_program(fl_vertex_shader, fl_fragment_shader);
	_textureProgram = fl_make_program(fl_tex_vertex_shader, fl_tex_fragment_shader);
	glGenBuffers(1, &_colorBuffer);
	glGenBuffers(1, &_textureBuffer);

	_positionSlot = glGetAttribLocation(_program, "a_position");
	_colorSlot = glGetAttribLocation(_program, "a_color");
	_projectionSlot = glGetUniformLocation(_program, "u_projection");
	_texPositionSlot = glGetAttribLocation(_textureProgram, "a_position");
	_texCoordSlot = glGetAttribLocation(_textureProgram, "a_tex");
	_texProjectionSlot = glGetUniformLocation(_textureProgram, "u_projection");
	_texSamplerSlot = glGetUniformLocation(_textureProgram, "u_texture");
	_texTintSlot = glGetUniformLocation(_textureProgram, "u_tint");

	[self reloadTheme];
	[self setupPlusTexture];
}

- (void)reloadTheme
{
	_background = fl_gl_color([FLPalette background]);
	_glass = fl_gl_color([FLPalette glass]);
	_outline = fl_gl_color([FLPalette glassOutline]);
	_border = fl_gl_color([FLPalette border]);
	_topLine = fl_gl_color([FLPalette topLine]);
	_selection = fl_gl_color([FLPalette selection]);
	_selectionDark = fl_gl_color([FLPalette selectionDark]);
	_blinkColor = fl_gl_color([FLPalette blink]);
	_separator = fl_gl_color([FLPalette separator]);
	_dim = fl_gl_color([FLPalette dim]);
	_gloss = fl_gl_color([FLPalette gloss]);
	_buyTint = fl_gl_color([FLPalette systemBlue]);
	_hintColor = fl_gl_color([FLPalette selectionDark]);
	[self reloadPalette];
	[self setNeedsDisplay];
}

- (void)reloadPalette
{
	_paletteCount = (int)FL_PALETTE_COUNT - 1;
	for (int i = 0; i < (int)FL_PALETTE_COUNT; i++) {
		_palette[i] = fl_gl_color([FLPalette colorForIndex:i]);
	}
}

- (void)setupPlusTexture
{
	UIImage *image = [FLPalette loadImageNamed:@"plus.app"];
	if (!image) return;
	CGSize size = image.size;
	int width = (int)size.width;
	int height = (int)size.height;
	NSMutableData *data = [NSMutableData dataWithLength:(NSUInteger)(width * height * 4)];
	CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
	CGContextRef context = CGBitmapContextCreate([data mutableBytes], (size_t)width, (size_t)height,
												 8, (size_t)(width * 4), space,
												 kCGImageAlphaPremultipliedLast | kCGBitmapByteOrderDefault);
	CGColorSpaceRelease(space);
	if (!context) return;
	CGContextClearRect(context, CGRectMake(0, 0, width, height));
	CGContextDrawImage(context, CGRectMake(0, 0, width, height), image.CGImage);
	CGContextRelease(context);
	glGenTextures(1, &_plusTexture);
	glBindTexture(GL_TEXTURE_2D, _plusTexture);
	glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, width, height, 0, GL_RGBA, GL_UNSIGNED_BYTE, [data bytes]);
	glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
	glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
	glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
	glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
}

- (void)setSelectedSlot:(int)slot now:(double)now
{
	if (slot == _selectedSlot) return;
	for (int i = 0; i < FL_SLOTS; i++) {
		CGFloat target = (i == slot) ? FL_SELECTED_LIFT_PT : 0;
		if (fabs(_liftTarget[i] - target) < 0.01) continue;
		_liftFrom[i] = _lift[i];
		_liftTarget[i] = target;
		_liftStart[i] = now;
		_liftAnimating[i] = YES;
	}
	_selectedSlot = slot;
}

- (BOOL)selectionAnimating
{
	for (int i = 0; i < FL_SLOTS; i++) if (_liftAnimating[i]) return YES;
	return NO;
}

- (BOOL)updateSelectionAnimation:(double)now
{
	BOOL any = NO;
	for (int i = 0; i < FL_SLOTS; i++) {
		if (!_liftAnimating[i]) continue;
		double p = (now - _liftStart[i]) / (FL_SELECT_ANIM_SECONDS * _animationScale);
		if (p >= 1) {
			_lift[i] = _liftTarget[i];
			_liftAnimating[i] = NO;
		} else {
			if (p < 0) p = 0;
			double eased = 1.0 - pow(1.0 - p, 3.0);
			_lift[i] = _liftFrom[i] + (_liftTarget[i] - _liftFrom[i]) * eased;
			any = YES;
		}
	}
	return any;
}

- (int)visibleSlots
{
	FLGame *game = self.game;
	if (!game) return 0;
	return game.flaskCount + 1;
}

- (int)boardSlotForIndex:(int)index
{
	FLGame *game = self.game;
	if (!game) return index;
	return index < game.flaskCount ? index : FL_RESERVE;
}

/* Only purchased sectors of the reserve have glass and an outline. */
- (int)displayIndexForBoardSlot:(int)slot
{
	FLGame *game = self.game;
	if (!game || slot != FL_RESERVE) return slot;
	return game.flaskCount;
}

- (CGRect)reserveBodyFrameForFlask:(CGRect)flask capacity:(int)capacity
{
	if (capacity <= 0) return CGRectZero;
	CGFloat segmentH = (flask.size.height - FL_FLASK_HEADROOM) / FL_CAP;
	CGFloat height = capacity * segmentH + FL_FLASK_HEADROOM;
	return CGRectMake(flask.origin.x, CGRectGetMaxY(flask) - height,
					  flask.size.width, height);
}

- (CGRect)reservePlusFrameForFlask:(CGRect)flask capacity:(int)capacity
{
	if (capacity >= FL_CAP) return CGRectZero;
	CGFloat segmentH = (flask.size.height - FL_FLASK_HEADROOM) / FL_CAP;
	/* Draw at the PNG's intrinsic size: scaling a 19px icon makes it blurry. */
	CGSize iconSize = [FLPalette loadImageNamed:@"plus.app"].size;
	CGFloat bodyTop = CGRectGetMaxY(flask) - (capacity * segmentH + FL_FLASK_HEADROOM);
	CGFloat y = bodyTop - segmentH;
	return CGRectMake(CGRectGetMidX(flask) - iconSize.width / 2,
					  y + (segmentH - iconSize.height) / 2,
					  iconSize.width, iconSize.height);
}

/*
 ZStack-style model (view points, y grows downward):

   W      = flask width from fl_board_layout()
   Hseg   = W * FL_SEGMENT_HEIGHT_FACTOR
   flaskH = FL_CAP * Hseg + FL_FLASK_HEADROOM        (5pt empty above liquid)
   mask   = flask rect, rounded bottom radius W / 2  (top is flat/open)
   bottom_i = flask.maxY - i * Hseg                  (i = 0 at glass bottom)
   seg_i  = (flask.x, bottom_(i+1), W, Hseg * scale_i)  -- plain rectangle

 All liquid/gloss/overlay rectangles are drawn through the stencil mask, so
 the bottom rectangle automatically follows the glass arc; no per-segment
 rounding formulas and no separator lines.

 Border is a ring between the flask path and the same path inset by
 FL_BORDER_WIDTH (1pt, black); the top edge is overpainted with a 75% gray
 line so the flask does not look sealed. Selection/blink add outer rings.
 The reserve draws only added liquid sectors; the plus icon is placed at the
 intrinsic PNG size in the next sector above them.
*/
- (void)drawVertices:(int)count
{
	if (count <= 0) return;
	glBindBuffer(GL_ARRAY_BUFFER, _colorBuffer);
	glBufferData(GL_ARRAY_BUFFER, (GLsizeiptr)(count * sizeof(FLVertex)),
				 _vertices, GL_DYNAMIC_DRAW);
	glEnableVertexAttribArray(_positionSlot);
	glVertexAttribPointer(_positionSlot, 2, GL_FLOAT, GL_FALSE, sizeof(FLVertex),
						  (void *)offsetof(FLVertex, x));
	glEnableVertexAttribArray(_colorSlot);
	glVertexAttribPointer(_colorSlot, 4, GL_FLOAT, GL_FALSE, sizeof(FLVertex),
						  (void *)offsetof(FLVertex, r));
	glDrawArrays(GL_TRIANGLES, 0, count);
}

- (void)glkView:(GLKView *)view drawInRect:(CGRect)rect
{
	[EAGLContext setCurrentContext:_glContext];
	fl_set_projection(_projection, self.bounds.size.width, self.bounds.size.height);
	glViewport(0, 0, (GLsizei)self.drawableWidth, (GLsizei)self.drawableHeight);
	glClearColor(_background.r, _background.g, _background.b, 1.0);
	glClear(GL_COLOR_BUFFER_BIT | GL_STENCIL_BUFFER_BIT);
	glDisable(GL_DEPTH_TEST);
	glEnable(GL_BLEND);
	glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
	glUseProgram(_program);
	glUniformMatrix4fv(_projectionSlot, 1, GL_FALSE, _projection);

	FLGame *game = self.game;
	if (game) {
		int slots = [self visibleSlots];
		CGRect frames[FL_SLOTS];
		if (fl_board_layout(slots, self.bounds, frames) == slots) {
			FLBoard board = game.board;
			FLAnim anim = game.anim;
			FLBlink blink = game.blink;
			int selected = game.selected;
			double now = CACurrentMediaTime();
			CGFloat progress = 0;
			if (anim.active && anim.duration > 0) {
				progress = (CGFloat)((now - anim.startTime) / anim.duration);
				progress = MAX(0, MIN(1, progress));
			}
			int pourColor = anim.active ? fl_top_color(&board, anim.dst) : 0;
			int blinkPhase = -1;
			if (blink.tube >= 0 && now >= blink.startTime) {
				blinkPhase = (int)((now - blink.startTime)
					/ (FL_BLINK_PHASE_SECONDS * _animationScale)) % FL_BLINK_PHASES;
			}
			BOOL blinkOn = blinkPhase >= 0 && (blinkPhase % 2 == 0);

			/* Pass 1: write the union of all flask shapes into the stencil buffer. */
			int maskCount = 0;
			for (int t = 0; t < slots; t++) {
				int slot = [self boardSlotForIndex:t];
				CGRect flask = frames[t];
				flask.origin.y -= _lift[slot];
				if (slot == FL_RESERVE) {
					flask = [self reserveBodyFrameForFlask:flask
												capacity:board.cap[FL_RESERVE]];
					if (CGRectIsEmpty(flask)) continue;
				}
				maskCount = fl_append_rounded(_vertices, maskCount, flask,
											 flask.size.width * FL_CORNER_RADIUS_FACTOR, _border);
			}
			glEnable(GL_STENCIL_TEST);
			glStencilMask(0xFF);
			glStencilFunc(GL_ALWAYS, 1, 0xFF);
			glStencilOp(GL_KEEP, GL_KEEP, GL_REPLACE);
			glColorMask(GL_FALSE, GL_FALSE, GL_FALSE, GL_FALSE);
			[self drawVertices:maskCount];

			/* Pass 2: glass, liquid rectangles, separators and overlays, all masked. */
			int vertexCount = 0;
			for (int t = 0; t < slots; t++) {
				int slot = [self boardSlotForIndex:t];
				CGRect flask = frames[t];
				flask.origin.y -= _lift[slot];
				/* Segment height always comes from the full flask, even for the
				   shortened reserve body. */
				CGFloat segmentH = (flask.size.height - FL_FLASK_HEADROOM) / FL_CAP;
				if (slot == FL_RESERVE) {
					flask = [self reserveBodyFrameForFlask:flask
												capacity:board.cap[FL_RESERVE]];
					if (CGRectIsEmpty(flask)) continue;
				}
				BOOL isBlinking = (slot == blink.tube && blinkOn);
				CGFloat y = CGRectGetMaxY(flask);

				vertexCount = fl_append_rect(_vertices, vertexCount, flask, _glass);
				uint8_t colors[FL_CAP];
				CGFloat scales[FL_CAP];
				int count = board.count[slot];
				for (int i = 0; i < FL_CAP; i++) {
					colors[i] = i < count ? board.color[slot][i] : 0;
					scales[i] = 1.0;
				}
				if (anim.active && slot == anim.src) {
					int added = 0;
					for (int i = count; i < FL_CAP && added < anim.amount; i++, added++) {
						colors[i] = (uint8_t)pourColor;
						scales[i] = 1.0 - progress;
					}
					count += added;
				} else if (anim.active && slot == anim.dst) {
					for (int i = count - anim.amount; i < count; i++) {
						if (i >= 0) scales[i] = progress;
					}
				}
				for (int i = 0; i < count; i++) {
					CGFloat h = segmentH * scales[i];
					CGRect segment = CGRectMake(flask.origin.x, y - h, flask.size.width, h);
					FLGLColor liquid = (colors[i] >= 1 && colors[i] <= _paletteCount)
						? _palette[colors[i]] : _palette[0];
					vertexCount = fl_append_rect(_vertices, vertexCount, segment, liquid);
					y -= h;
				}

				CGRect gloss = CGRectMake(flask.origin.x + flask.size.width * 0.08,
										  flask.origin.y, flask.size.width * 0.10,
										  flask.size.height);
				vertexCount = fl_append_rect(_vertices, vertexCount, gloss, _gloss);

				if (isBlinking) {
					FLGLColor tint = _blinkColor;
					tint.a = FL_BLINK_TINT_ALPHA;
					vertexCount = fl_append_rect(_vertices, vertexCount, flask, tint);
				}
			}
			glColorMask(GL_TRUE, GL_TRUE, GL_TRUE, GL_TRUE);
			glStencilFunc(GL_EQUAL, 1, 0xFF);
			glStencilOp(GL_KEEP, GL_KEEP, GL_KEEP);
			[self drawVertices:vertexCount];
			glDisable(GL_STENCIL_TEST);

			/* Pass 3: strokes, outside the mask so they stay crisp. */
			int strokeCount = 0;
			for (int t = 0; t < slots; t++) {
				int slot = [self boardSlotForIndex:t];
				CGRect flask = frames[t];
				flask.origin.y -= _lift[slot];
				if (slot == FL_RESERVE) {
					flask = [self reserveBodyFrameForFlask:flask
												capacity:board.cap[FL_RESERVE]];
					if (CGRectIsEmpty(flask)) continue;
				}
				CGFloat radius = flask.size.width * FL_CORNER_RADIUS_FACTOR;
				if (slot == blink.tube && blinkOn) {
					CGRect outer = CGRectInset(flask, -FL_BLINK_OUTLINE_WIDTH, -FL_BLINK_OUTLINE_WIDTH);
					strokeCount = fl_append_ring(_vertices, strokeCount, outer, flask,
						outer.size.width * FL_CORNER_RADIUS_FACTOR, radius, _blinkColor);
				} else if (slot == selected || _lift[slot] > 0.1) {
					CGRect outer = CGRectInset(flask, -FL_SELECT_OUTLINE_WIDTH, -FL_SELECT_OUTLINE_WIDTH);
					strokeCount = fl_append_ring(_vertices, strokeCount, outer, flask,
						outer.size.width * FL_CORNER_RADIUS_FACTOR, radius, _selection);
				}
				CGRect inner = CGRectInset(flask, FL_BORDER_WIDTH, FL_BORDER_WIDTH);
				strokeCount = fl_append_ring(_vertices, strokeCount, flask, inner,
					radius, inner.size.width * FL_CORNER_RADIUS_FACTOR, _border);
				/* Open top: gray instead of the black body stroke. */
				strokeCount = fl_append_rect(_vertices, strokeCount,
					CGRectMake(flask.origin.x, flask.origin.y, flask.size.width,
							   FL_BORDER_WIDTH), _topLine);
			}
			[self drawVertices:strokeCount];

			if (board.cap[FL_RESERVE] < FL_CAP && game.flaskCount < slots) {
				CGRect plus = [self reservePlusFrameForFlask:frames[game.flaskCount]
												  capacity:board.cap[FL_RESERVE]];
				if (!CGRectEqualToRect(plus, CGRectZero)) {
					FLTexVertex *v = _texVertices;
					v[0] = (FLTexVertex){ (GLfloat)CGRectGetMinX(plus), (GLfloat)CGRectGetMinY(plus), 0, 0 };
					v[1] = (FLTexVertex){ (GLfloat)CGRectGetMaxX(plus), (GLfloat)CGRectGetMinY(plus), 1, 0 };
					v[2] = (FLTexVertex){ (GLfloat)CGRectGetMaxX(plus), (GLfloat)CGRectGetMaxY(plus), 1, 1 };
					v[3] = v[0];
					v[4] = v[2];
					v[5] = (FLTexVertex){ (GLfloat)CGRectGetMinX(plus), (GLfloat)CGRectGetMaxY(plus), 0, 1 };
					glUseProgram(_textureProgram);
					glUniformMatrix4fv(_texProjectionSlot, 1, GL_FALSE, _projection);
					glUniform4f(_texTintSlot, _buyTint.r, _buyTint.g, _buyTint.b, _buyTint.a);
					glActiveTexture(GL_TEXTURE0);
					glBindTexture(GL_TEXTURE_2D, _plusTexture);
					glUniform1i(_texSamplerSlot, 0);
					glBindBuffer(GL_ARRAY_BUFFER, _textureBuffer);
					glBufferData(GL_ARRAY_BUFFER, sizeof(_texVertices), _texVertices, GL_DYNAMIC_DRAW);
					glEnableVertexAttribArray(_texPositionSlot);
					glVertexAttribPointer(_texPositionSlot, 2, GL_FLOAT, GL_FALSE,
										  sizeof(FLTexVertex), (void *)offsetof(FLTexVertex, x));
					glEnableVertexAttribArray(_texCoordSlot);
					glVertexAttribPointer(_texCoordSlot, 2, GL_FLOAT, GL_FALSE,
										  sizeof(FLTexVertex), (void *)offsetof(FLTexVertex, u));
					glDrawArrays(GL_TRIANGLES, 0, 6);
				}
			}
		}
	}
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event
{
	UITouch *touch = touches.anyObject;
	if (!touch || !self.game) return;
	CGPoint point = [touch locationInView:self];
	CGRect frames[FL_SLOTS];
	int slots = [self visibleSlots];
	if (fl_board_layout(slots, self.bounds, frames) != slots) return;
	if (self.game.board.cap[FL_RESERVE] < FL_CAP) {
		CGRect plus = [self reservePlusFrameForFlask:frames[self.game.flaskCount]
										  capacity:self.game.board.cap[FL_RESERVE]];
		plus = CGRectInset(plus, -FL_HIT_SLOP_PT / 2, -FL_HIT_SLOP_PT / 2);
		if (CGRectContainsPoint(plus, point)) {
			[self.game enqueue:FL_EVENT_RESERVE];
			[[NSNotificationCenter defaultCenter] postNotificationName:FLBoardViewInputNotification object:self];
			return;
		}
	}
	for (int i = 0; i < slots; i++) {
		if (CGRectContainsPoint(CGRectInset(frames[i], -FL_HIT_SLOP_PT, -FL_HIT_SLOP_PT), point)) {
			[self.game enqueue:[self boardSlotForIndex:i]];
			[[NSNotificationCenter defaultCenter] postNotificationName:FLBoardViewInputNotification object:self];
			return;
		}
	}
}

@end
