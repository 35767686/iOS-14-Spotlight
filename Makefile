export ARCHS = arm64
export TARGET = iphone:clang:latest:12.0

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = Modern1216
Modern1216_FILES = Tweak.xm M12Widgets.m M12Library.m
Modern1216_FRAMEWORKS = UIKit CoreText QuartzCore CoreGraphics Foundation
Modern1216_CFLAGS = -fobjc-arc -Wno-deprecated-declarations -Wno-unused-function

SUBPROJECTS += modern1216prefs

include $(THEOS_MAKE_PATH)/tweak.mk
include $(THEOS_MAKE_PATH)/aggregate.mk
