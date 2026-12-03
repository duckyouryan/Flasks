#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, FLStringKey) {
	FLStrPlay,
	FLStrSettings,
	FLStrHelp,
	FLStrMenu,
	FLStrLevelFormat,
	FLStrUndo,
	FLStrReserve,
	FLStrBack,
	FLStrContinue,
	FLStrRestart,
	FLStrToList,
	FLStrClose,
	FLStrNext,
	FLStrYes,
	FLStrNo,
	FLStrWinTitle,
	FLStrWinMessageFormat,
	FLStrDeadEndTitle,
	FLStrDeadEndMessage,
	FLStrDeadEndMessageNoReserve,
	FLStrTimerUndoTitle,
	FLStrTimerUndoMessage,
	FLStrTimerReserveTitle,
	FLStrTimerReserveMessage,
	FLStrRemainingFormat,
	FLStrResetTitle,
	FLStrResetMessage,
	FLStrLanguage,
	FLStrLanguageRU,
	FLStrLanguageEN,
	FLStrResetProgress,
	FLStrHelpTitle,
	FLStrHelpBody,
	FLStrLevelSelectTitle,
	FLStrSettingsTitle,
	FLStrLoadErrorTitle,
	FLStrLoadErrorMessage,
	FLStrCompleted,
	FLStrLocked,
	FLStrResetLevel,
	FLStrHint,
	FLStrAddFlask,
	FLStrStepBack,
	FLStrHintStubTitle,
	FLStrHintStubMessage,
	FLStrAnimationSpeed,
	FLStrSpeedVeryFast,
	FLStrSpeedFast,
	FLStrSpeedStandard,
	FLStrSpeedSlow,
	FLStrSpeedVerySlow,
	FLStrGodMode,
	FLStrTheme,
	FLStrThemeDark,
	FLStrThemeLight,
	FLStrHintThinking,
	FLStrHintRewindFormat,
	FLStrHintNoSolution,
	FLStrDifficulty
};

@class FLSave;

@interface FLStrings : NSObject
+ (FLSave *)save;
+ (void)setLanguage:(int)language; /* 0 = RU (default), 1 = EN */
+ (int)language;
+ (NSString *)string:(FLStringKey)key;
@end
