#import <UIKit/UIKit.h>

@interface GGMouseKeys : NSObject
+ (NSArray<NSDictionary *> *)defaultButtons;   // nút rời (F1..F4, Tab, V, Q, Z, G...)
+ (NSArray<NSArray<NSString *> *> *)keyboardLayout;   // bàn phím ảo phía dưới
@end
