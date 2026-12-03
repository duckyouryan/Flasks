#import "FLStrings.h"
#import "FLSave.h"

@implementation FLStrings

+ (NSDictionary *)table
{
	static NSDictionary *table = nil;
	static dispatch_once_t once;
	dispatch_once(&once, ^{
		NSDictionary *ru = @{
			@(FLStrPlay): @"Играть",
			@(FLStrSettings): @"Настройки",
			@(FLStrHelp): @"Помощь",
			@(FLStrMenu): @"Меню",
			@(FLStrLevelFormat): @"Уровень %d",
			@(FLStrUndo): @"Отмена",
			@(FLStrReserve): @"Резерв",
			@(FLStrBack): @"Назад",
			@(FLStrContinue): @"Продолжить",
			@(FLStrRestart): @"Заново",
			@(FLStrToList): @"К списку",
			@(FLStrClose): @"Закрыть",
			@(FLStrNext): @"Далее",
			@(FLStrYes): @"Да",
			@(FLStrNo): @"Нет",
			@(FLStrWinTitle): @"Победа",
			@(FLStrWinMessageFormat): @"Уровень %d пройден!",
			@(FLStrDeadEndTitle): @"Тупик",
			@(FLStrDeadEndMessage): @"Тупик. Ходов нет. Отмени ход, добавь секцию резерва или начни заново.",
			@(FLStrDeadEndMessageNoReserve): @"Тупик. Ходов нет. Отмени ход или начни заново.",
			@(FLStrTimerUndoTitle): @"Отмена без попыток",
			@(FLStrTimerUndoMessage): @"Подожди, чтобы отменить ход бесплатно.",
			@(FLStrTimerReserveTitle): @"Резервная колба",
			@(FLStrTimerReserveMessage): @"Подожди, чтобы добавить секцию резерва.",
			@(FLStrRemainingFormat): @"Осталось: %d с",
			@(FLStrResetTitle): @"Сбросить прогресс?",
			@(FLStrResetMessage): @"Все пройденные уровни будут сброшены.",
			@(FLStrLanguage): @"Язык",
			@(FLStrLanguageRU): @"Русский",
			@(FLStrLanguageEN): @"English",
			@(FLStrResetProgress): @"Сбросить прогресс",
			@(FLStrHelpTitle): @"Помощь",
			@(FLStrHelpBody): @"Собери по 4 сегмента одного цвета в каждой колбе. Переливай верхние сегменты в колбу с тем же цветом или в пустую. «Шаг назад» отменяет ход, «+ Колба» добавляет резерв, «Сброс» начинает уровень заново.",
			@(FLStrLevelSelectTitle): @"Уровни",
			@(FLStrSettingsTitle): @"Настройки",
			@(FLStrLoadErrorTitle): @"Ошибка",
			@(FLStrLoadErrorMessage): @"Не удалось загрузить уровни.",
			@(FLStrCompleted): @"Пройдено",
			@(FLStrLocked): @"Закрыт",
			@(FLStrResetLevel): @"Сброс",
			@(FLStrHint): @"Подсказка",
			@(FLStrAddFlask): @"+ Колба",
			@(FLStrStepBack): @"Шаг назад",
			@(FLStrHintStubTitle): @"Подсказка",
			@(FLStrHintStubMessage): @"Пока не реализовано.",
			@(FLStrAnimationSpeed): @"Скорость анимаций",
			@(FLStrSpeedVeryFast): @"Очень быстро",
			@(FLStrSpeedFast): @"Быстро",
			@(FLStrSpeedStandard): @"Стандартно",
			@(FLStrSpeedSlow): @"Медленно",
			@(FLStrSpeedVerySlow): @"Очень медленно",
			@(FLStrGodMode): @"Режим бога",
			@(FLStrTheme): @"Тема",
			@(FLStrThemeDark): @"Тёмная",
			@(FLStrThemeLight): @"Светлая",
			@(FLStrHintThinking): @"Думаю…",
			@(FLStrHintRewindFormat): @"Из текущей позиции не выбраться, вернись на %d шагов назад.",
			@(FLStrHintNoSolution): @"Путь к победе не найден.",
			@(FLStrDifficulty): @"Сложность"
		};
		NSDictionary *en = @{
			@(FLStrPlay): @"Play",
			@(FLStrSettings): @"Settings",
			@(FLStrHelp): @"Help",
			@(FLStrMenu): @"Menu",
			@(FLStrLevelFormat): @"Level %d",
			@(FLStrUndo): @"Undo",
			@(FLStrReserve): @"Reserve",
			@(FLStrBack): @"Back",
			@(FLStrContinue): @"Continue",
			@(FLStrRestart): @"Restart",
			@(FLStrToList): @"To list",
			@(FLStrClose): @"Close",
			@(FLStrNext): @"Next",
			@(FLStrYes): @"Yes",
			@(FLStrNo): @"No",
			@(FLStrWinTitle): @"Complete",
			@(FLStrWinMessageFormat): @"Level %d complete!",
			@(FLStrDeadEndTitle): @"Dead end",
			@(FLStrDeadEndMessage): @"Dead end. No moves left. Undo a move, add a reserve section, or restart.",
			@(FLStrDeadEndMessageNoReserve): @"Dead end. No moves left. Undo a move or restart.",
			@(FLStrTimerUndoTitle): @"Undo timer",
			@(FLStrTimerUndoMessage): @"Wait to undo a move for free.",
			@(FLStrTimerReserveTitle): @"Reserve flask",
			@(FLStrTimerReserveMessage): @"Wait to add one reserve section.",
			@(FLStrRemainingFormat): @"Remaining: %d s",
			@(FLStrResetTitle): @"Reset progress?",
			@(FLStrResetMessage): @"All completed levels will be cleared.",
			@(FLStrLanguage): @"Language",
			@(FLStrLanguageRU): @"Русский",
			@(FLStrLanguageEN): @"English",
			@(FLStrResetProgress): @"Reset progress",
			@(FLStrHelpTitle): @"Help",
			@(FLStrHelpBody): @"Collect 4 segments of one colour in each flask. Pour the top run into a flask with the same top colour or into an empty one. Step Back undoes a move, + Flask adds reserve, Reset restarts the level.",
			@(FLStrLevelSelectTitle): @"Levels",
			@(FLStrSettingsTitle): @"Settings",
			@(FLStrLoadErrorTitle): @"Error",
			@(FLStrLoadErrorMessage): @"Failed to load levels.",
			@(FLStrCompleted): @"Completed",
			@(FLStrLocked): @"Locked",
			@(FLStrResetLevel): @"Reset",
			@(FLStrHint): @"Hint",
			@(FLStrAddFlask): @"+ Flask",
			@(FLStrStepBack): @"Step Back",
			@(FLStrHintStubTitle): @"Hint",
			@(FLStrHintStubMessage): @"Not implemented yet.",
			@(FLStrAnimationSpeed): @"Animation speed",
			@(FLStrSpeedVeryFast): @"Very fast",
			@(FLStrSpeedFast): @"Fast",
			@(FLStrSpeedStandard): @"Standard",
			@(FLStrSpeedSlow): @"Slow",
			@(FLStrSpeedVerySlow): @"Very slow",
			@(FLStrGodMode): @"God mode",
			@(FLStrTheme): @"Theme",
			@(FLStrThemeDark): @"Dark",
			@(FLStrThemeLight): @"Light",
			@(FLStrHintThinking): @"Thinking…",
			@(FLStrHintRewindFormat): @"No way out from here, go back %d steps.",
			@(FLStrHintNoSolution): @"No winning path found.",
			@(FLStrDifficulty): @"Difficulty"
		};
		table = @{ @0: ru, @1: en };
	});
	return table;
}

+ (FLSave *)save
{
	static FLSave *save = nil;
	static dispatch_once_t once;
	dispatch_once(&once, ^{
		save = [FLSave load];
	});
	return save;
}

+ (void)setLanguage:(int)language
{
	[[self save] setLanguage:language];
	[[self save] save];
}

+ (int)language
{
	int stored = [[self save] language];
	return (stored == 0 || stored == 1) ? stored : 0;
}

+ (NSString *)string:(FLStringKey)key
{
	NSDictionary *lang = [self table][@([self language])] ?: [self table][@0];
	return lang[@(key)] ?: @"";
}

@end
