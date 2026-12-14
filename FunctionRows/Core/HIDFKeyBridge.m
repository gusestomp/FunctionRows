#import "HIDFKeyBridge.h"
#import <IOKit/IOKitLib.h>
#import <IOKit/hidsystem/IOHIDLib.h>
#import <IOKit/hidsystem/IOHIDParameter.h>

@implementation HIDFKeyBridge

+ (io_connect_t)openHIDSystemConnect {
    io_registry_entry_t entry =
        IORegistryEntryFromPath(kIOMainPortDefault, "IOService:/IOResources/IOHIDSystem");
    if (!entry) {
        return 0;
    }
    io_connect_t connect = 0;
    kern_return_t kr = IOServiceOpen(entry, mach_task_self(), kIOHIDParamConnectType, &connect);
    IOObjectRelease(entry);
    if (kr != KERN_SUCCESS) {
        return 0;
    }
    return connect;
}

+ (NSInteger)currentFKeyMode {
    io_connect_t connect = [self openHIDSystemConnect];
    if (!connect) {
        return -1;
    }
    CFTypeRef value = NULL;
    kern_return_t kr = IOHIDCopyCFTypeParameter(connect, CFSTR(kIOHIDFKeyModeKey), &value);
    IOServiceClose(connect);
    if (kr != KERN_SUCCESS || value == NULL) {
        return -1;
    }
    NSInteger mode = -1;
    if (CFGetTypeID(value) == CFNumberGetTypeID()) {
        mode = [(__bridge NSNumber *)value integerValue];
    }
    CFRelease(value);
    return mode;
}

+ (BOOL)setFKeyMode:(NSInteger)mode {
    io_connect_t connect = [self openHIDSystemConnect];
    if (!connect) {
        return NO;
    }
    kern_return_t kr = IOHIDSetCFTypeParameter(connect, CFSTR(kIOHIDFKeyModeKey),
                                               (__bridge CFTypeRef) @(mode));
    IOServiceClose(connect);
    return kr == KERN_SUCCESS;
}

@end
