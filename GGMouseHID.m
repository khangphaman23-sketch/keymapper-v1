#import "GGMouseHID.h"
#import "GGMouseOverlay.h"
#import <CoreFoundation/CoreFoundation.h>
#import <objc/runtime.h>

// --- Khai báo IOHID private thủ công (không dùng header private) ---
typedef void *IOHIDEventRef;
typedef void *IOHIDEventSystemClientRef;

extern IOHIDEventSystemClientRef IOHIDEventSystemClientCreate(CFAllocatorRef allocator);
extern void IOHIDEventSystemClientSetMatching(IOHIDEventSystemClientRef client, CFDictionaryRef matching);
extern void IOHIDEventSystemClientScheduleWithRunLoop(IOHIDEventSystemClientRef client, CFRunLoopRef runLoop, CFStringRef runLoopMode);
extern void IOHIDEventSystemClientRegisterEventCallback(IOHIDEventSystemClientRef client, void (*callback)(void *, void *, IOHIDEventRef, void *), void *target, void *refcon);

extern int IOHIDEventGetType(IOHIDEventRef event);
extern CFIndex IOHIDEventGetIntegerValue(IOHIDEventRef event, uint32_t field);
extern double IOHIDEventGetFloatValue(IOHIDEventRef event, uint32_t field);

// Giá trị hằng cho IOHIDEvent
#define kIOHIDEventTypeKeyboard    1
#define kIOHIDEventTypeDigitizer   11

#define kIOHIDEventFieldKeyboardUsage   0x10000
#define kIOHIDEventFieldKeyboardDown    0x10001
#define kIOHIDEventFieldDigitizerX      0x80000
#define kIOHIDEventFieldDigitizerY      0x80001

// Hằng HID usage
#define kHIDPage_GenericDesktop 0x01
#define kHIDUsage_GD_Keyboard   0x06
#define kHIDUsage_GD_Mouse      0x02

static IOHIDEventSystemClientRef gClient = NULL;

static void hidCallback(void *target, void *refcon, IOHIDEventRef event, void *sender) {
    if (!event) return;
    int type = IOHIDEventGetType(event);
    if (type == kIOHIDEventTypeKeyboard) {
        CFIndex usage = IOHIDEventGetIntegerValue(event, kIOHIDEventFieldKeyboardUsage);
        CFIndex down  = IOHIDEventGetIntegerValue(event, kIOHIDEventFieldKeyboardDown);
        if (down) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [[GGMouseOverlay shared] handlePhysicalKeyCode:(uint32_t)usage];
            });
        }
    } else if (type == kIOHIDEventTypeDigitizer) {
        double dx = IOHIDEventGetFloatValue(event, kIOHIDEventFieldDigitizerX);
        double dy = IOHIDEventGetFloatValue(event, kIOHIDEventFieldDigitizerY);
        if (dx != 0 || dy != 0) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [[GGMouseOverlay shared] handlePhysicalMouseDeltaX:dx deltaY:dy];
            });
        }
    }
}

@implementation GGMouseHID

+ (instancetype)shared {
    static GGMouseHID *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [GGMouseHID new]; });
    return s;
}

- (void)startMonitoring {
    if (gClient) return;
    gClient = IOHIDEventSystemClientCreate(kCFAllocatorDefault);
    if (!gClient) return;

    // Matching cho bàn phím Bluetooth
    NSDictionary *kbMatch = @{
        @"PrimaryUsagePage": @(kHIDPage_GenericDesktop),
        @"PrimaryUsage": @(kHIDUsage_GD_Keyboard)
    };
    IOHIDEventSystemClientSetMatching(gClient, (__bridge CFDictionaryRef)kbMatch);
    IOHIDEventSystemClientRegisterEventCallback(gClient, hidCallback, NULL, NULL);
    IOHIDEventSystemClientScheduleWithRunLoop(gClient, CFRunLoopGetMain(), kCFRunLoopDefaultMode);
}

- (void)stopMonitoring {
    if (gClient) {
        CFRelease(gClient);
        gClient = NULL;
    }
}

@end
