#import <Foundation/Foundation.h>

@interface GGMousePrefs : NSObject
+ (instancetype)shared;
- (CGFloat)speed;
- (CGFloat)size;
- (CGFloat)opacity;
@end

@implementation GGMousePrefs
+ (instancetype)shared { static GGMousePrefs *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [GGMousePrefs new]; }); return s; }
- (CGFloat)speed   { return [[NSUserDefaults standardUserDefaults] objectForKey:@"ggm_speed"] ? [[NSUserDefaults standardUserDefaults] floatForKey:@"ggm_speed"] : 1.0; }
- (CGFloat)size    { return [[NSUserDefaults standardUserDefaults] objectForKey:@"ggm_size"] ? [[NSUserDefaults standardUserDefaults] floatForKey:@"ggm_size"] : 28.0; }
- (CGFloat)opacity { return [[NSUserDefaults standardUserDefaults] objectForKey:@"ggm_opacity"] ? [[NSUserDefaults standardUserDefaults] floatForKey:@"ggm_opacity"] : 0.85; }
@end
