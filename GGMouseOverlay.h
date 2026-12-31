#import <UIKit/UIKit.h>

@interface GGMouseOverlay : NSObject
+ (instancetype)shared;
- (void)show;
- (void)hide;
- (void)toggle;
@property (nonatomic, assign, readonly) BOOL visible;
@end
