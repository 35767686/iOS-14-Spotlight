export ARCHS = arm64 arm64e
export TARGET = iphone:clang:latest:11.0

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = SpotlightBounce
SpotlightBounce_FILES = Tweak.xm
SpotlightBounce_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/tweak.mk
