#import "SH.h"

@implementation SHSettingsManager

+ (instancetype)shared {
    static SHSettingsManager *inst = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ inst = [[self alloc] init]; });
    return inst;
}

- (void)load {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    if ([d objectForKey:@"sh_audioEnabled"] == nil) {
        [d setBool:NO forKey:@"sh_audioEnabled"];
    }
    if ([d objectForKey:@"sh_volume"] == nil) {
        [d setFloat:1.0f forKey:@"sh_volume"];
    }
    if ([d objectForKey:@"sh_ringSize"] == nil) {
        [d setInteger:20 forKey:@"sh_ringSize"];
    }
    if ([d objectForKey:@"sh_ms0"] == nil) {
        [d setBool:NO forKey:@"sh_ms0"];
    }
    if ([d objectForKey:@"sh_vpn_enabled"] == nil) {
        [d setBool:NO forKey:@"sh_vpn_enabled"];
    }
    if ([d objectForKey:@"sh_relay_index"] == nil) {
        [d setInteger:0 forKey:@"sh_relay_index"];
    }
    [d synchronize];
}

- (void)save {
    [[NSUserDefaults standardUserDefaults] synchronize];
}

- (BOOL)audioEnabled { return [[NSUserDefaults standardUserDefaults] boolForKey:@"sh_audioEnabled"]; }
- (void)setAudioEnabled:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"sh_audioEnabled"]; [self save]; }
- (BOOL)ms0 { return [[NSUserDefaults standardUserDefaults] boolForKey:@"sh_ms0"]; }
- (void)setMs0:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"sh_ms0"]; [self save]; }
- (BOOL)ultraLowLatencyLevel { return [[NSUserDefaults standardUserDefaults] boolForKey:@"sh_ull_level"]; }
- (void)setUltraLowLatencyLevel:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"sh_ull_level"]; [self save]; }
- (BOOL)restrictSession { return [[NSUserDefaults standardUserDefaults] boolForKey:@"sh_restrict_session"]; }
- (void)setRestrictSession:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"sh_restrict_session"]; [self save]; }
- (NSInteger)areaCode { return [[NSUserDefaults standardUserDefaults] integerForKey:@"sh_area_code"]; } // 0=Global 1=EUR 2=AS
- (void)setAreaCode:(NSInteger)v { [[NSUserDefaults standardUserDefaults] setInteger:v forKey:@"sh_area_code"]; [self save]; }
- (float)volume { return [[NSUserDefaults standardUserDefaults] floatForKey:@"sh_volume"]; }
- (void)setVolume:(float)v { [[NSUserDefaults standardUserDefaults] setFloat:v forKey:@"sh_volume"]; [self save]; }
- (int)ringSize { return (int)[[NSUserDefaults standardUserDefaults] integerForKey:@"sh_ringSize"]; }
- (void)setRingSize:(int)v { [[NSUserDefaults standardUserDefaults] setInteger:v forKey:@"sh_ringSize"]; [self save]; }
- (BOOL)vpnEnabled { return [[NSUserDefaults standardUserDefaults] boolForKey:@"sh_vpn_enabled"]; }
- (void)setVpnEnabled:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"sh_vpn_enabled"]; [self save]; }
- (NSInteger)relayIndex { return [[NSUserDefaults standardUserDefaults] integerForKey:@"sh_relay_index"]; }
- (void)setRelayIndex:(NSInteger)v { [[NSUserDefaults standardUserDefaults] setInteger:v forKey:@"sh_relay_index"]; [self save]; }

@end
