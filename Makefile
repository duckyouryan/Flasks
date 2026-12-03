TARGET = iphone:clang:11.4:6.0
ARCHS = armv7 arm64
INSTALL_TARGET_PROCESSES = Flasks

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = Flasks

Flasks_FILES = $(wildcard src/*.m)
Flasks_FRAMEWORKS = UIKit CoreGraphics QuartzCore Foundation GLKit OpenGLES
Flasks_CFLAGS = -fobjc-arc -Wno-unguarded-availability
ifeq ($(THEOS_CURRENT_ARCH),armv7)
Flasks_CFLAGS += -marm -miphoneos-version-min=6.0
else
Flasks_CFLAGS += -miphoneos-version-min=6.0
endif

include $(THEOS_MAKE_PATH)/application.mk

after-Flasks-all::
	python3 scripts/patch_min_version.py $(THEOS_OBJ_DIR)/Flasks.app/Flasks 6.0 armv7=6.0 arm64=6.0
	ldid -S $(THEOS_OBJ_DIR)/Flasks.app/Flasks

IPA = dist/Flasks.ipa
CRASH_DIR ?= ../crashes

.PHONY: ipa deploy fetch-ips

ipa:
	@$(MAKE) --no-print-directory all
	@$(MAKE) --no-print-directory stage
	@rm -rf packages/Payload $(IPA)
	@mkdir -p packages/Payload dist
	@cp -R .theos/_/Applications/Flasks.app packages/Payload/
	@cd packages && zip -qr ../dist/Flasks.ipa Payload && rm -rf Payload

deploy: ipa
	@scripts/deploy.sh $(IPA)

fetch-ips:
	@scripts/fetch-ips.sh $(CRASH_DIR)
