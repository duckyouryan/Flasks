#import "FLWidgets.h"
#import "FLPalette.h"
#import "FLStrings.h"

#pragma clang diagnostic ignored "-Wdeprecated-declarations"

static void fl_fill_rounded(CGRect rect, CGFloat radius, UIColor *color)
{
	[color setFill];
	if (radius <= 0) UIRectFill(rect);
	else [[UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:radius] fill];
}

/* Vertical offset, from the top of the line box, of the middle of a capital letter.
   Measured from real rendered pixels so it does not depend on font metrics. */
static CGFloat fl_cap_center(UIFont *font)
{
	static NSMutableDictionary *cache;
	if (!cache) cache = [NSMutableDictionary dictionary];
	NSString *key = [NSString stringWithFormat:@"%@/%.2f", font.fontName, font.pointSize];
	NSNumber *cached = cache[key];
	if (cached) return (CGFloat)[cached doubleValue];

	CGFloat scale = [UIScreen mainScreen].scale;
	size_t width = (size_t)ceil(font.pointSize * 2 * scale);
	size_t height = (size_t)ceil((font.lineHeight + 4) * scale);
	CGFloat center = font.ascender - font.capHeight / 2;
	uint8_t *data = calloc(width * height, 1);
	if (data) {
		CGColorSpaceRef space = CGColorSpaceCreateDeviceGray();
		CGContextRef ctx = CGBitmapContextCreate(data, width, height, 8, width, space, kCGImageAlphaNone);
		CGColorSpaceRelease(space);
		if (ctx) {
			CGContextTranslateCTM(ctx, 0, (CGFloat)height);
			CGContextScaleCTM(ctx, scale, -scale);
			CGContextSetGrayFillColor(ctx, 1.0, 1.0);
			UIGraphicsPushContext(ctx);
			[@"H" drawAtPoint:CGPointZero withFont:font];
			UIGraphicsPopContext();
			CGContextRelease(ctx);
			size_t minY = height, maxY = 0;
			for (size_t y = 0; y < height; y++) {
				for (size_t x = 0; x < width; x++) {
					if (data[y * width + x] > 127) {
						if (y < minY) minY = y;
						if (y > maxY) maxY = y;
						break;
					}
				}
			}
			if (minY <= maxY) center = ((CGFloat)(minY + maxY + 1) / 2) / scale;
		}
		free(data);
	}
	cache[key] = @(center);
	return center;
}

/* Top of the line box that puts the middle of a capital letter on `midY`. */
static CGFloat fl_text_top(UIFont *font, CGFloat midY)
{
	return round(midY - fl_cap_center(font));
}

static void fl_draw_centered(NSString *text, UIFont *font, CGRect rect, UIColor *color)
{
	CGRect line = CGRectMake(rect.origin.x, fl_text_top(font, CGRectGetMidY(rect)),
							 rect.size.width, ceil(font.lineHeight));
	[color set];
	[text drawInRect:line withFont:font lineBreakMode:NSLineBreakByTruncatingTail
		   alignment:NSTextAlignmentCenter];
}

#pragma mark - FLIconButton

@implementation FLIconButton {
	UIImageView *_imageView;
}

- (instancetype)initWithFrame:(CGRect)frame
{
	self = [super initWithFrame:frame];
	if (self) {
		_imageView = [[UIImageView alloc] init];
		[self addSubview:_imageView];
	}
	return self;
}

+ (instancetype)buttonWithIcon:(NSString *)iconName target:(id)target action:(SEL)action
{
	FLIconButton *button = [[FLIconButton alloc] initWithFrame:
		CGRectMake(0, 0, FL_APPBAR_ICON_SIZE, FL_APPBAR_ICON_SIZE)];
	UIImage *image = [FLPalette iconNamed:iconName];
	CGFloat screenScale = [UIScreen mainScreen].scale;
	CGFloat w = image.size.width;
	CGFloat h = image.size.height;
	CGFloat box = MAX(FL_APPBAR_ICON_SIZE, MAX(ceil(w), ceil(h)));
	button.frame = CGRectMake(0, 0, box, box);
	button->_imageView.frame = CGRectMake(round((box - w) / 2 * screenScale) / screenScale,
										  round((box - h) / 2 * screenScale) / screenScale, w, h);
	button->_imageView.image = image;
	button.accessibilityLabel = iconName;
	[button addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
	return button;
}

- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event
{
	return CGRectContainsPoint(CGRectInset(self.bounds, -FL_APPBAR_HIT_SLOP, -FL_APPBAR_HIT_SLOP), point);
}

- (void)setHighlighted:(BOOL)highlighted
{
	[super setHighlighted:highlighted];
	self.alpha = highlighted ? 0.4 : 1.0;
}

@end

#pragma mark - FLBackButton

@implementation FLBackButton {
	NSString *_title;
}

static const CGFloat FLBackFontSize = 17.0;
static const CGFloat FLBackStroke = 2.0;
static const CGFloat FLBackGap = 6.0;

static CGFloat FLBackChevronHeight(void)
{
	return round([UIFont systemFontOfSize:FLBackFontSize].capHeight) + 1.0;
}

static CGFloat FLBackChevronWidth(void)
{
	return round(FLBackChevronHeight() * 0.55);
}

+ (instancetype)buttonWithTarget:(id)target action:(SEL)action
{
	NSString *title = [FLStrings string:FLStrBack];
	CGSize text = [title sizeWithFont:[UIFont systemFontOfSize:FLBackFontSize]];
	CGFloat width = FLBackStroke + FLBackChevronWidth() + FLBackGap + ceil(text.width);
	FLBackButton *button = [[FLBackButton alloc] initWithFrame:
		CGRectMake(0, 0, width, FL_APPBAR_ICON_SIZE)];
	button->_title = title;
	button.backgroundColor = [UIColor clearColor];
	button.accessibilityLabel = title;
	[button addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
	return button;
}

- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event
{
	return CGRectContainsPoint(CGRectInset(self.bounds, -FL_APPBAR_HIT_SLOP, -FL_APPBAR_HIT_SLOP), point);
}

- (void)setHighlighted:(BOOL)highlighted
{
	[super setHighlighted:highlighted];
	self.alpha = highlighted ? 0.4 : 1.0;
}

- (void)drawRect:(CGRect)rect
{
	UIColor *accent = [FLPalette systemBlue];
	CGContextRef ctx = UIGraphicsGetCurrentContext();
	CGFloat midY = self.bounds.size.height / 2;
	CGFloat half = FLBackChevronHeight() / 2;
	CGFloat left = FLBackStroke / 2;
	CGContextSetStrokeColorWithColor(ctx, accent.CGColor);
	CGContextSetLineWidth(ctx, FLBackStroke);
	CGContextSetLineCap(ctx, kCGLineCapRound);
	CGContextSetLineJoin(ctx, kCGLineJoinRound);
	CGContextMoveToPoint(ctx, left + FLBackChevronWidth(), midY - half);
	CGContextAddLineToPoint(ctx, left, midY);
	CGContextAddLineToPoint(ctx, left + FLBackChevronWidth(), midY + half);
	CGContextStrokePath(ctx);
	CGFloat textX = FLBackStroke + FLBackChevronWidth() + FLBackGap;
	fl_draw_centered(_title, [UIFont systemFontOfSize:FLBackFontSize],
					 CGRectMake(textX, 0, self.bounds.size.width - textX, self.bounds.size.height), accent);
}

@end

#pragma mark - FLAppBar

@implementation FLAppBar {
	UILabel *_titleLabel;
	UIView *_line;
	NSArray *_leftItems;
	NSArray *_rightItems;
}

@synthesize leftItems = _leftItems;
@synthesize rightItems = _rightItems;

- (instancetype)initWithFrame:(CGRect)frame
{
	self = [super initWithFrame:frame];
	if (self) {
		_titleLabel = [[UILabel alloc] init];
		_titleLabel.textAlignment = NSTextAlignmentCenter;
		_titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
		_titleLabel.font = [UIFont boldSystemFontOfSize:17.0];
		_titleLabel.backgroundColor = [UIColor clearColor];
		[self addSubview:_titleLabel];
		_line = [[UIView alloc] init];
		[self addSubview:_line];
		[self reloadTheme];
	}
	return self;
}

- (NSString *)title { return _titleLabel.text; }

- (void)setTitle:(NSString *)title
{
	_titleLabel.text = title;
}

- (void)reloadTheme
{
	self.backgroundColor = [FLPalette navBarColor];
	_titleLabel.textColor = [FLPalette textColor];
	_line.backgroundColor = [FLPalette barLine];
	for (UIView *item in _leftItems) [item setNeedsDisplay];
}

- (void)setLeftItems:(NSArray *)items
{
	for (UIView *old in _leftItems) [old removeFromSuperview];
	_leftItems = [items copy];
	for (UIView *item in _leftItems) [self addSubview:item];
	[self setNeedsLayout];
}

- (void)setRightItems:(NSArray *)items
{
	for (UIView *old in _rightItems) [old removeFromSuperview];
	_rightItems = [items copy];
	for (UIView *item in _rightItems) [self addSubview:item];
	[self setNeedsLayout];
}

- (void)setStatusInset:(CGFloat)statusInset
{
	if (_statusInset == statusInset) return;
	_statusInset = statusInset;
	[self setNeedsLayout];
}

- (void)layoutSubviews
{
	[super layoutSubviews];
	CGFloat width = self.bounds.size.width;
	CGFloat top = self.statusInset;
	CGFloat bar = FL_APPBAR_CONTENT_HEIGHT;

	CGFloat leftEnd = FL_APPBAR_SIDE_PAD;
	for (UIView *item in _leftItems) {
		CGSize size = item.frame.size;
		item.frame = CGRectMake(leftEnd, top + floor((bar - size.height) / 2), size.width, size.height);
		leftEnd += size.width + FL_APPBAR_ITEM_GAP;
	}
	CGFloat rightStart = width - FL_APPBAR_SIDE_PAD;
	for (UIView *item in [_rightItems reverseObjectEnumerator]) {
		CGSize size = item.frame.size;
		rightStart -= size.width;
		item.frame = CGRectMake(rightStart, top + floor((bar - size.height) / 2), size.width, size.height);
		rightStart -= FL_APPBAR_ITEM_GAP;
	}
	CGFloat inset = MAX(leftEnd, width - rightStart);
	CGFloat available = MAX(0, width - 2 * inset);
	UIFont *font = _titleLabel.font;
	_titleLabel.frame = CGRectMake(floor((width - available) / 2), fl_text_top(font, top + bar / 2),
								   available, ceil(font.lineHeight));
	CGFloat lineHeight = 1.0 / [UIScreen mainScreen].scale;
	_line.frame = CGRectMake(0, self.bounds.size.height - lineHeight, width, lineHeight);
}

@end

#pragma mark - FLSegmentedControl

@implementation FLSegmentedControl

- (instancetype)initWithTitles:(NSArray *)titles
{
	self = [super initWithFrame:CGRectZero];
	if (self) {
		_titles = [titles copy];
		self.backgroundColor = [UIColor clearColor];
		self.opaque = NO;
	}
	return self;
}

- (void)setSelectedIndex:(NSInteger)selectedIndex
{
	if (_selectedIndex == selectedIndex) return;
	_selectedIndex = selectedIndex;
	[self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect
{
	NSInteger count = (NSInteger)self.titles.count;
	if (count == 0) return;
	CGRect bounds = self.bounds;
	CGFloat segment = bounds.size.width / count;
	fl_fill_rounded(bounds, 0, [FLPalette controlColor]);

	CGRect selected = CGRectInset(CGRectMake(self.selectedIndex * segment, 0, segment, bounds.size.height), 2, 2);
	fl_fill_rounded(selected, 0, [FLPalette systemBlue]);

	[[FLPalette controlDivider] setFill];
	for (NSInteger i = 1; i < count; i++) {
		if (i == self.selectedIndex || i - 1 == self.selectedIndex) continue;
		CGFloat x = floor(i * segment);
		CGFloat lineHeight = floor(bounds.size.height * 0.75);
		UIRectFill(CGRectMake(x, floor((bounds.size.height - lineHeight) / 2), 1, lineHeight));
	}

	UIFont *font = [UIFont systemFontOfSize:15.0];
	for (NSInteger i = 0; i < count; i++) {
		UIColor *color = i == self.selectedIndex ? [UIColor whiteColor] : [FLPalette textColor];
		fl_draw_centered(self.titles[(NSUInteger)i], font,
						 CGRectMake(i * segment + 4, 0, segment - 8, bounds.size.height), color);
	}
}

- (void)endTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event
{
	[super endTrackingWithTouch:touch withEvent:event];
	NSInteger count = (NSInteger)self.titles.count;
	if (!touch || count == 0) return;
	CGPoint point = [touch locationInView:self];
	if (!CGRectContainsPoint(self.bounds, point)) return;
	NSInteger index = (NSInteger)(point.x / (self.bounds.size.width / count));
	index = MAX(0, MIN(count - 1, index));
	if (index == self.selectedIndex) return;
	self.selectedIndex = index;
	[self sendActionsForControlEvents:UIControlEventValueChanged];
}

@end

#pragma mark - FLToggle

@implementation FLToggle

- (instancetype)initWithFrame:(CGRect)frame
{
	self = [super initWithFrame:frame];
	if (self) {
		self.backgroundColor = [UIColor clearColor];
		self.opaque = NO;
		[self addTarget:self action:@selector(flip) forControlEvents:UIControlEventTouchUpInside];
	}
	return self;
}

- (void)setOn:(BOOL)on
{
	if (_on == on) return;
	_on = on;
	[self setNeedsDisplay];
}

- (void)flip
{
	self.on = !self.on;
	[self sendActionsForControlEvents:UIControlEventValueChanged];
}

- (void)drawRect:(CGRect)rect
{
	fl_fill_rounded(self.bounds, 0, [FLPalette controlColor]);
	if (self.on) fl_fill_rounded(CGRectInset(self.bounds, 4, 4), 0, [FLPalette systemBlue]);
}

@end

#pragma mark - FLButton

@implementation FLButton {
	NSString *_title;
}

- (instancetype)initWithFrame:(CGRect)frame
{
	self = [super initWithFrame:frame];
	if (self) {
		self.backgroundColor = [UIColor clearColor];
		self.opaque = NO;
	}
	return self;
}

- (NSString *)title { return _title; }

- (void)setTitle:(NSString *)title
{
	_title = [title copy];
	[self setNeedsDisplay];
}

- (void)setHighlighted:(BOOL)highlighted
{
	[super setHighlighted:highlighted];
	[self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect
{
	fl_fill_rounded(self.bounds, 0, self.highlighted ? [FLPalette controlDivider] : [FLPalette controlColor]);
	if (_title.length) {
		fl_draw_centered(_title, [UIFont systemFontOfSize:17.0],
						 CGRectInset(self.bounds, 8, 0), [FLPalette systemBlue]);
	}
}

@end
