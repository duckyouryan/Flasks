#import "FLBaseViewController.h"
#import "FLPalette.h"

#pragma clang diagnostic ignored "-Wdeprecated-declarations"

@implementation FLBaseViewController

- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskAll; }
- (BOOL)shouldAutorotate { return YES; }
- (BOOL)prefersStatusBarHidden { return NO; }

- (UIStatusBarStyle)preferredStatusBarStyle
{
	return [FLPalette isDark] ? UIStatusBarStyleLightContent : UIStatusBarStyleDefault;
}

- (void)viewDidLoad
{
	[super viewDidLoad];
	self.wantsFullScreenLayout = YES;
	self.view.backgroundColor = [FLPalette background];
	_appBar = [[FLAppBar alloc] initWithFrame:CGRectZero];
	[self.view addSubview:_appBar];
}

- (CGFloat)barHeight
{
	return FL_APPBAR_STATUS_HEIGHT + FL_APPBAR_CONTENT_HEIGHT;
}

- (CGRect)contentFrame
{
	CGRect bounds = self.view.bounds;
	CGFloat bar = [self barHeight];
	return CGRectMake(0, bar, bounds.size.width, MAX(0, bounds.size.height - bar));
}

- (void)viewDidLayoutSubviews
{
	[super viewDidLayoutSubviews];
	_appBar.statusInset = FL_APPBAR_STATUS_HEIGHT;
	_appBar.frame = CGRectMake(0, 0, self.view.bounds.size.width, [self barHeight]);
	[self.view bringSubviewToFront:_appBar];
}

- (void)reloadBarTheme
{
	self.view.backgroundColor = [FLPalette background];
	[_appBar reloadTheme];
	[FLPalette refreshStatusBar:self];
}

- (void)installBackButton
{
	_appBar.leftItems = @[ [FLBackButton buttonWithTarget:self action:@selector(popBack)] ];
}

- (void)popBack
{
	[self.navigationController popViewControllerAnimated:YES];
}

@end
