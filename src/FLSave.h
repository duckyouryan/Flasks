#ifndef FL_SAVE_H
#define FL_SAVE_H

#import <Foundation/Foundation.h>

extern NSString *const FLDifficultyDidChangeNotification;
extern NSString *const FLProgressDidResetNotification;

#ifdef __cplusplus
extern "C" {
#endif

/* bitIndex is 0-based: level N uses bit N-1. */
int fl_bitset_test(const uint8_t *bytes, size_t length, int bitIndex);
void fl_bitset_set(uint8_t *bytes, size_t length, int bitIndex);

#ifdef __cplusplus
}
#endif

@interface FLSave : NSObject

@property (nonatomic, copy, readonly) NSString *path;
@property (nonatomic, strong, readonly) NSMutableDictionary *storage;

+ (NSString *)defaultPath;
+ (instancetype)load;
+ (instancetype)loadFromPath:(NSString *)path;
- (instancetype)initWithPath:(NSString *)path;

- (BOOL)completed:(int)level;
- (int)firstUncompletedLevelUpTo:(int)count;
- (void)setCompleted:(int)level;
- (void)resetProgress;
- (NSDictionary *)stateForLevel:(int)level;
- (void)setState:(NSDictionary *)state forLevel:(int)level;
- (void)clearStateForLevel:(int)level;
- (int)language;
- (void)setLanguage:(int)language;
- (int)theme;
- (void)setTheme:(int)theme;
- (int)animationSpeed;
- (void)setAnimationSpeed:(int)speed;
- (BOOL)godMode;
- (void)setGodMode:(BOOL)enabled;
- (int)difficultyLevel;
- (void)setDifficultyLevel:(int)level;
- (uint64_t)seedCounterForDifficulty:(int)difficulty;
- (uint64_t)incrementSeedCounterForDifficulty:(int)difficulty;
- (BOOL)tutorialCompleted:(int)level;
- (void)setTutorialCompleted:(int)level;
- (BOOL)allTutorialCompleted;
- (NSDictionary *)stateForKey:(NSString *)key;
- (void)setState:(NSDictionary *)state forKey:(NSString *)key;
- (void)clearStateForKey:(NSString *)key;
- (NSDictionary *)currentLevelInfo;
- (void)setCurrentLevelInfo:(NSDictionary *)info;
- (BOOL)save;

@end

#endif
