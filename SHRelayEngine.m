#import "SH.h"
#import "lightspeed_ios.h"
#import "SHNet.h"

// الدوال معرّفة في rust/src/lib.rs وتُربط من liblightspeed_ios.a (راجع الـ Makefile)
@interface SHRelayEngine ()
@property (nonatomic, assign) BOOL active;
@end

@implementation SHRelayEngine

+ (instancetype)shared {
    static SHRelayEngine *inst = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ inst = [[self alloc] init]; });
    return inst;
}

- (void)install {
    sh_net_install(); // لا يغير شيئاً حتى تتفعل الميزة
}

- (void)setEnabled:(BOOL)on {
    [[SHSettingsManager shared] setVpnEnabled:on];
    if (!on) {
        self.active = NO;
        sh_net_set(NULL, 0);
        lightspeed_stop();
        return;
    }
    // active تصير YES فقط إذا المحرك أرجع نجاحاً فعلياً
    self.active = (lightspeed_start(SH_RELAY_IP) == 0);
    sh_net_set(SH_RELAY_IP, self.active);
}

- (void)setRelayIndex:(NSInteger)idx { /* سيرفر واحد خاص */ }

- (BOOL)isActive {
    return self.active;
}

- (NSString *)currentRelayName {
    return @SH_RELAY_IP;
}

- (int)currentLatencyMs {
    if (!self.active) return -1;
    return lightspeed_current_latency_ms();
}

@end
