#import <UIKit/UIKit.h>

extern NSString *const FLThemeDidChangeNotification;

@interface FLPalette : NSObject
+ (BOOL)isDark;
+ (BOOL)isIOS7;
+ (void)applyTheme;
+ (void)refreshStatusBar:(UIViewController *)controller;
+ (UIColor *)background;
+ (UIColor *)navBarColor;
+ (UIColor *)barLine;
+ (UIColor *)controlColor;
+ (UIColor *)controlDivider;
+ (UIColor *)textColor;
+ (UIColor *)glass;
+ (UIColor *)glassOutline;
+ (UIColor *)border;
+ (UIColor *)topLine;
+ (UIColor *)separator;
+ (UIColor *)selection;
+ (UIColor *)selectionDark;
+ (UIColor *)blink;
+ (UIColor *)dim;
+ (UIColor *)gloss;
+ (UIColor *)blinkTint;
+ (UIColor *)colorForIndex:(int)index;
+ (UIColor *)colorFromRGB:(uint32_t)rgb alpha:(CGFloat)alpha;
+ (UIColor *)systemBlue;
+ (UIImage *)loadImageNamed:(NSString *)name;
+ (UIImage *)iconNamed:(NSString *)name;
@end
