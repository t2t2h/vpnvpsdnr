#import "SH.h"

__attribute__((constructor)) static void SHInit(void) {
    NSLog(@"[SayyidHusseinMenu] Loaded ✅ © Sayyid Hussein");

    [SHRoomBoost install];   // نركّب الربط مبكراً قبل دخول الغرفة
    [[SHRelayEngine shared] install];

    // مهم: areaCode لازم ينضبط قبل أول استدعاء لـsharedEngineWithConfig:delegate:،
    // وهذا ممكن يصير بسرعة جداً بعد إقلاع التطبيق، فنطبقه فوراً هنا، مو بالتأخير أدناه.
    [SHRoomBoost setAreaCode:[[SHSettingsManager shared] areaCode]];

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
        [[SHSettingsManager shared] load];
        [[SHRelayEngine shared] setEnabled:[[SHSettingsManager shared] vpnEnabled]];
        [SHRoomBoost setVolume:[[SHSettingsManager shared] volume]];
        [SHRoomBoost setMs0:[[SHSettingsManager shared] ms0]];
        [SHRoomBoost setEnabled:[[SHSettingsManager shared] audioEnabled]];
        [SHRoomBoost setUltraLowLatencyLevel:[[SHSettingsManager shared] ultraLowLatencyLevel]];
        [SHRoomBoost setRestrictSession:[[SHSettingsManager shared] restrictSession]];
        [[SHMenuManager shared] showFloatingButton];
    });
}
