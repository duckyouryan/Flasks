#import "FLSave.h"
#import "FLConfig.h"
#include <string.h>

int fl_bitset_test(const uint8_t *bytes, size_t length, int bitIndex)
{
	if (!bytes || bitIndex < 0) return 0;
	size_t byteIndex = (size_t)bitIndex / 8;
	if (byteIndex >= length) return 0;
	return (bytes[byteIndex] >> (bitIndex % 8)) & 1;
}

void fl_bitset_set(uint8_t *bytes, size_t length, int bitIndex)
{
	if (!bytes || bitIndex < 0) return;
	size_t byteIndex = (size_t)bitIndex / 8;
	if (byteIndex >= length) return;
	bytes[byteIndex] |= (uint8_t)(1u << (bitIndex % 8));
}

NSString *const FLDifficultyDidChangeNotification = @"FLDifficultyDidChangeNotification";
NSString *const FLProgressDidResetNotification = @"FLProgressDidResetNotification";

@implementation FLSave

+ (NSString *)defaultPath
{
	NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
	NSString *dir = paths.firstObject ?: NSTemporaryDirectory();
	return [dir stringByAppendingPathComponent:@"save.plist"];
}

+ (instancetype)load
{
	return [self loadFromPath:[self defaultPath]];
}

+ (instancetype)loadFromPath:(NSString *)path
{
	FLSave *save = [[FLSave alloc] initWithPath:path];
	NSDictionary *disk = [NSDictionary dictionaryWithContentsOfFile:path];
	save->_storage = disk ? [disk mutableCopy] : [NSMutableDictionary dictionary];
	if (!save->_storage[@"version"]) save->_storage[@"version"] = @1;
	if (![save->_storage[@"completed"] isKindOfClass:[NSData class]]) {
		save->_storage[@"completed"] = [NSData data];
	}
	if (![save->_storage[@"language"] isKindOfClass:[NSNumber class]]) {
		save->_storage[@"language"] = @0;
	}
	if (![save->_storage[@"theme"] isKindOfClass:[NSNumber class]]) {
		save->_storage[@"theme"] = @FL_THEME_DARK;
	}
	if (![save->_storage[@"animationSpeed"] isKindOfClass:[NSNumber class]]) {
		save->_storage[@"animationSpeed"] = @FL_SPEED_STANDARD;
	}
	if (![save->_storage[@"godMode"] isKindOfClass:[NSNumber class]]) {
		save->_storage[@"godMode"] = @NO;
	}
	if (![save->_storage[@"difficultyLevel"] isKindOfClass:[NSNumber class]]) {
		save->_storage[@"difficultyLevel"] = @FL_DIFFICULTY_LEVEL_DEFAULT;
	}
	if (![save->_storage[@"levelCounters"] isKindOfClass:[NSArray class]]) {
		NSMutableArray *counters = [NSMutableArray array];
		for (int i = 0; i <= 10; i++) [counters addObject:@0ULL];
		save->_storage[@"levelCounters"] = counters;
	}
	if (![save->_storage[@"tutorialCompleted"] isKindOfClass:[NSNumber class]]) {
		save->_storage[@"tutorialCompleted"] = @0ULL;
	}
	return save;
}

- (instancetype)initWithPath:(NSString *)path
{
	self = [super init];
	if (self) {
		_path = [path copy];
		_storage = [NSMutableDictionary dictionary];
	}
	return self;
}

- (BOOL)completed:(int)level
{
	if (level < 1) return NO;
	NSData *bits = self.storage[@"completed"];
	return fl_bitset_test(bits.bytes, bits.length, level - 1) != 0;
}

- (int)firstUncompletedLevelUpTo:(int)count
{
	if (count < 1) return 1;
	NSData *bits = self.storage[@"completed"];
	for (int level = 1; level <= count; level++) {
		if (!fl_bitset_test(bits.bytes, bits.length, level - 1)) return level;
	}
	return count;
}

- (void)setCompleted:(int)level
{
	if (level < 1) return;
	NSData *bits = self.storage[@"completed"];
	NSUInteger needed = (NSUInteger)(level - 1) / 8 + 1;
	NSMutableData *grown = [NSMutableData dataWithLength:MAX(bits.length, needed)];
	if (bits.length) memcpy(grown.mutableBytes, bits.bytes, bits.length);
	fl_bitset_set(grown.mutableBytes, grown.length, level - 1);
	self.storage[@"completed"] = [grown copy];
}

- (void)resetProgress
{
	self.storage[@"completed"] = [NSData data];
	[self.storage removeObjectForKey:@"levelState"];
	NSMutableArray *counters = [NSMutableArray array];
	for (int i = 0; i <= 10; i++) [counters addObject:@0ULL];
	self.storage[@"levelCounters"] = counters;
	self.storage[@"tutorialCompleted"] = @0ULL;
	[self.storage removeObjectForKey:@"currentLevelInfo"];
}

- (NSDictionary *)stateForLevel:(int)level
{
	if (level < 1) return nil;
	NSDictionary *states = self.storage[@"levelState"];
	if (![states isKindOfClass:[NSDictionary class]]) return nil;
	NSDictionary *state = states[[NSString stringWithFormat:@"%d", level]];
	return [state isKindOfClass:[NSDictionary class]] ? state : nil;
}

- (void)setState:(NSDictionary *)state forLevel:(int)level
{
	if (level < 1 || !state) return;
	NSMutableDictionary *states = [self.storage[@"levelState"] mutableCopy] ?: [NSMutableDictionary dictionary];
	states[[NSString stringWithFormat:@"%d", level]] = state;
	self.storage[@"levelState"] = [states copy];
}

- (void)clearStateForLevel:(int)level
{
	if (level < 1) return;
	NSMutableDictionary *states = [self.storage[@"levelState"] mutableCopy];
	if (!states) return;
	[states removeObjectForKey:[NSString stringWithFormat:@"%d", level]];
	if (states.count) self.storage[@"levelState"] = [states copy];
	else [self.storage removeObjectForKey:@"levelState"];
}

- (NSDictionary *)stateForKey:(NSString *)key
{
	if (!key) return nil;
	NSDictionary *states = self.storage[@"levelState"];
	if (![states isKindOfClass:[NSDictionary class]]) return nil;
	NSDictionary *state = states[key];
	return [state isKindOfClass:[NSDictionary class]] ? state : nil;
}

- (void)setState:(NSDictionary *)state forKey:(NSString *)key
{
	if (!state || !key) return;
	NSMutableDictionary *states = [self.storage[@"levelState"] mutableCopy] ?: [NSMutableDictionary dictionary];
	states[key] = state;
	self.storage[@"levelState"] = [states copy];
}

- (void)clearStateForKey:(NSString *)key
{
	if (!key) return;
	NSMutableDictionary *states = [self.storage[@"levelState"] mutableCopy];
	if (!states) return;
	[states removeObjectForKey:key];
	if (states.count) self.storage[@"levelState"] = [states copy];
	else [self.storage removeObjectForKey:@"levelState"];
}

- (NSDictionary *)currentLevelInfo
{
	NSDictionary *info = self.storage[@"currentLevelInfo"];
	return [info isKindOfClass:[NSDictionary class]] ? info : nil;
}

- (void)setCurrentLevelInfo:(NSDictionary *)info
{
	if (info) self.storage[@"currentLevelInfo"] = info;
	else [self.storage removeObjectForKey:@"currentLevelInfo"];
}

- (uint64_t)seedCounterForDifficulty:(int)difficulty
{
	if (difficulty < 1 || difficulty > 10) return 0;
	NSArray *counters = self.storage[@"levelCounters"];
	if (![counters isKindOfClass:[NSArray class]] || counters.count <= (NSUInteger)difficulty) return 0;
	return [counters[difficulty] unsignedLongLongValue];
}

- (uint64_t)incrementSeedCounterForDifficulty:(int)difficulty
{
	if (difficulty < 1 || difficulty > 10) return 0;
	NSMutableArray *counters = [self.storage[@"levelCounters"] mutableCopy] ?: [NSMutableArray array];
	while (counters.count <= (NSUInteger)10) [counters addObject:@0ULL];
	uint64_t next = [counters[difficulty] unsignedLongLongValue] + 1;
	counters[difficulty] = @(next);
	self.storage[@"levelCounters"] = [counters copy];
	return next;
}

- (BOOL)tutorialCompleted:(int)level
{
	if (level < 1 || level > 10) return NO;
	uint64_t mask = [self.storage[@"tutorialCompleted"] unsignedLongLongValue];
	return (mask & (1ULL << (level - 1))) != 0;
}

- (void)setTutorialCompleted:(int)level
{
	if (level < 1 || level > 10) return;
	uint64_t mask = [self.storage[@"tutorialCompleted"] unsignedLongLongValue];
	mask |= 1ULL << (level - 1);
	self.storage[@"tutorialCompleted"] = @(mask);
}

- (BOOL)allTutorialCompleted
{
	for (int level = 1; level <= 10; level++) {
		if (![self tutorialCompleted:level]) return NO;
	}
	return YES;
}

- (int)language
{
	return [self.storage[@"language"] intValue];
}

- (void)setLanguage:(int)language
{
	self.storage[@"language"] = @(language);
}

- (int)theme
{
	int value = [self.storage[@"theme"] intValue];
	return (value == FL_THEME_LIGHT) ? FL_THEME_LIGHT : FL_THEME_DARK;
}

- (void)setTheme:(int)theme
{
	self.storage[@"theme"] = @(theme == FL_THEME_LIGHT ? FL_THEME_LIGHT : FL_THEME_DARK);
}

- (int)animationSpeed
{
	int value = [self.storage[@"animationSpeed"] intValue];
	return (value >= FL_SPEED_VERY_FAST && value <= FL_SPEED_VERY_SLOW)
		? value : FL_SPEED_STANDARD;
}

- (void)setAnimationSpeed:(int)speed
{
	self.storage[@"animationSpeed"] = @(speed);
}

- (BOOL)godMode
{
	return [self.storage[@"godMode"] boolValue];
}

- (void)setGodMode:(BOOL)enabled
{
	self.storage[@"godMode"] = @(enabled);
}

- (int)difficultyLevel
{
	int value = [self.storage[@"difficultyLevel"] intValue];
	return (value >= FL_DIFFICULTY_LEVEL_MIN && value <= FL_DIFFICULTY_LEVEL_MAX)
		? value : FL_DIFFICULTY_LEVEL_DEFAULT;
}

- (void)setDifficultyLevel:(int)level
{
	self.storage[@"difficultyLevel"] = @(level);
}

- (BOOL)save
{
	BOOL ok = [self.storage writeToFile:self.path atomically:YES];
	if (!ok) NSLog(@"FLSave: failed to write %@", self.path);
	return ok;
}

@end
