#import <UIKit/UIKit.h>
#import "FLBaseViewController.h"

@interface FLGameViewController : FLBaseViewController <UIAlertViewDelegate>
- (instancetype)initWithDifficulty:(int)difficulty counter:(uint64_t)counter tutorial:(BOOL)tutorial;
@end
