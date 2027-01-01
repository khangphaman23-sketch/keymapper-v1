#import <Foundation/Foundation.h>

@interface GGMouseHID : NSObject
+ (instancetype)shared;
- (void)startMonitoring;
- (void)stopMonitoring;
@end
