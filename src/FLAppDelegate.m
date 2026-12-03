#import "FLAppDelegate.h"
#import "FLGameViewController.h"
#import "FLStrings.h"
#import "FLSave.h"
#import "FLPalette.h"
#import "FLLevelGenerator.h"

#pragma clang diagnostic ignored "-Wdeprecated-declarations"

@implementation FLAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions
{
	[FLPalette applyTheme];
	self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
	self.window.backgroundColor = [FLPalette background];

	FLSave *save = [FLStrings save];
	FLGameViewController *game = nil;
	NSDictionary *info = [save currentLevelInfo];
	if (info) {
		game = [[FLGameViewController alloc] initWithDifficulty:[info[@"difficulty"] intValue]
														counter:[info[@"counter"] unsignedLongLongValue]
													  tutorial:[info[@"tutorial"] boolValue]];
	} else if (![save allTutorialCompleted]) {
		int level = 1;
		for (int i = 1; i <= 10; i++) {
			if (![save tutorialCompleted:i]) { level = i; break; }
		}
		game = [[FLGameViewController alloc] initWithDifficulty:level counter:0 tutorial:YES];
	} else {
		int difficulty = fl_sample_difficulty([save difficultyLevel]);
		uint64_t counter = [save incrementSeedCounterForDifficulty:difficulty];
		[save save];
		game = [[FLGameViewController alloc] initWithDifficulty:difficulty
														counter:counter tutorial:NO];
	}

	UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:game];
	nav.navigationBarHidden = YES;
	nav.wantsFullScreenLayout = YES;
	self.window.rootViewController = nav;
	[self.window makeKeyAndVisible];
	return YES;
}

- (UIInterfaceOrientationMask)application:(UIApplication *)application supportedInterfaceOrientationsForWindow:(UIWindow *)window
{
	return UIInterfaceOrientationMaskAll;
}

@end
