#import "SH.h"
#import "SHNet.h"

// النافذة تمرر اللمس للتطبيق إلا على الزر والقائمة
@interface SHPassWindow : UIWindow
@end
@implementation SHPassWindow
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    if (hit == self || hit == self.rootViewController.view) return nil;
    return hit;
}
@end

@interface SHMenuManager ()
@property (nonatomic, strong) UIWindow *floatingWindow;
@property (nonatomic, strong) UIButton *floatingButton;
@property (nonatomic, strong) UIView *menuPanel;
@property (nonatomic, strong) UISlider *volumeSlider;
@property (nonatomic, strong) UISwitch *audioSwitch;
@property (nonatomic, strong) UISwitch *ms0Switch;
@property (nonatomic, strong) UISwitch *latencyLevelSwitch;
@property (nonatomic, strong) UISwitch *restrictSessionSwitch;
@property (nonatomic, strong) UILabel *engineLabel;
@property (nonatomic, strong) UIButton *areaCodeButton;
@property (nonatomic, strong) UILabel *latencyLabel;
@property (nonatomic, strong) UISwitch *vpnSwitch;
@property (nonatomic, strong) UIButton *relayButton;
@property (nonatomic, strong) UILabel *vpnStatusLabel;
@property (nonatomic, strong) NSTimer *statusTimer;
@end

@implementation SHMenuManager

+ (instancetype)shared {
    static SHMenuManager *inst = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ inst = [[self alloc] init]; });
    return inst;
}

- (void)showFloatingButton {
    UIWindowScene *activeScene = nil;
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]] &&
            scene.activationState == UISceneActivationStateForegroundActive) {
            activeScene = (UIWindowScene *)scene;
            break;
        }
    }

    self.floatingWindow = [[SHPassWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    if (activeScene) {
        self.floatingWindow.windowScene = activeScene;
    } else if ([UIApplication sharedApplication].connectedScenes.count > 0) {
        // المشهد لم يصبح نشطاً بعد، نعيد المحاولة
        self.floatingWindow = nil;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 2),
                       dispatch_get_main_queue(), ^{ [self showFloatingButton]; });
        return;
    }
    self.floatingWindow.windowLevel = UIWindowLevelAlert + 10000;
    self.floatingWindow.backgroundColor = [UIColor clearColor];

    UIViewController *vc = [[UIViewController alloc] init];
    vc.view.backgroundColor = [UIColor clearColor];
    self.floatingWindow.rootViewController = vc;

    self.floatingButton = [UIButton buttonWithType:UIButtonTypeCustom];
    self.floatingButton.frame = CGRectMake(20, 100, 56, 56);
    self.floatingButton.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.95];
    self.floatingButton.layer.cornerRadius = 28;
    self.floatingButton.layer.borderWidth = 1;
    self.floatingButton.layer.borderColor = [UIColor colorWithRed:0.79 green:0.66 blue:0.42 alpha:1.0].CGColor;
    [self.floatingButton setTitle:@"SH" forState:UIControlStateNormal];
    [self.floatingButton setTitleColor:[UIColor colorWithRed:0.79 green:0.66 blue:0.42 alpha:1.0] forState:UIControlStateNormal];
    [self.floatingButton addTarget:self action:@selector(toggleMenu) forControlEvents:UIControlEventTouchUpInside];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
    [self.floatingButton addGestureRecognizer:pan];

    [vc.view addSubview:self.floatingButton];
    self.floatingWindow.hidden = NO;
}

- (void)handlePan:(UIPanGestureRecognizer *)pan {
    CGPoint translation = [pan translationInView:pan.view.superview];
    pan.view.center = CGPointMake(pan.view.center.x + translation.x, pan.view.center.y + translation.y);
    [pan setTranslation:CGPointZero inView:pan.view.superview];
}

- (void)toggleMenu {
    if (self.menuPanel) {
        [self.menuPanel removeFromSuperview];
        self.menuPanel = nil;
        [self.statusTimer invalidate];
        self.statusTimer = nil;
        return;
    }
    [self buildMenuPanel];
}

- (void)buildMenuPanel {
    CGFloat w = 300, h = 560;
    CGRect screen = [UIScreen mainScreen].bounds;
    self.menuPanel = [[UIView alloc] initWithFrame:CGRectMake((screen.size.width-w)/2,
                                                             (screen.size.height-h)/2, w, h)];
    self.menuPanel.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.96];
    self.menuPanel.layer.cornerRadius = 20;
    self.menuPanel.layer.borderWidth = 1;
    self.menuPanel.layer.borderColor = [UIColor colorWithRed:0.79 green:0.66 blue:0.42 alpha:0.4].CGColor;

    // إمكانية تحريك اللوحة
    UIPanGestureRecognizer *panelPan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePanelPan:)];
    [self.menuPanel addGestureRecognizer:panelPan];

    // العنوان
    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(20, 15, 220, 30)];
    title.text = @"Sayyid Hussein";
    title.textColor = [UIColor colorWithRed:0.79 green:0.66 blue:0.42 alpha:1.0];
    title.font = [UIFont boldSystemFontOfSize:18];
    [self.menuPanel addSubview:title];

    // زر الإغلاق X
    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    closeBtn.frame = CGRectMake(w-45, 12, 32, 32);
    [closeBtn setTitle:@"✕" forState:UIControlStateNormal];
    [closeBtn setTitleColor:[UIColor colorWithRed:0.79 green:0.66 blue:0.42 alpha:1.0] forState:UIControlStateNormal];
    [closeBtn addTarget:self action:@selector(toggleMenu) forControlEvents:UIControlEventTouchUpInside];
    [self.menuPanel addSubview:closeBtn];

    // سطر الحالة
    self.latencyLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 50, w-40, 24)];
    self.latencyLabel.text = @"● متوقف | Latency: -- ms";
    self.latencyLabel.textColor = [UIColor lightGrayColor];
    self.latencyLabel.font = [UIFont systemFontOfSize:13];
    [self.menuPanel addSubview:self.latencyLabel];

    // مفتاح تشغيل الصوت
    self.audioSwitch = [[UISwitch alloc] initWithFrame:CGRectMake(20, 90, 60, 30)];
    self.audioSwitch.onTintColor = [UIColor colorWithRed:0.79 green:0.66 blue:0.42 alpha:1.0];
    self.audioSwitch.on = [[SHSettingsManager shared] audioEnabled];
    [self.audioSwitch addTarget:self action:@selector(audioSwitchChanged:) forControlEvents:UIControlEventValueChanged];
    [self.menuPanel addSubview:self.audioSwitch];

    UILabel *swLabel = [[UILabel alloc] initWithFrame:CGRectMake(90, 90, 180, 30)];
    swLabel.text = @"الصوت اللحظي";
    swLabel.textColor = [UIColor whiteColor];
    swLabel.font = [UIFont systemFontOfSize:15];
    [self.menuPanel addSubview:swLabel];

    // شريط الصوت
    UILabel *volLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 140, 100, 24)];
    volLabel.text = @"مستوى الصوت";
    volLabel.textColor = [UIColor whiteColor];
    volLabel.font = [UIFont systemFontOfSize:14];
    [self.menuPanel addSubview:volLabel];

    self.volumeSlider = [[UISlider alloc] initWithFrame:CGRectMake(20, 165, w-40, 30)];
    self.volumeSlider.maximumValue = 2.0f;
    self.volumeSlider.value = [[SHSettingsManager shared] volume];
    self.volumeSlider.minimumTrackTintColor = [UIColor colorWithRed:0.79 green:0.66 blue:0.42 alpha:1.0];
    [self.volumeSlider addTarget:self action:@selector(volumeChanged:) forControlEvents:UIControlEventValueChanged];
    [self.menuPanel addSubview:self.volumeSlider];

    // خيار ms0
    self.ms0Switch = [[UISwitch alloc] initWithFrame:CGRectMake(20, 215, 60, 30)];
    self.ms0Switch.onTintColor = [UIColor colorWithRed:0.79 green:0.66 blue:0.42 alpha:1.0];
    self.ms0Switch.on = [[SHSettingsManager shared] ms0];
    [self.ms0Switch addTarget:self action:@selector(ms0Changed:) forControlEvents:UIControlEventValueChanged];
    [self.menuPanel addSubview:self.ms0Switch];

    UILabel *ms0Label = [[UILabel alloc] initWithFrame:CGRectMake(90, 215, 180, 30)];
    ms0Label.text = @"ms0 (أقل تأخير)";
    ms0Label.textColor = [UIColor whiteColor];
    ms0Label.font = [UIFont systemFontOfSize:15];
    [self.menuPanel addSubview:ms0Label];

    // خيار حقيقي من هيدر Agora الرسمي: مستوى تأخير المستمع (audienceLatencyLevel).
    // موثق بالـSDK نفسه كإعداد رسمي لتقليل تأخير المستمعين بغرف البث الصوتي.
    self.latencyLevelSwitch = [[UISwitch alloc] initWithFrame:CGRectMake(20, 255, 60, 30)];
    self.latencyLevelSwitch.onTintColor = [UIColor colorWithRed:0.79 green:0.66 blue:0.42 alpha:1.0];
    self.latencyLevelSwitch.on = [[SHSettingsManager shared] ultraLowLatencyLevel];
    [self.latencyLevelSwitch addTarget:self action:@selector(latencyLevelChanged:) forControlEvents:UIControlEventValueChanged];
    [self.menuPanel addSubview:self.latencyLevelSwitch];

    UILabel *latencyLevelLabel = [[UILabel alloc] initWithFrame:CGRectMake(90, 255, 190, 30)];
    latencyLevelLabel.text = @"مستوى تأخير فائق القلة";
    latencyLevelLabel.textColor = [UIColor whiteColor];
    latencyLevelLabel.font = [UIFont systemFontOfSize:14];
    [self.menuPanel addSubview:latencyLevelLabel];

    // خيار حقيقي ثاني: يمنع Agora/Zego من تغيير إعدادات AVAudioSession بأنفسهم،
    // عشان ما يتعارضون مع إعداداتنا (هذا هو الحل الجذري لمنع التقطيع، موثق رسمياً بهيدر Agora).
    self.restrictSessionSwitch = [[UISwitch alloc] initWithFrame:CGRectMake(20, 295, 60, 30)];
    self.restrictSessionSwitch.onTintColor = [UIColor colorWithRed:0.79 green:0.66 blue:0.42 alpha:1.0];
    self.restrictSessionSwitch.on = [[SHSettingsManager shared] restrictSession];
    [self.restrictSessionSwitch addTarget:self action:@selector(restrictSessionChanged:) forControlEvents:UIControlEventValueChanged];
    [self.menuPanel addSubview:self.restrictSessionSwitch];

    UILabel *restrictLabel = [[UILabel alloc] initWithFrame:CGRectMake(90, 295, 190, 30)];
    restrictLabel.text = @"منع تعارض المحرك بالصوت";
    restrictLabel.textColor = [UIColor whiteColor];
    restrictLabel.font = [UIFont systemFontOfSize:14];
    [self.menuPanel addSubview:restrictLabel];

    // ======= تسريع الشبكة (LightSpeed) - تشغيل/إيقاف =======
    UIView *vpnDivider = [[UIView alloc] initWithFrame:CGRectMake(20, 333, w-40, 1)];
    vpnDivider.backgroundColor = [UIColor colorWithWhite:1 alpha:0.1];
    [self.menuPanel addSubview:vpnDivider];

    self.vpnSwitch = [[UISwitch alloc] initWithFrame:CGRectMake(20, 348, 60, 30)];
    self.vpnSwitch.onTintColor = [UIColor colorWithRed:0.79 green:0.66 blue:0.42 alpha:1.0];
    self.vpnSwitch.on = [[SHSettingsManager shared] vpnEnabled];
    [self.vpnSwitch addTarget:self action:@selector(vpnSwitchChanged:) forControlEvents:UIControlEventValueChanged];
    [self.menuPanel addSubview:self.vpnSwitch];

    UILabel *vpnLabel = [[UILabel alloc] initWithFrame:CGRectMake(90, 348, 180, 30)];
    vpnLabel.text = @"تسريع الشبكة (تجريبي)";
    vpnLabel.textColor = [UIColor whiteColor];
    vpnLabel.font = [UIFont systemFontOfSize:15];
    [self.menuPanel addSubview:vpnLabel];

    self.relayButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.relayButton.frame = CGRectMake(20, 388, 260, 34);
    [self.relayButton setTitleColor:[UIColor colorWithRed:0.79 green:0.66 blue:0.42 alpha:1.0] forState:UIControlStateNormal];
    self.relayButton.titleLabel.font = [UIFont systemFontOfSize:13];
    self.relayButton.layer.borderColor = [UIColor colorWithRed:0.79 green:0.66 blue:0.42 alpha:0.5].CGColor;
    self.relayButton.layer.borderWidth = 1;
    self.relayButton.layer.cornerRadius = 8;
    [self.relayButton addTarget:self action:@selector(relayTapped:) forControlEvents:UIControlEventTouchUpInside];
    [self.menuPanel addSubview:self.relayButton];
    [self refreshRelayButton];

    self.vpnStatusLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 426, w-40, 16)];
    self.vpnStatusLabel.textColor = [UIColor grayColor];
    self.vpnStatusLabel.font = [UIFont systemFontOfSize:10];
    [self.menuPanel addSubview:self.vpnStatusLabel];
    [self refreshVpnStatusLabel];

    // تجريبي: فرض منطقة سيرفر Agora (عالمي/أوروبا/آسيا). مهم: هذا الإعداد ينضبط
    // فقط لحظة إنشاء المحرك، فلازم تطفي تطبيق يلا كامل (مو بس تخرج من الغرفة)
    // وتفتحه من جديد حتى يصير للتغيير تأثير فعلي.
    self.areaCodeButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.areaCodeButton.frame = CGRectMake(20, 450, 260, 36);
    [self.areaCodeButton setTitleColor:[UIColor colorWithRed:0.79 green:0.66 blue:0.42 alpha:1.0] forState:UIControlStateNormal];
    self.areaCodeButton.titleLabel.font = [UIFont systemFontOfSize:13];
    self.areaCodeButton.layer.borderColor = [UIColor colorWithRed:0.79 green:0.66 blue:0.42 alpha:0.5].CGColor;
    self.areaCodeButton.layer.borderWidth = 1;
    self.areaCodeButton.layer.cornerRadius = 8;
    [self.areaCodeButton addTarget:self action:@selector(areaCodeTapped:) forControlEvents:UIControlEventTouchUpInside];
    [self.menuPanel addSubview:self.areaCodeButton];
    [self refreshAreaCodeButton];

    UILabel *areaHint = [[UILabel alloc] initWithFrame:CGRectMake(20, 488, 260, 16)];
    areaHint.text = @"تجريبي، يحتاج إغلاق التطبيق وفتحه من جديد";
    areaHint.textColor = [UIColor grayColor];
    areaHint.font = [UIFont systemFontOfSize:10];
    [self.menuPanel addSubview:areaHint];

    // زر إعادة تعيين
    UIButton *resetBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    resetBtn.frame = CGRectMake(20, h-60, w-40, 40);
    [resetBtn setTitle:@"إعادة تعيين الإعدادات" forState:UIControlStateNormal];
    [resetBtn setTitleColor:[UIColor colorWithRed:0.79 green:0.66 blue:0.42 alpha:1.0] forState:UIControlStateNormal];
    [resetBtn addTarget:self action:@selector(resetSettings) forControlEvents:UIControlEventTouchUpInside];
    [self.menuPanel addSubview:resetBtn];

    // حقوق
    UILabel *footer = [[UILabel alloc] initWithFrame:CGRectMake(20, h-25, w-40, 16)];
    footer.text = @"© Sayyid Hussein";
    footer.textColor = [UIColor grayColor];
    footer.font = [UIFont systemFontOfSize:10];
    footer.textAlignment = NSTextAlignmentCenter;
    [self.menuPanel addSubview:footer];

    [self.floatingWindow.rootViewController.view addSubview:self.menuPanel];

    // تحديث الحالة دورياً
    self.statusTimer = [NSTimer scheduledTimerWithTimeInterval:0.5
                                                        target:self
                                                      selector:@selector(updateStatus)
                                                      userInfo:nil
                                                       repeats:YES];
}

- (void)handlePanelPan:(UIPanGestureRecognizer *)pan {
    CGPoint translation = [pan translationInView:pan.view.superview];
    pan.view.center = CGPointMake(pan.view.center.x + translation.x, pan.view.center.y + translation.y);
    [pan setTranslation:CGPointZero inView:pan.view.superview];
}

- (void)ms0Changed:(UISwitch *)sw {
    [[SHSettingsManager shared] setMs0:sw.isOn];
    [SHRoomBoost setMs0:sw.isOn];
    if (sw.isOn) {   // ms0 يشغل الصوت اللحظي تلقائياً
        self.audioSwitch.on = YES;
        [self audioSwitchChanged:self.audioSwitch];
    }
}

- (void)audioSwitchChanged:(UISwitch *)sw {
    if (!sw.isOn) {
        [[SHSettingsManager shared] setMs0:NO];
        [SHRoomBoost setMs0:NO];
        self.ms0Switch.on = NO;
    }
    [[SHSettingsManager shared] setAudioEnabled:sw.isOn];
    [SHRoomBoost setEnabled:sw.isOn];
}

- (void)latencyLevelChanged:(UISwitch *)sw {
    [[SHSettingsManager shared] setUltraLowLatencyLevel:sw.isOn];
    [SHRoomBoost setUltraLowLatencyLevel:sw.isOn];
}

- (void)restrictSessionChanged:(UISwitch *)sw {
    [[SHSettingsManager shared] setRestrictSession:sw.isOn];
    [SHRoomBoost setRestrictSession:sw.isOn];
}

// يدور بين 3 حالات: عالمي (0) → أوروبا (1) → آسيا (2) → عالمي... الخ
- (void)areaCodeTapped:(UIButton *)btn {
    NSInteger cur = [[SHSettingsManager shared] areaCode];
    NSInteger next = (cur + 1) % 3;
    [[SHSettingsManager shared] setAreaCode:next];
    [SHRoomBoost setAreaCode:next];
    [self refreshAreaCodeButton];
}

- (void)refreshAreaCodeButton {
    NSInteger cur = [[SHSettingsManager shared] areaCode];
    NSString *name = cur == 1 ? @"أوروبا (EUR)" : (cur == 2 ? @"آسيا (AS)" : @"عالمي (Global)");
    [self.areaCodeButton setTitle:[NSString stringWithFormat:@"منطقة السيرفر: %@  (اضغط للتبديل)", name]
                          forState:UIControlStateNormal];
}

- (void)vpnSwitchChanged:(UISwitch *)sw {
    [[SHRelayEngine shared] setEnabled:sw.isOn];
    [self refreshVpnStatusLabel];
}

- (void)relayTapped:(UIButton *)btn {
    NSInteger cur = [[SHSettingsManager shared] relayIndex];
    NSInteger next = (cur + 1) % 8;
    [[SHRelayEngine shared] setRelayIndex:next];
    [self refreshRelayButton];
    [self refreshVpnStatusLabel];
}

- (void)refreshRelayButton {
    [self.relayButton setTitle:[NSString stringWithFormat:@"السيرفر: %@",
                                [[SHRelayEngine shared] currentRelayName]]
                       forState:UIControlStateNormal];
}

- (void)refreshVpnStatusLabel {
    BOOL active = [[SHRelayEngine shared] isActive];
    if ([[SHSettingsManager shared] vpnEnabled] && !active) {
        self.vpnStatusLabel.text = @"⚠️ السيرفر لا يرد — الاتصال مباشر";
    } else if (active) {
        unsigned sent, received;
        sh_net_stats(&sent, &received);
        self.vpnStatusLabel.text = [NSString stringWithFormat:@"● %d ms | أُرسل %u استُلم %u",
                                    [[SHRelayEngine shared] currentLatencyMs], sent, received];
    } else {
        self.vpnStatusLabel.text = @"● موقوف";
    }
}

- (void)volumeChanged:(UISlider *)sl {
    [[SHSettingsManager shared] setVolume:sl.value];
    [SHRoomBoost setVolume:sl.value];
}

- (void)resetSettings {
    // يرجع كل الخيارات لوضعها الافتراضي: الصوت اللحظي وms0 والإجباري مطفيين
    [[SHSettingsManager shared] setAudioEnabled:NO];
    [[SHSettingsManager shared] setMs0:NO];
    [[SHSettingsManager shared] setUltraLowLatencyLevel:NO];
    [[SHSettingsManager shared] setRestrictSession:NO];
    [[SHSettingsManager shared] setAreaCode:0];
    [[SHSettingsManager shared] setVolume:1.0f];
    [[SHSettingsManager shared] setRingSize:20];
    [SHRoomBoost setEnabled:NO];
    [SHRoomBoost setMs0:NO];
    [SHRoomBoost setUltraLowLatencyLevel:NO];
    [SHRoomBoost setRestrictSession:NO];
    [SHRoomBoost setAreaCode:0];
    [SHRoomBoost setVolume:1.0f];
    self.audioSwitch.on = NO;
    self.ms0Switch.on = NO;
    self.latencyLevelSwitch.on = NO;
    self.restrictSessionSwitch.on = NO;
    [self refreshAreaCodeButton];
    self.volumeSlider.value = 1.0f;
}

- (void)updateStatus {
    [self refreshVpnStatusLabel];
    BOOL on = [[SHSettingsManager shared] audioEnabled];
    BOOL found = [SHRoomBoost engineFound];
    self.latencyLabel.text = [NSString stringWithFormat:@"%@ | %@ | %d ms",
                              on ? @"● مفعّل" : @"● متوقف",
                              found ? @"الغرفة مربوطة" : @"بانتظار الغرفة",
                              [SHRoomBoost deviceLatencyMs]];
    self.latencyLabel.textColor = on ? [UIColor colorWithRed:0.79 green:0.66 blue:0.42 alpha:1.0]
                                     : [UIColor lightGrayColor];

    // سطر تشخيصي ثاني: أي محرك صوت موجود فعلاً بالتطبيق (Agora/Zego)
    if (!self.engineLabel) {
        self.engineLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 74, 272, 16)];
        self.engineLabel.font = [UIFont systemFontOfSize:11];
        self.engineLabel.textColor = [UIColor grayColor];
        [self.menuPanel addSubview:self.engineLabel];
    }
    NSString *zegoStatus = @"";
    if ([[SHSettingsManager shared] audioEnabled]) {
        BOOL scenarioOK = [SHRoomBoost zegoScenarioApplied];
        BOOL bufferOK = [SHRoomBoost zegoBufferApplied];
        zegoStatus = [NSString stringWithFormat:@" | Zego سيناريو:%@ مخزن:%@",
                      scenarioOK ? @"✓" : @"✗", bufferOK ? @"✓" : @"✗"];
    }
    self.engineLabel.text = [NSString stringWithFormat:@"المحرك المكتشف: %@%@", [SHRoomBoost detectedEngine], zegoStatus];
}

@end
