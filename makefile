TARGET := iphone:clang:latest:15.0
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = MyKeyMapper

MyKeyMapper_FILES = Tweak.x
MyKeyMapper_CFLAGS = -fobjc-arc
MyKeyMapper_FRAMEWORKS = UIKit CoreGraphics

include $(THEOS_MAKE_PATH)/tweak.mk
