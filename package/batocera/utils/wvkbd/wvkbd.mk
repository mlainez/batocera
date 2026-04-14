################################################################################
#
# wvkbd
#
################################################################################

WVKBD_VERSION = v0.19.4
WVKBD_SITE = $(call github,jjsullivan5196,wvkbd,$(WVKBD_VERSION))
WVKBD_LICENSE = GPL-3.0
WVKBD_LICENSE_FILES = LICENSE

WVKBD_DEPENDENCIES = host-wayland wayland wayland-protocols libxkbcommon pango cairo host-pkgconf

define WVKBD_BUILD_CMDS
	$(TARGET_MAKE_ENV) $(MAKE) $(TARGET_CONFIGURE_OPTS) \
		PKG_CONFIG="$(PKG_CONFIG_HOST_BINARY)" \
		CFLAGS="$(TARGET_CFLAGS) $$($(PKG_CONFIG_HOST_BINARY) --cflags wayland-client xkbcommon pangocairo) -DVERSION=\\\"$(WVKBD_VERSION)\\\" -D_XOPEN_SOURCE=700 -DWITH_WAYLAND_SHM -DLAYOUT=\\\"layout.mobintl.h\\\" -DKEYMAP=\\\"keymap.mobintl.h\\\"" \
		LDFLAGS="$(TARGET_LDFLAGS) $$($(PKG_CONFIG_HOST_BINARY) --libs wayland-client xkbcommon pangocairo) -lm -lutil -lrt" \
		WAYLAND_SCANNER=$(HOST_DIR)/bin/wayland-scanner \
		PREFIX=/usr \
		LAYOUT=mobintl \
		-C $(@D)
endef

define WVKBD_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0755 $(@D)/wvkbd-mobintl $(TARGET_DIR)/usr/bin/wvkbd-mobintl
endef

$(eval $(generic-package))
