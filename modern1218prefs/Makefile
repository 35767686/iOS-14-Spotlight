include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = Modern1218Prefs

Modern1218Prefs_FILES = M12PRootListController.m ../M12Lang.m
Modern1218Prefs_FRAMEWORKS = UIKit
# SDK icinde Preferences.framework stub'i yok; semboller calisma aninda cozulur.
Modern1218Prefs_LDFLAGS = -undefined dynamic_lookup
Modern1218Prefs_INSTALL_PATH = /Library/PreferenceBundles
Modern1218Prefs_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/bundle.mk
