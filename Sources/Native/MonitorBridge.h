#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

NS_ASSUME_NONNULL_BEGIN
BOOL MMCanSetEnabled(void);
CGError MMSetEnabled(CGDirectDisplayID display, BOOL enabled);
CGError MMSetEnabledKeepingModes(CGDirectDisplayID display, BOOL enabled, NSArray<NSNumber *> *others);
BOOL MMExternalPortEmpty(CGDirectDisplayID display);
NSString *MMDisplayName(CGDirectDisplayID display);
NSArray<NSNumber *> *MMAllDisplays(void);
CGSize MMPanelPixelSize(CGDirectDisplayID display);

@interface MMNativeMode : NSObject
@property(nonatomic, readonly) int32_t modeID;
@property(nonatomic, readonly) NSInteger width, height, pixelWidth, pixelHeight;
@property(nonatomic, readonly) double refreshRate;
@end
NSArray<MMNativeMode *> *MMNativeHiDPIModes(CGDirectDisplayID display);
MMNativeMode * _Nullable MMCurrentHiDPIMode(CGDirectDisplayID display);
CGError MMConfigureHiDPIMode(CGDisplayConfigRef config, CGDirectDisplayID display, int32_t modeID);

@interface MMVirtualScreen : NSObject
@property(nonatomic, readonly) CGDirectDisplayID displayID;
+ (BOOL)isSupported;
- (nullable instancetype)initWithPhysicalID:(CGDirectDisplayID)physical
                                    width:(unsigned int)width
                                   height:(unsigned int)height
                                   serial:(unsigned int)serial
                                    sizes:(NSArray<NSDictionary *> *)sizes
                             refreshRates:(NSArray<NSNumber *> *)rates
                            preferredRate:(double)preferredRate;
@end
NS_ASSUME_NONNULL_END

BOOL MMIsVirtualDisplay(CGDirectDisplayID display);

// -1 unknown, 0 open, 1 closed. Read freshly before each built-in operation.
int MMLidState(void);
