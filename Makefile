export ARCHS = arm64 arm64e
export TARGET = iphone:clang:latest:12.0

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = SpotlightBounce
SpotlightBounce_FILES = Tweak.xm
SpotlightBounce_CFLAGS = -fobjc-arc -Wno-deprecated-declarations

SUBPROJECTS += spotlightbounceprefs

include $(THEOS_MAKE_PATH)/tweak.mk
include $(THEOS_MAKE_PATH)/aggregate.mk
