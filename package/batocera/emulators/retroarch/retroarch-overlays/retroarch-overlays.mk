################################################################################
#
# retroarch-overlays
#
################################################################################

RETROARCH_OVERLAYS_VERSION = c6ba6c4b52d03ea3eded3c6f4d530574d6dfe0fa
RETROARCH_OVERLAYS_SITE = $(call github,libretro,common-overlays,$(RETROARCH_OVERLAYS_VERSION))
RETROARCH_OVERLAYS_LICENSE = CC-BY-4.0
RETROARCH_OVERLAYS_LICENSE_FILES = COPYING

define RETROARCH_OVERLAYS_INSTALL_TARGET_CMDS
	mkdir -p $(TARGET_DIR)/usr/share/libretro/overlays
	cp -r $(@D)/gamepads $(TARGET_DIR)/usr/share/libretro/overlays/
endef

$(eval $(generic-package))
