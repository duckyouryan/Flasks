#import <UIKit/UIKit.h>

#define FL_APPBAR_CONTENT_HEIGHT 44.0
#define FL_APPBAR_STATUS_HEIGHT 20.0
#define FL_APPBAR_SIDE_PAD 16.0
#define FL_APPBAR_ICON_SIZE 24.0
#define FL_APPBAR_ITEM_GAP 12.0
#define FL_APPBAR_HIT_SLOP 6.0

/* 44x44 tappable icon tinted with the accent colour. */
@interface FLIconButton : UIControl
+ (instancetype)buttonWithIcon:(NSString *)iconName target:(id)target action:(SEL)action;
@end

/* iOS 7 style back button: chevron and text on the left. */
@interface FLBackButton : UIControl
+ (instancetype)buttonWithTarget:(id)target action:(SEL)action;
@end

/* Flat solid app bar. leftItems and rightItems are listed visually left to right. */
@interface FLAppBar : UIView
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSArray *leftItems;
@property (nonatomic, copy) NSArray *rightItems;
@property (nonatomic) CGFloat statusInset;
- (void)reloadTheme;
@end

@interface FLSegmentedControl : UIControl
@property (nonatomic, copy) NSArray *titles;
@property (nonatomic) NSInteger selectedIndex;
- (instancetype)initWithTitles:(NSArray *)titles;
@end

@interface FLToggle : UIControl
@property (nonatomic) BOOL on;
@end

@interface FLButton : UIControl
@property (nonatomic, copy) NSString *title;
@end
