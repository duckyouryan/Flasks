#import "FLGameViewController.h"
#import "FLGame.h"
#import "FLBoardView.h"
#import "FLStrings.h"
#import "FLSave.h"
#import "FLPalette.h"
#import "FLConfig.h"
#import "FLSolver.h"
#import "FLLevelGenerator.h"
#import "FLSettingsViewController.h"
#import "FLHelpViewController.h"
#import <QuartzCore/QuartzCore.h>
#include <string.h>

@interface FLGameViewController ()
@property (nonatomic) int difficulty;
@property (nonatomic) uint64_t counter;
@property (nonatomic) BOOL tutorial;
@property (nonatomic, copy) NSString *saveKey;
@property (nonatomic, strong) FLGame *game;
@property (nonatomic, strong) FLBoardView *boardView;
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic, strong) UIAlertView *alert;
@property (nonatomic, strong) UIAlertView *thinkingAlert;
@property (nonatomic) BOOL hintBusy;
@property (nonatomic) FLPopupKind shownPopup;
@property (nonatomic) int savedVersion;
@property (nonatomic) BOOL pausedByBackground;
@property (nonatomic) FLBoard lastBoard;
@property (nonatomic) int lastSelected;
@property (nonatomic) int lastBlink;
@property (nonatomic) BOOL lastAnim;
@property (nonatomic) FLPopupKind lastPopup;
@end

@implementation FLGameViewController {
	volatile int _hintCancelled;
}

- (instancetype)initWithDifficulty:(int)difficulty counter:(uint64_t)counter tutorial:(BOOL)tutorial
{
	self = [super init];
	if (self) {
		_difficulty = difficulty;
		_counter = counter;
		_tutorial = tutorial;
		_shownPopup = FLPopupNone;
		if (tutorial) {
			_saveKey = [NSString stringWithFormat:@"tutorial-%d", difficulty];
		} else {
			_saveKey = [NSString stringWithFormat:@"d%d-%llu", difficulty, counter];
		}
	}
	return self;
}

- (void)dealloc
{
	[_link invalidate];
	[[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad
{
	[super viewDidLoad];
	self.appBar.title = @"Flasks";

	BOOL ok = [self setupGame];
	if (!ok) {
		[self showInfoAlert:[FLStrings string:FLStrLoadErrorTitle]
					message:[FLStrings string:FLStrLoadErrorMessage]];
		return;
	}
	[self buildUI];
	[self buildNavBar];
	[self applySettings];

	[[NSNotificationCenter defaultCenter] addObserver:self
											 selector:@selector(kickLink)
												 name:FLBoardViewInputNotification
											   object:self.boardView];
	[[NSNotificationCenter defaultCenter] addObserver:self
											 selector:@selector(applySettings)
												 name:FLThemeDidChangeNotification
											   object:nil];
	[[NSNotificationCenter defaultCenter] addObserver:self
											 selector:@selector(difficultyChanged)
												 name:FLDifficultyDidChangeNotification
											   object:nil];
	[[NSNotificationCenter defaultCenter] addObserver:self
											 selector:@selector(progressReset)
												 name:FLProgressDidResetNotification
											   object:nil];
	[[NSNotificationCenter defaultCenter] addObserver:self
											 selector:@selector(resignActive)
												 name:UIApplicationWillResignActiveNotification
											   object:nil];
	[[NSNotificationCenter defaultCenter] addObserver:self
											 selector:@selector(becomeActive)
												 name:UIApplicationDidBecomeActiveNotification
											   object:nil];

	self.link = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];
	[self.link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
	self.link.paused = YES;
	[self kickLink];
}

- (BOOL)setupGame
{
	uint64_t seed = _tutorial ? fl_level_seed(0, _difficulty)
							 : fl_level_seed(_counter, _difficulty);
	FLBoard board;
	if (!fl_generate_level(seed, _difficulty, &board, NULL)) return NO;
	self.game = [[FLGame alloc] initWithBoard:&board];
	NSDictionary *saved = [[FLStrings save] stateForKey:self.saveKey];
	if (saved) [self.game restoreState:saved];
	self.savedVersion = self.game.stateVersion;

	FLSave *save = [FLStrings save];
	[save setCurrentLevelInfo:@{
		@"tutorial": @(_tutorial),
		@"difficulty": @(_difficulty),
		@"counter": @(_counter),
		@"saveKey": self.saveKey
	}];
	[save save];
	return YES;
}

- (void)buildUI
{
	self.boardView = [[FLBoardView alloc] initWithFrame:[self contentFrame]];
	self.boardView.game = self.game;
	[self.view insertSubview:self.boardView belowSubview:self.appBar];
}

- (void)buildNavBar
{
	self.appBar.leftItems = @[
		[FLIconButton buttonWithIcon:@"gear" target:self action:@selector(openSettings)],
		[FLIconButton buttonWithIcon:@"questionmark.circle" target:self action:@selector(openHelp)]
	];
	self.appBar.rightItems = @[
		[FLIconButton buttonWithIcon:@"arrow.uturn.backward" target:self action:@selector(stepBack)],
		[FLIconButton buttonWithIcon:@"lightbulb.max" target:self action:@selector(showHint)],
		[FLIconButton buttonWithIcon:@"arrow.counterclockwise" target:self action:@selector(resetLevel)]
	];
}

- (void)applySettings
{
	FLSave *save = [FLStrings save];
	double scale = FLAnimationScaleForSpeed([save animationSpeed]);
	self.game.animationScale = scale;
	self.boardView.animationScale = scale;
	self.game.instantRewards = [save godMode];
	[FLPalette applyTheme];
	[self reloadBarTheme];
	[self.boardView reloadTheme];
}

- (void)kickLink { self.link.paused = NO; }

- (BOOL)linkNeeded
{
	FLGame *game = self.game;
	if (!game) return NO;
	return game.anim.active || game.blink.tube >= 0 || game.pendingEventCount > 0
		|| game.popup == FLPopupTimerUndo || game.popup == FLPopupTimerReserve
		|| [self.boardView selectionAnimating];
}

- (void)tick:(CADisplayLink *)link
{
	double now = CACurrentMediaTime();
	[self.game update:now];
	[self.boardView setSelectedSlot:self.game.selected now:now];
	BOOL selecting = [self.boardView updateSelectionAnimation:now];
	if (self.game.popup != self.shownPopup) [self syncAlertForPopup:self.game.popup];
	if (self.game.popup == FLPopupTimerUndo || self.game.popup == FLPopupTimerReserve) {
		NSInteger remaining = (NSInteger)ceil(MAX(0, self.game.popupRemaining));
		self.alert.message = [NSString stringWithFormat:@"%@\n%@",
			(self.game.popup == FLPopupTimerUndo) ? [FLStrings string:FLStrTimerUndoMessage]
												: [FLStrings string:FLStrTimerReserveMessage],
			[NSString stringWithFormat:[FLStrings string:FLStrRemainingFormat], (int)remaining]];
	}
	FLBoard board = self.game.board;
	BOOL changed = memcmp(&board, &_lastBoard, sizeof(FLBoard)) != 0
		|| self.game.selected != self.lastSelected
		|| self.game.blink.tube != self.lastBlink
		|| self.game.anim.active != self.lastAnim
		|| self.game.popup != self.lastPopup;
	if (changed || self.game.anim.active || self.game.blink.tube >= 0 || selecting) {
		[self.boardView setNeedsDisplay];
		_lastBoard = board;
		self.lastSelected = self.game.selected;
		self.lastBlink = self.game.blink.tube;
		self.lastAnim = self.game.anim.active;
		self.lastPopup = self.game.popup;
	}
	if (self.game.stateVersion != self.savedVersion) [self saveState];
	if (![self linkNeeded]) self.link.paused = YES;
}

- (void)saveState
{
	FLSave *save = [FLStrings save];
	if (self.game.popup == FLPopupWin) {
		if (self.tutorial) [save setTutorialCompleted:self.difficulty];
		[save clearStateForKey:self.saveKey];
	} else {
		[save setState:[self.game exportState] forKey:self.saveKey];
	}
	[save save];
	self.savedVersion = self.game.stateVersion;
}

#pragma mark - Alerts

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex
{
	if (alertView.tag == 9001) { _hintCancelled = 1; return; }
	BOOL accepted = buttonIndex != alertView.cancelButtonIndex;
	if (alertView == self.alert) self.alert = nil;
	if (alertView.tag == FLPopupWin) {
		if (accepted) [self nextLevel];
	} else if (alertView.tag == FLPopupDeadEnd) {
		if (accepted) [self resetLevel]; else [self.game cancelPopup];
	} else if (alertView.tag == FLPopupTimerUndo || alertView.tag == FLPopupTimerReserve) {
		[self.game cancelPopup];
	}
	[self kickLink];
}

- (void)showInfoAlert:(NSString *)title message:(NSString *)message
{
	UIAlertView *alert = [[UIAlertView alloc] initWithTitle:title
												   message:message
												  delegate:nil
										 cancelButtonTitle:[FLStrings string:FLStrClose]
										 otherButtonTitles:nil];
	[alert show];
}

- (void)dismissAlert
{
	if (self.alert) {
		[self.alert dismissWithClickedButtonIndex:-1 animated:NO];
		self.alert = nil;
	}
}

- (void)syncAlertForPopup:(FLPopupKind)kind
{
	[self dismissAlert];
	self.shownPopup = kind;
	if (kind == FLPopupNone) return;
	
	
	if (kind == FLPopupWin) {
		NSString *message = [NSString stringWithFormat:[FLStrings string:FLStrWinMessageFormat], self.difficulty];
		self.alert = [[UIAlertView alloc] initWithTitle:[FLStrings string:FLStrWinTitle]
											   message:message
											  delegate:self
									 cancelButtonTitle:[FLStrings string:FLStrClose]
									 otherButtonTitles:[FLStrings string:FLStrNext], nil];
		self.alert.tag = FLPopupWin;
	} else if (kind == FLPopupDeadEnd) {
		NSString *message = self.game.board.cap[FL_RESERVE] < FL_CAP
			? [FLStrings string:FLStrDeadEndMessage] : [FLStrings string:FLStrDeadEndMessageNoReserve];
		self.alert = [[UIAlertView alloc] initWithTitle:[FLStrings string:FLStrDeadEndTitle]
											   message:message
											  delegate:self
									 cancelButtonTitle:[FLStrings string:FLStrClose]
									 otherButtonTitles:[FLStrings string:FLStrRestart], nil];
		self.alert.tag = FLPopupDeadEnd;
	} else {
		BOOL isUndo = kind == FLPopupTimerUndo;
		NSString *title = isUndo ? [FLStrings string:FLStrTimerUndoTitle] : [FLStrings string:FLStrTimerReserveTitle];
		self.alert = [[UIAlertView alloc] initWithTitle:title
											   message:@""
											  delegate:self
									 cancelButtonTitle:[FLStrings string:FLStrClose]
									 otherButtonTitles:nil];
		self.alert.tag = kind;
	}
	
	[self.alert show];
}

#pragma mark - Hint

- (FLBoard)boardByRewinding:(int)steps journal:(NSData *)journal
{
	FLBoard board = self.game.board;
	const FLMove *moves = (const FLMove *)journal.bytes;
	int count = (int)(journal.length / sizeof(FLMove));
	for (int i = count - 1; i >= count - steps && i >= 0; i--) {
		fl_unpour(&board, moves[i].src, moves[i].dst, moves[i].amount);
	}
	return board;
}

- (void)showHint
{
	if (self.hintBusy) return;
	FLSave *save = [FLStrings save];
	if (![save godMode] && self.game.hintCharges <= 0) {
		[self showInfoAlert:[FLStrings string:FLStrHintStubTitle]
					message:[FLStrings string:FLStrHintStubMessage]];
		return;
	}
	self.hintBusy = YES;
	_hintCancelled = 0;
	UIAlertView *thinking = [[UIAlertView alloc] initWithTitle:[FLStrings string:FLStrHintThinking]
													   message:nil
													  delegate:self
											 cancelButtonTitle:[FLStrings string:FLStrClose]
											 otherButtonTitles:nil];
	thinking.tag = 9001;
	self.thinkingAlert = thinking;
	[thinking show];

	NSData *journal = [self.game exportState][@"journal"];
	int moveCount = (int)(journal.length / sizeof(FLMove));
	int depths = MIN(moveCount + 1, FL_HINT_MAX_REWIND);
	FLBoard *boards = (FLBoard *)malloc((size_t)depths * sizeof(FLBoard));
	FLSolveResult *results = (FLSolveResult *)calloc((size_t)depths, sizeof(FLSolveResult));
	for (int d = 0; d < depths; d++) boards[d] = [self boardByRewinding:d journal:journal];

	int budgets[2] = { FL_HINT_FIRST_BUDGET, FL_HINT_SECOND_BUDGET };
	volatile int *cancel = &_hintCancelled;
	NSUInteger cores = [[NSProcessInfo processInfo] activeProcessorCount];
	if (cores < 1) cores = [[NSProcessInfo processInfo] processorCount];
	if (cores < 1) cores = 1;
	dispatch_queue_t queue = dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0);
	for (int phase = 0; phase < 2 && !*cancel; phase++) {
		int budget = budgets[phase];
		dispatch_group_t group = dispatch_group_create();
		dispatch_semaphore_t slots = dispatch_semaphore_create((long)cores);
		for (int d = 0; d < depths && !*cancel; d++) {
			if (results[d].found) continue;
			dispatch_group_async(group, queue, ^{
				dispatch_semaphore_wait(slots, DISPATCH_TIME_FOREVER);
				FLSolveResult local;
				memset(&local, 0, sizeof(local));
				if (!*cancel) fl_solve_board(&boards[d], &local, budget, cancel);
				if (local.found && !*cancel) results[d] = local;
				dispatch_semaphore_signal(slots);
			});
		}
		dispatch_group_wait(group, DISPATCH_TIME_FOREVER);
		BOOL any = NO;
		for (int d = 0; d < depths; d++) if (results[d].found) { any = YES; break; }
		if (any) break;
	}
	dispatch_async(dispatch_get_main_queue(), ^{
		[self.thinkingAlert dismissWithClickedButtonIndex:-1 animated:YES];
		self.thinkingAlert = nil;
		self.hintBusy = NO;
		if (*cancel) { free(boards); free(results); return; }
		int best = -1;
		for (int d = 0; d < depths; d++) if (results[d].found) { best = d; break; }
		if (best < 0) {
			free(boards); free(results);
			[self showInfoAlert:[FLStrings string:FLStrHintStubTitle]
						message:[FLStrings string:FLStrHintNoSolution]];
			return;
		}
		[self.game consumeHintCharge];
		if (best == 0) {
			[self.game executePourFrom:results[0].src dst:results[0].dst now:CACurrentMediaTime()];
			[self kickLink];
		} else {
			NSString *message = [NSString stringWithFormat:[FLStrings string:FLStrHintRewindFormat], best];
			[self showInfoAlert:[FLStrings string:FLStrHintStubTitle] message:message];
		}
		free(boards); free(results);
	});
}

#pragma mark - Actions

- (void)resetLevel
{
	[self dismissAlert];
	[self.game restart];
	[self.boardView setNeedsDisplay];
	[self saveState];
	[self kickLink];
}

- (void)stepBack
{
	[self.game enqueue:FL_EVENT_UNDO];
	[self kickLink];
}

- (void)loadTutorial:(int)level
{
	FLGameViewController *next = [[FLGameViewController alloc] initWithDifficulty:level
																	  counter:0 tutorial:YES];
	[self replaceWithController:next];
}

- (void)loadGeneratedDifficulty:(int)difficulty
{
	FLSave *save = [FLStrings save];
	uint64_t counter = [save incrementSeedCounterForDifficulty:difficulty];
	[save save];
	FLGameViewController *next = [[FLGameViewController alloc] initWithDifficulty:difficulty
																	  counter:counter tutorial:NO];
	[self replaceWithController:next];
}

- (void)replaceWithController:(FLGameViewController *)next
{
	NSMutableArray *stack = [self.navigationController.viewControllers mutableCopy];
	[stack replaceObjectAtIndex:stack.count - 1 withObject:next];
	[self.navigationController setViewControllers:stack animated:NO];
}

- (void)nextLevel
{
	if (self.tutorial && self.difficulty < 10) {
		[self loadTutorial:self.difficulty + 1];
	} else {
		[self loadGeneratedDifficulty:fl_sample_difficulty([[FLStrings save] difficultyLevel])];
	}
}

- (void)difficultyChanged
{
	FLSave *save = [FLStrings save];
	if (![save allTutorialCompleted]) {
		for (int level = 1; level <= 10; level++) {
			if (![save tutorialCompleted:level]) { [self loadTutorial:level]; return; }
		}
	}
	[self loadGeneratedDifficulty:fl_sample_difficulty([save difficultyLevel])];
}

- (void)progressReset
{
	[self loadTutorial:1];
}

- (void)openSettings
{
	[self.navigationController pushViewController:[[FLSettingsViewController alloc] init] animated:YES];
}

- (void)openHelp
{
	[self.navigationController pushViewController:[[FLHelpViewController alloc] init] animated:YES];
}

- (void)viewDidLayoutSubviews
{
	[super viewDidLayoutSubviews];
	self.boardView.frame = [self contentFrame];
	[self.boardView setNeedsDisplay];
}

- (void)viewWillAppear:(BOOL)animated
{
	[super viewWillAppear:animated];
	if (self.game) [self applySettings];
	[self kickLink];
}

- (void)viewWillDisappear:(BOOL)animated
{
	[super viewWillDisappear:animated];
	[self saveState];
}

- (void)resignActive
{
	if (!self.game || self.pausedByBackground) return;
	[self saveState];
	[self.game pause:CACurrentMediaTime()];
	self.pausedByBackground = YES;
}

- (void)becomeActive
{
	if (!self.pausedByBackground) return;
	self.pausedByBackground = NO;
	[self.game resume:CACurrentMediaTime()];
	[self kickLink];
}

@end
