#import <UIKit/UIKit.h>

@interface GGMouseOverlay : NSObject
+ (instancetype)shared;
- (void)show;
- (void)hide;
- (void)toggle;
@property (nonatomic, assign, readonly) BOOL visible;

- (void)handlePhysicalKeyCode:(uint32_t)usage;
- (void)handlePhysicalMouseDeltaX:(double)dx deltaY:(double)dy;
- (void)handlePhysicalMouseButton:(uint32_t)button down:(BOOL)down;
@end
