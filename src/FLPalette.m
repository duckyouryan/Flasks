#import "FLPalette.h"
#import "FLConfig.h"
#import "FLStrings.h"
#import "FLSave.h"

NSString *const FLThemeDidChangeNotification = @"FLThemeDidChangeNotification";

@implementation FLPalette

+ (UIColor *)colorFromRGB:(uint32_t)rgb alpha:(CGFloat)alpha
{
	return [UIColor colorWithRed:((rgb >> 16) & 0xFF) / 255.0
						   green:((rgb >> 8) & 0xFF) / 255.0
							blue:(rgb & 0xFF) / 255.0
						   alpha:alpha];
}

+ (BOOL)isDark
{
	return [[FLStrings save] theme] == FL_THEME_DARK;
}

+ (UIColor *)themedLight:(uint32_t)light dark:(uint32_t)dark
{
	return [self colorFromRGB:[self isDark] ? dark : light alpha:1.0];
}

+ (BOOL)isIOS7
{
	static BOOL value;
	static dispatch_once_t once;
	dispatch_once(&once, ^{
		value = [[[UIDevice currentDevice] systemVersion] floatValue] >= 7.0f;
	});
	return value;
}

+ (void)refreshStatusBar:(UIViewController *)controller
{
	if ([self isIOS7]) [controller setNeedsStatusBarAppearanceUpdate];
}

+ (void)applyTheme
{
	if (![self isIOS7]) {
		[[UIApplication sharedApplication] setStatusBarStyle:UIStatusBarStyleBlackTranslucent];
	}
}

+ (UIColor *)background
{
	return [self themedLight:FL_BG_RGB dark:FL_DARK_BG_RGB];
}

+ (UIColor *)navBarColor
{
	return [self themedLight:FL_NAV_RGB dark:FL_DARK_NAV_RGB];
}

+ (UIColor *)barLine
{
	return [self themedLight:FL_NAV_LINE_RGB dark:FL_DARK_NAV_LINE_RGB];
}

+ (UIColor *)controlColor
{
	return [self themedLight:FL_CONTROL_RGB dark:FL_DARK_CONTROL_RGB];
}

+ (UIColor *)controlDivider
{
	return [self themedLight:FL_CONTROL_DIVIDER_RGB dark:FL_DARK_CONTROL_DIVIDER_RGB];
}

+ (UIColor *)glass
{
	return [self themedLight:FL_GLASS_RGB dark:FL_DARK_GLASS_RGB];
}

+ (UIColor *)glassOutline { return [self colorFromRGB:FL_GLASS_OUTLINE_RGB alpha:1.0]; }

+ (UIColor *)border
{
	return [self themedLight:FL_BORDER_RGB dark:FL_DARK_BORDER_RGB];
}

+ (UIColor *)topLine
{
	return [self themedLight:FL_TOP_LINE_RGB dark:FL_DARK_TOP_LINE_RGB];
}

+ (UIColor *)separator
{
	return [self colorFromRGB:0x000000 alpha:[self isDark] ? 0.20 : FL_SEPARATOR_ALPHA];
}

+ (UIColor *)selection
{
	return [self isDark] ? [UIColor whiteColor] : [UIColor blackColor];
}

+ (UIColor *)selectionDark
{
	return [self themedLight:FL_SELECT_DARK_RGB dark:FL_DARK_TEXT_RGB];
}

+ (UIColor *)textColor
{
	return [self themedLight:FL_SELECT_DARK_RGB dark:FL_DARK_TEXT_RGB];
}

+ (UIColor *)blink { return [self colorFromRGB:0xE6194B alpha:1.0]; }
+ (UIColor *)dim { return [self colorFromRGB:0x000000 alpha:FL_COMPLETE_DIM_ALPHA]; }
+ (UIColor *)gloss { return [self colorFromRGB:0xFFFFFF alpha:FL_GLOSS_ALPHA]; }
+ (UIColor *)blinkTint { return [self colorFromRGB:0xE6194B alpha:FL_BLINK_TINT_ALPHA]; }

+ (UIColor *)colorForIndex:(int)index
{
	if (index < 1 || index >= (int)FL_PALETTE_COUNT) return [UIColor clearColor];
	return [self colorFromRGB:FL_PALETTE_RGB[index] alpha:1.0];
}

+ (UIColor *)systemBlue
{
	return [self colorFromRGB:FL_SYSTEM_BLUE_RGB alpha:1.0];
}

+ (UIImage *)tintedImage:(UIImage *)image color:(UIColor *)color
{
	if (!image) return nil;
	CGRect rect = CGRectMake(0, 0, image.size.width, image.size.height);
	UIGraphicsBeginImageContextWithOptions(image.size, NO, image.scale);
	[image drawInRect:rect];
	CGContextRef ctx = UIGraphicsGetCurrentContext();
	CGContextSetBlendMode(ctx, kCGBlendModeSourceIn);
	CGContextSetFillColorWithColor(ctx, color.CGColor);
	CGContextFillRect(ctx, rect);
	UIImage *result = UIGraphicsGetImageFromCurrentImageContext();
	UIGraphicsEndImageContext();
	return result;
}

+ (UIImage *)loadImageNamed:(NSString *)name
{
	UIImage *image = [UIImage imageNamed:[name stringByAppendingString:@".png"]];
	if (!image) image = [UIImage imageNamed:name];
	return image;
}

/* Crops fully transparent borders so icons can be aligned by their visible pixels. */
+ (UIImage *)trimmedImage:(UIImage *)image
{
	CGImageRef source = image.CGImage;
	if (!source) return image;
	size_t width = CGImageGetWidth(source);
	size_t height = CGImageGetHeight(source);
	if (width == 0 || height == 0) return image;
	uint8_t *data = calloc(width * height, 4);
	if (!data) return image;
	CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
	CGContextRef ctx = CGBitmapContextCreate(data, width, height, 8, width * 4, space,
											 kCGImageAlphaPremultipliedLast | kCGBitmapByteOrderDefault);
	CGColorSpaceRelease(space);
	if (!ctx) { free(data); return image; }
	CGContextDrawImage(ctx, CGRectMake(0, 0, (CGFloat)width, (CGFloat)height), source);
	CGContextRelease(ctx);
	size_t minX = width, minY = height, maxX = 0, maxY = 0;
	BOOL found = NO;
	for (size_t y = 0; y < height; y++) {
		for (size_t x = 0; x < width; x++) {
			if (data[(y * width + x) * 4 + 3] > 8) {
				if (x < minX) minX = x;
				if (x > maxX) maxX = x;
				if (y < minY) minY = y;
				if (y > maxY) maxY = y;
				found = YES;
			}
		}
	}
	free(data);
	if (!found) return image;
	CGRect crop = CGRectMake((CGFloat)minX, (CGFloat)minY, (CGFloat)(maxX - minX + 1), (CGFloat)(maxY - minY + 1));
	CGImageRef cropped = CGImageCreateWithImageInRect(source, crop);
	if (!cropped) return image;
	UIImage *result = [UIImage imageWithCGImage:cropped scale:image.scale orientation:image.imageOrientation];
	CGImageRelease(cropped);
	return result;
}

+ (UIImage *)iconNamed:(NSString *)name
{
	UIImage *image = [self trimmedImage:[self loadImageNamed:name]];
	return [self tintedImage:image color:[self systemBlue]];
}

@end
