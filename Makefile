export ARCHS = arm64
export TARGET = iphone:clang:latest:12.0

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = Modern1216
Modern1216_FILES = Tweak.xm
Modern1216_CFLAGS = -fobjc-arc -Wno-deprecated-declarations

SUBPROJECTS += modern1216prefs

include $(THEOS_MAKE_PATH)/tweak.mk
include $(THEOS_MAKE_PATH)/aggregate.mk
