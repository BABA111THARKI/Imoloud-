TARGET := iphone:clang:latest:11.0
ARCHS = arm64

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = ImoLoud
ImoLoud_FILES = Tweak.x
ImoLoud_CFLAGS = -fobjc-arc
ImoLoud_FRAMEWORKS = AVFoundation AudioToolbox

include $(THEOS_MAKE_PATH)/tweak.mk
