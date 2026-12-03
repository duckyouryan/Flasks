#import "FLSettingsViewController.h"
#import "FLStrings.h"
#import "FLSave.h"
#import "FLPalette.h"
#import "FLConfig.h"

@interface FLSettingsViewController () <UIAlertViewDelegate>
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UILabel *themeLabel;
@property (nonatomic, strong) FLSegmentedControl *themeControl;
@property (nonatomic, strong) UILabel *speedLabel;
@property (nonatomic, strong) FLSegmentedControl *speedControl;
@property (nonatomic, strong) FLSegmentedControl *difficultyControl;
@property (nonatomic, strong) UILabel *difficultyLabel;
@property (nonatomic, strong) UILabel *godLabel;
@property (nonatomic, strong) FLToggle *godSwitch;
@property (nonatomic, strong) FLButton *resetButton;
@end

static const CGFloat FLSettingsControlHeight = 36.0;
static const CGFloat FLSettingsRowGap = 20.0;
static const CGFloat FLSettingsMaxWidth = 440.0;
static const CGFloat FLSettingsToggleSize = 32.0;

@implementation FLSettingsViewController

- (NSArray *)speedTitles
{
	return @[ @"×0.25", @"×0.5", @"×1", @"×2", @"×4" ];
}

- (UILabel *)makeLabel:(NSString *)text
{
	UILabel *label = [[UILabel alloc] init];
	label.text = text;
	label.font = [UIFont systemFontOfSize:FL_FONT_BODY];
	label.backgroundColor = [UIColor clearColor];
	[self.scroll addSubview:label];
	return label;
}

- (void)viewDidLoad
{
	[super viewDidLoad];
	self.appBar.title = [FLStrings string:FLStrSettingsTitle];
	[self installBackButton];

	self.scroll = [[UIScrollView alloc] initWithFrame:[self contentFrame]];
	[self.view insertSubview:self.scroll belowSubview:self.appBar];

	self.themeLabel = [self makeLabel:[FLStrings string:FLStrTheme]];
	self.speedLabel = [self makeLabel:[FLStrings string:FLStrAnimationSpeed]];
	self.difficultyLabel = [self makeLabel:[FLStrings string:FLStrDifficulty]];
	self.godLabel = [self makeLabel:[FLStrings string:FLStrGodMode]];

	self.themeControl = [[FLSegmentedControl alloc] initWithTitles:@[
		[FLStrings string:FLStrThemeDark], [FLStrings string:FLStrThemeLight]
	]];
	[self.themeControl addTarget:self action:@selector(themeChanged)
				forControlEvents:UIControlEventValueChanged];
	[self.scroll addSubview:self.themeControl];

	self.speedControl = [[FLSegmentedControl alloc] initWithTitles:[self speedTitles]];
	[self.speedControl addTarget:self action:@selector(speedChanged)
				forControlEvents:UIControlEventValueChanged];
	[self.scroll addSubview:self.speedControl];

	self.difficultyControl = [[FLSegmentedControl alloc] initWithTitles:@[ @"1", @"2", @"3", @"4" ]];
	[self.difficultyControl addTarget:self action:@selector(difficultyChanged)
					 forControlEvents:UIControlEventValueChanged];
	[self.scroll addSubview:self.difficultyControl];

	self.godSwitch = [[FLToggle alloc] initWithFrame:CGRectZero];
	[self.godSwitch addTarget:self action:@selector(godModeChanged:)
			 forControlEvents:UIControlEventValueChanged];
	[self.scroll addSubview:self.godSwitch];

	self.resetButton = [[FLButton alloc] initWithFrame:CGRectZero];
	self.resetButton.title = [FLStrings string:FLStrResetProgress];
	[self.resetButton addTarget:self action:@selector(confirmReset)
			   forControlEvents:UIControlEventTouchUpInside];
	[self.scroll addSubview:self.resetButton];

	[self applyColors];
}

- (void)viewWillAppear:(BOOL)animated
{
	[super viewWillAppear:animated];
	FLSave *save = [FLStrings save];
	self.themeControl.selectedIndex = [save theme] == FL_THEME_DARK ? 0 : 1;
	self.godSwitch.on = [save godMode];
	self.speedControl.selectedIndex = [save animationSpeed];
	self.difficultyControl.selectedIndex = [save difficultyLevel] - 1;
	[self applyColors];
}

- (void)viewDidLayoutSubviews
{
	[super viewDidLayoutSubviews];
	self.scroll.frame = [self contentFrame];
	CGFloat pad = FL_POPUP_PADDING;
	CGFloat available = self.scroll.bounds.size.width;
	CGFloat width = MIN(FLSettingsMaxWidth, available - 2 * pad);
	CGFloat x = floor((available - width) / 2);
	CGFloat y = pad;
	CGFloat controlH = FLSettingsControlHeight;
	CGFloat labelH = ceil(FL_FONT_BODY + 4);

	self.themeLabel.frame = CGRectMake(x, y, width * 0.4, controlH);
	self.themeControl.frame = CGRectMake(x + width * 0.45, y, width * 0.55, controlH);
	y += controlH + FLSettingsRowGap;

	self.speedLabel.frame = CGRectMake(x, y, width, labelH);
	y += labelH + 8;
	self.speedControl.frame = CGRectMake(x, y, width, controlH);
	y += controlH + FLSettingsRowGap;

	self.difficultyLabel.frame = CGRectMake(x, y, width * 0.4, controlH);
	self.difficultyControl.frame = CGRectMake(x + width * 0.45, y, width * 0.55, controlH);
	y += controlH + FLSettingsRowGap;

	self.godLabel.frame = CGRectMake(x, y, width * 0.6, controlH);
	self.godSwitch.frame = CGRectMake(x + width - FLSettingsToggleSize,
									  y + floor((controlH - FLSettingsToggleSize) / 2),
									  FLSettingsToggleSize, FLSettingsToggleSize);
	y += controlH + FLSettingsRowGap;

	self.resetButton.frame = CGRectMake(x, y, width, FL_BUTTON_HEIGHT);
	self.scroll.contentSize = CGSizeMake(available, y + FL_BUTTON_HEIGHT + pad);
}

- (void)applyColors
{
	self.scroll.backgroundColor = [UIColor clearColor];
	for (UILabel *label in @[self.themeLabel, self.speedLabel, self.difficultyLabel, self.godLabel]) {
		label.textColor = [FLPalette textColor];
	}
	[self.themeControl setNeedsDisplay];
	[self.speedControl setNeedsDisplay];
	[self.difficultyControl setNeedsDisplay];
	[self.godSwitch setNeedsDisplay];
	[self.resetButton setNeedsDisplay];
	[self reloadBarTheme];
}

- (void)themeChanged
{
	FLSave *save = [FLStrings save];
	[save setTheme:self.themeControl.selectedIndex == 0 ? FL_THEME_DARK : FL_THEME_LIGHT];
	[save save];
	[FLPalette applyTheme];
	[self applyColors];
	[[NSNotificationCenter defaultCenter] postNotificationName:FLThemeDidChangeNotification object:nil];
}

- (void)difficultyChanged
{
	FLSave *save = [FLStrings save];
	[save setDifficultyLevel:(int)self.difficultyControl.selectedIndex + 1];
	[save save];
	[[NSNotificationCenter defaultCenter] postNotificationName:FLDifficultyDidChangeNotification object:nil];
}

- (void)godModeChanged:(FLToggle *)toggle
{
	FLSave *save = [FLStrings save];
	[save setGodMode:toggle.on];
	[save save];
}

- (void)speedChanged
{
	FLSave *save = [FLStrings save];
	[save setAnimationSpeed:(int)self.speedControl.selectedIndex];
	[save save];
}

#pragma mark - Reset

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex
{
	if (buttonIndex == alertView.cancelButtonIndex) return;
	FLSave *save = [FLStrings save];
	[save resetProgress];
	[save save];
	[[NSNotificationCenter defaultCenter] postNotificationName:FLProgressDidResetNotification object:nil];
}

- (void)confirmReset
{
	UIAlertView *alert = [[UIAlertView alloc] initWithTitle:[FLStrings string:FLStrResetTitle]
													message:[FLStrings string:FLStrResetMessage]
												   delegate:self
										  cancelButtonTitle:[FLStrings string:FLStrNo]
										  otherButtonTitles:[FLStrings string:FLStrYes], nil];
	[alert show];
}

@end
