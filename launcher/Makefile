TARGET := iphone:clang:16.5:15.0
ARCHS = arm64

include $(THEOS)/makefiles/common.mk

THEOS_PACKAGE_SCHEME = rootless

APPLICATION_NAME = GGMouseLauncher
GGMouseLauncher_FILES = main.m AppDelegate.m LauncherViewController.m
GGMouseLauncher_FRAMEWORKS = UIKit Foundation
GGMouseLauncher_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/application.mk
