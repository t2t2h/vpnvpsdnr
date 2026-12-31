#pragma once
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <AudioToolbox/AudioToolbox.h>

// ===== SHSettingsManager =====
@interface SHSettingsManager : NSObject
+ (instancetype)shared;
- (void)load;
- (void)save;
- (BOOL)audioEnabled;
- (void)setAudioEnabled:(BOOL)v;
- (BOOL)ms0;
- (void)setMs0:(BOOL)v;
- (BOOL)ultraLowLatencyLevel;
- (void)setUltraLowLatencyLevel:(BOOL)v;
- (BOOL)restrictSession;
- (void)setRestrictSession:(BOOL)v;
- (NSInteger)areaCode;
- (void)setAreaCode:(NSInteger)v;
- (float)volume;
- (void)setVolume:(float)v;
- (int)ringSize;
- (void)setRingSize:(int)v;
- (BOOL)vpnEnabled;
- (void)setVpnEnabled:(BOOL)v;
- (NSInteger)relayIndex;
- (void)setRelayIndex:(NSInteger)v;
@end

// ===== SHOpusDecoder =====
@interface SHOpusDecoder : NSObject
- (instancetype)initWithSampleRate:(int)rate channels:(int)ch;
- (int)decode:(uint8_t *)data length:(int)len outPCM:(float *)pcm maxSamples:(int)max;
@end

// ===== SHAudioEngine =====
@interface SHAudioEngine : NSObject
+ (instancetype)shared;
- (void)setup;
- (void)start;
- (void)stop;
- (BOOL)isRunning;
- (void)setVolume:(float)v;
- (int)currentLatencyMs;
@end

// ===== SHRoomBoost (صوت غرف التطبيق) =====
@interface SHRoomBoost : NSObject
+ (void)install;
+ (void)setEnabled:(BOOL)on;
+ (void)setMs0:(BOOL)on;
+ (void)setUltraLowLatencyLevel:(BOOL)on;
+ (void)setRestrictSession:(BOOL)on;
+ (void)setAreaCode:(NSInteger)code;
+ (void)setVolume:(float)v;
+ (BOOL)engineFound;
+ (int)deviceLatencyMs;
+ (NSString *)detectedEngine;
+ (BOOL)zegoScenarioApplied;
+ (BOOL)zegoBufferApplied;
@end

// ===== SHRelayEngine (تسريع الشبكة داخل الغرفة - مبني على مشروع LightSpeed) =====
// ملاحظة مهمة: هذا الصف حالياً "هيكل تحكم وحالة" (تشغيل/إيقاف + حفظ واجهة)،
// ومحرك التحويل الفعلي للحزم (lightspeed core بـRust) لسا ما تم ربطه كمكتبة
// static لـiOS. لين يصير الربط، isActive ترجع NO دائماً عشان ما نعرض حالة
// وهمية. راجع التعليقات داخل SHRelayEngine.m لمعرفة نقاط الربط القادمة.
@interface SHRelayEngine : NSObject
+ (instancetype)shared;
- (void)install;
- (void)setEnabled:(BOOL)on;
- (void)setRelayIndex:(NSInteger)idx;
- (BOOL)isActive;
- (NSString *)currentRelayName;
- (int)currentLatencyMs;
@end

// ===== SHMenuManager =====
@interface SHMenuManager : NSObject
+ (instancetype)shared;
- (void)showFloatingButton;
@end
