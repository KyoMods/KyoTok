TARGET := iphone:clang:16.5:16.0
ARCHS := arm64
THEOS ?= $(CURDIR)/.theos
_THEOS_RELATIVE_DATA_DIR := .build/theos
include $(THEOS)/makefiles/common.mk

LIBRARY_NAME := KyoTok
KyoTok_FILES := \
	src/Tweak.x \
	src/Core/KyoTokRebind.c \
	src/Core/KyoTokBundleIdentity.x \
	src/Core/KyoTokKeychainFix.x \
	src/Core/KyoTokAuthFix.x \
	src/Core/KyoTokL10n.m \
	src/Core/KyoTokSettings.m \
	src/Core/KyoTokScreenTime.m \
	src/Pet/KyoTokPetSprites.m \
	src/Pet/KyoTokPet.m \
	src/Pet/KyoTokPetSurfaces.m \
	src/UI/KyoTokUIComponents.m \
	src/UI/KyoTokSnowBanner.m \
	src/UI/KyoTokPickers.m \
	src/UI/KyoTokTabGlassPreview.m \
	src/UI/KyoTokProfileEffects.m \
	src/UI/KyoTokOnboarding.m \
	src/UI/KyoTokGlassPanel.m \
	src/UI/KyoTokGlassPanelSections.m \
	src/LiquidSuite/KyoTokLiquidSurface.m \
	src/LiquidSuite/KyoTokFeedRailGlass.m \
	src/LiquidSuite/KyoTokProfileBanner.x \
	src/LiquidSuite/KyoTokSideDrawer.x \
	src/LiquidSuite/KyoTokLiquidSuite.x \
	src/Hooks/KyoTokHooksShared.m \
	src/Hooks/KyoTokFeedHooks.x \
	src/Hooks/KyoTokTabBarHooks.x \
	src/Hooks/KyoTokPlayerHooks.x \
	src/Hooks/KyoTokCameraHooks.x \
	src/Hooks/KyoTokVisualHooks.x \
	src/Hooks/KyoTokNickGradientHooks.x \
	src/Hooks/KyoTokStreakVisualHooks.x \
	src/Hooks/KyoTokSocialHooks.x \
	src/Hooks/KyoTokMediaExport.m \
	src/Hooks/KyoTokPrivacyLock.x \
	src/Hooks/KyoTokAntiRevokeHooks.x \
	src/Hooks/KyoTokLinkCleanerHooks.x \
	src/Hooks/KyoTokCommentHooks.x \
	src/Hooks/KyoTokSystemHooks.x \
	src/Hooks/KyoTokHooks.x
KyoTok_CFLAGS := -fobjc-arc -Isrc -Isrc/Core -Isrc/Pet -Isrc/UI -Isrc/Hooks -Isrc/LiquidSuite
KyoTok_FRAMEWORKS := UIKit QuartzCore StoreKit CoreTelephony AVFoundation CoreMedia Security LocalAuthentication Photos ImageIO UniformTypeIdentifiers
KyoTok_INSTALL := 0
KyoTok_INSTALL_PATH := @executable_path/Frameworks
KyoTok_LDFLAGS := -Wl,-install_name,@executable_path/Frameworks/KyoTok.dylib
include $(THEOS_MAKE_PATH)/library.mk

.PHONY: kyotok-library
kyotok-library: all
	@mkdir -p build/theos
	@cp "$(THEOS_OBJ_DIR)/KyoTok.dylib" build/theos/
