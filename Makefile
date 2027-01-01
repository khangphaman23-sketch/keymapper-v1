TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = GGMouse
GGMouse_FILES = Tweak.x GGMouseOverlay.m GGMousePrefs.m GGMouseKeys.m GGMouseHID.m
GGMouse_FRAMEWORKS = UIKit QuartzCore CoreGraphics IOKit
GGMouse_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
GGMouse_LDFLAGS = -Wl,-undefined,dynamic_lookup

include $(THEOS_MAKE_PATH)/tweak.mk

after-install::
	install.exec "killall -9 SpringBoard"
