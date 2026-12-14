// fkeymode — tiny helper to read or write the live HIDFKeyMode parameter.
//   fkeymode        prints the current mode (0 = media keys, 1 = function keys)
//   fkeymode set N  writes mode N
// Used by e2e-test.sh to observe what FunctionRows does to the keyboard,
// and handy for manual inspection.
#import <Foundation/Foundation.h>
#import <IOKit/hidsystem/IOHIDLib.h>
#import <IOKit/hidsystem/IOHIDParameter.h>
#import <IOKit/IOKitLib.h>

static io_connect_t openConnect(void) {
    io_registry_entry_t entry =
        IORegistryEntryFromPath(kIOMainPortDefault, "IOService:/IOResources/IOHIDSystem");
    if (!entry) return 0;
    io_connect_t connect = 0;
    if (IOServiceOpen(entry, mach_task_self(), kIOHIDParamConnectType, &connect) != KERN_SUCCESS) {
        IOObjectRelease(entry);
        return 0;
    }
    IOObjectRelease(entry);
    return connect;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        io_connect_t connect = openConnect();
        if (!connect) { printf("-1\n"); return 1; }

        if (argc == 3 && strcmp(argv[1], "set") == 0) {
            int mode = atoi(argv[2]);
            kern_return_t kr = IOHIDSetCFTypeParameter(connect, CFSTR(kIOHIDFKeyModeKey),
                                                       (__bridge CFTypeRef)@(mode));
            IOServiceClose(connect);
            return kr == KERN_SUCCESS ? 0 : 1;
        }

        CFTypeRef value = NULL;
        kern_return_t kr = IOHIDCopyCFTypeParameter(connect, CFSTR(kIOHIDFKeyModeKey), &value);
        IOServiceClose(connect);
        if (kr != KERN_SUCCESS || !value) { printf("-1\n"); return 1; }
        printf("%d\n", [(__bridge NSNumber *)value intValue]);
        CFRelease(value);
    }
    return 0;
}
