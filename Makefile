TARGET := iphone:clang:latest:14.0
# Rust المستقر لا يوفر arm64e لـ iOS، وتطبيقات App Store تعمل كـ arm64
ARCHS := arm64

include config.mk
export SH_TOKEN

include $(THEOS)/makefiles/common.mk

LIBRARY_NAME := SayyidHusseinMenu

SayyidHusseinMenu_FILES := Tweak.m SHMenuManager.m SHRoomBoost.m SHSettingsManager.m SHRelayEngine.m SHNet.c SHRebind.c
SayyidHusseinMenu_CFLAGS := -fobjc-arc -Wno-deprecated-declarations -Wno-error -DSH_RELAY_IP=\"$(SH_RELAY_IP)\"
SayyidHusseinMenu_FRAMEWORKS := Foundation UIKit AVFoundation AudioToolbox

# مكتبة Rust: Theos يستخدم <الاسم>_LDFLAGS (وليس OTHER_LDFLAGS الخاص بـ Xcode)
RUST_LIB := target/aarch64-apple-ios/release/liblightspeed_ios.a
SayyidHusseinMenu_LDFLAGS := $(RUST_LIB)

include $(THEOS_MAKE_PATH)/library.mk

before-all::
	IPHONEOS_DEPLOYMENT_TARGET=14.0 cargo build --manifest-path Cargo.toml --target aarch64-apple-ios --release
