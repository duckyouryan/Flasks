#import <UIKit/UIKit.h>
#import "FLWidgets.h"

@interface FLBaseViewController : UIViewController
@property (nonatomic, strong, readonly) FLAppBar *appBar;
- (CGRect)contentFrame;
- (void)reloadBarTheme;
- (void)installBackButton;
- (void)popBack;
@end
