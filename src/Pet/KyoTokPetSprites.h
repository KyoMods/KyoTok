#import <UIKit/UIKit.h>

#define KYOTOK_PET_GRID 16
#define KYOTOK_FRAME_COUNT 8
#define KYOTOK_PET_TICK_INTERVAL 0.125

typedef NS_ENUM(NSInteger, KyoTokPetState) {
    KyoTokPetStateIdle = 0,
    KyoTokPetStateWalk,
    KyoTokPetStateHappy,
    KyoTokPetStateSleep,
    KyoTokPetStateDrag,
};

FOUNDATION_EXTERN NSArray<UIImage *> *KyoTokFramesForPet(NSString *petID);
FOUNDATION_EXTERN UIImage *KyoTokHeartImage(void);
FOUNDATION_EXTERN UIImage *KyoTokSparkleImage(void);
FOUNDATION_EXTERN UIImage *KyoTokZzzImage(void);
