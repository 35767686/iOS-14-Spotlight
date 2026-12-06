include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = Modern1216Prefs

Modern1216Prefs_FILES = M12PRootListController.m
Modern1216Prefs_FRAMEWORKS = UIKit
# SDK icinde Preferences.framework stub'i yok; semboller calisma aninda cozulur.
Modern1216Prefs_LDFLAGS = -undefined dynamic_lookup
Modern1216Prefs_INSTALL_PATH = /Library/PreferenceBundles
Modern1216Prefs_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/bundle.mk
