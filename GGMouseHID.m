#import "GGMouseHID.h"
#import "GGMouseOverlay.h"
#import <IOKit/hid/IOHIDEventSystemClient.h>
#import <IOKit/hid/IOHIDEventTypes.h>
#import <objc/runtime.h>

extern void IOHIDEventSystemClientScheduleWithRunLoop(IOHIDEventSystemClientRef client, CFRunLoopRef rl, CFStringRef mode);
extern void *IOHIDEventSystemClientCreate(CFAllocatorRef alloc);
extern void IOHIDEventSystemClientSetMatching(IOHIDEventSystemClientRef client, CFDictionaryRef matching);
extern void IOHIDEventSystemClientRegisterEventCallback(IOHIDEventSystemClientRef client, void (*callback)(void *, void *, IOHIDEventRef, void *), void *target, void *refcon);
extern double IOHIDEventGetFloatValue(IOHIDEventRef event, IOHIDEventField field);
extern CFIndex IOHIDEventGetIntegerValue(IOHIDEventRef event, IOHIDEventField field);
extern IOHIDEventType IOHIDEventGetType(IOHIDEventRef event);

#ifndef kHIDPage_GenericDesktop
#define kHIDPage_GenericDesktop 0x01
#endif
#ifndef kHIDUsage_GD_Keyboard
#define kHIDUsage_GD_Keyboard 0x06
#endif
#ifndef kHIDUsage_GD_Mouse
#define kHIDUsage_GD_Mouse 0x02
#endif

static IOHIDEventSystemClientRef gClient = NULL;

static void hidCallback(void *target, void *refcon, IOHIDEventRef event, void *sender) {
    if (!event) return;
    IOHIDEventType type = IOHIDEventGetType(event);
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
