TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = GGMouse
GGMouse_FILES = Tweak.x GGMouseOverlay.m GGMousePrefs.m
GGMouse_FRAMEWORKS = UIKit QuartzCore CoreGraphics
GGMouse_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
GGMouse_PRIVATE_FRAMEWORKS = IOKit

include $(THEOS_MAKE_PATH)/tweak.mk

after-install::
	install.exec "killall -9 SpringBoard"
