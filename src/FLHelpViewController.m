#import "FLHelpViewController.h"
#import "FLStrings.h"
#import "FLPalette.h"
#import "FLConfig.h"

@interface FLHelpViewController ()
@property (nonatomic, strong) UITextView *textView;
@end

@implementation FLHelpViewController

- (void)viewDidLoad
{
	[super viewDidLoad];
	self.appBar.title = [FLStrings string:FLStrHelpTitle];
	[self installBackButton];

	self.textView = [[UITextView alloc] initWithFrame:[self contentFrame]];
	self.textView.backgroundColor = [UIColor clearColor];
	self.textView.text = [FLStrings string:FLStrHelpBody];
	self.textView.font = [UIFont systemFontOfSize:FL_FONT_BODY];
	self.textView.editable = NO;
	self.textView.scrollEnabled = YES;
	if ([self.textView respondsToSelector:@selector(setTextContainerInset:)]) {
		self.textView.textContainerInset = UIEdgeInsetsMake(FL_POPUP_PADDING, FL_POPUP_PADDING - 5, FL_POPUP_PADDING, FL_POPUP_PADDING - 5);
	} else {
		self.textView.contentInset = UIEdgeInsetsMake(FL_POPUP_PADDING / 2, FL_POPUP_PADDING / 2, FL_POPUP_PADDING / 2, FL_POPUP_PADDING / 2);
	}
	[self.view insertSubview:self.textView belowSubview:self.appBar];
}

- (void)viewWillAppear:(BOOL)animated
{
	[super viewWillAppear:animated];
	self.textView.textColor = [FLPalette textColor];
	[self reloadBarTheme];
}

- (void)viewDidLayoutSubviews
{
	[super viewDidLayoutSubviews];
	self.textView.frame = [self contentFrame];
}

@end
