#import <Foundation/Foundation.h>

// Đọc cài đặt; bạn có thể mở rộng thành PreferenceBundle.
@interface GGMousePrefs : NSObject
+ (instancetype)shared;
- (CGFloat)speed;
- (CGFloat)size;
- (CGFloat)opacity;
@end

@implementation GGMousePrefs
+ (instancetype)shared { static GGMousePrefs *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [GGMousePrefs new]; }); return s; }
- (CGFloat)speed   { return [[NSUserDefaults standardUserDefaults] floatForKey:@"ggm_speed"] ?: 1.0; }
- (CGFloat)size    { return [[NSUserDefaults standardUserDefaults] floatForKey:@"ggm_size"]  ?: 28.0; }
- (CGFloat)opacity { return [[NSUserDefaults standardUserDefaults] floatForKey:@"ggm_opacity"] ?: 0.85; }
@end
