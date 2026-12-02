ARCHS = arm64 arm64e
TARGET = iphone:clang:latest:15.0
THEOS_PACKAGE_SCHEME = roothide

DEBUG = 0
FINALPACKAGE = 1
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = UIInspectorRootHide

UIInspectorRootHide_FILES = Tweak.xm
UIInspectorRootHide_CFLAGS = -fobjc-arc -Wall -Wextra
UIInspectorRootHide_FRAMEWORKS = UIKit QuartzCore

include $(THEOS_MAKE_PATH)/tweak.mk
