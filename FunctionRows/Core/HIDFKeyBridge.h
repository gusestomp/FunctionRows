#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Thin Objective-C wrapper around the IOKit HID system parameter that backs
/// System Settings → Keyboard → "Use F1, F2, etc. keys as standard function keys".
/// The IOHID* C API is not exposed to Swift, hence this shim.
@interface HIDFKeyBridge : NSObject

/// Reads the live HIDFKeyMode parameter.
/// Returns 0 (media keys) or 1 (standard function keys), or -1 on failure.
+ (NSInteger)currentFKeyMode;

/// Writes the live HIDFKeyMode parameter. Takes effect immediately.
/// Returns YES on success.
+ (BOOL)setFKeyMode:(NSInteger)mode;

@end

NS_ASSUME_NONNULL_END
