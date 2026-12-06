include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = SpotlightBouncePrefs

SpotlightBouncePrefs_FILES = SBPRootListController.m
SpotlightBouncePrefs_FRAMEWORKS = UIKit
# SDK icinde Preferences.framework stub'i yok; Ayarlar uygulamasi zaten yukluyor,
# o yuzden semboller calisma aninda cozulur.
SpotlightBouncePrefs_LDFLAGS = -undefined dynamic_lookup
SpotlightBouncePrefs_INSTALL_PATH = /Library/PreferenceBundles
SpotlightBouncePrefs_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/bundle.mk
