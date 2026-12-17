export ARCHS = arm64
export TARGET = iphone:clang:latest:12.0

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = Modern1218
Modern1218_FILES = Tweak.xm M12Widgets.m M12Library.m M12Lang.m
Modern1218_FRAMEWORKS = UIKit CoreText QuartzCore CoreGraphics Foundation
Modern1218_CFLAGS = -fobjc-arc -Wno-deprecated-declarations -Wno-unused-function

SUBPROJECTS += modern1218prefs

include $(THEOS_MAKE_PATH)/tweak.mk
include $(THEOS_MAKE_PATH)/aggregate.mk
