################################################################################
#
# batocera-initramfs
#
################################################################################

BATOCERA_INITRAMFS_VERSION = 1.36.1
BATOCERA_INITRAMFS_SITE = http://www.busybox.net/downloads
BATOCERA_INITRAMFS_SOURCE = busybox-$(BATOCERA_INITRAMFS_VERSION).tar.bz2
BATOCERA_INITRAMFS_LICENSE = GPLv2
BATOCERA_INITRAMFS_LICENSE_FILES = LICENSE

BATOCERA_INITRAMFS_DEPENDENCIES += host-uboot-tools libxcrypt
BATOCERA_INITRAMFS_CFLAGS = $(TARGET_CFLAGS)
BATOCERA_INITRAMFS_LDFLAGS = $(TARGET_LDFLAGS)

BATOCERA_INITRAMFS_KCONFIG_FILE = \
    $(BR2_EXTERNAL_BATOCERA_PATH)/package/batocera/boot/batocera-initramfs/busybox.config

INITRAMFS_DIR=$(BINARIES_DIR)/initramfs

# Allows the build system to tweak CFLAGS
BATOCERA_INITRAMFS_MAKE_ENV = \
	$(TARGET_MAKE_ENV) \
	CFLAGS="$(BATOCERA_INITRAMFS_CFLAGS)"
BATOCERA_INITRAMFS_MAKE_OPTS = \
	CC="$(TARGET_CC)" \
	ARCH=$(KERNEL_ARCH) \
	PREFIX="$(INITRAMFS_DIR)" \
	EXTRA_LDFLAGS="$(BATOCERA_INITRAMFS_LDFLAGS)" \
	CROSS_COMPILE="$(TARGET_CROSS)" \
	CONFIG_PREFIX="$(INITRAMFS_DIR)" \
	SKIP_STRIP=n

BATOCERA_INITRAMFS_KCONFIG_OPTS = $(BATOCERA_INITRAMFS_MAKE_OPTS)

define BATOCERA_INITRAMFS_BUILD_CMDS
	$(BATOCERA_INITRAMFS_MAKE_ENV) $(MAKE) $(BATOCERA_INITRAMFS_MAKE_OPTS) -C $(@D)
endef

ifeq ($(BR2_aarch64)$(BR2_TOOLCHAIN_OPTIONAL_LINARO_AARCH64),y)
BATOCERA_INITRAMFS_INITRDA=arm64
else
BATOCERA_INITRAMFS_INITRDA=arm
endif

# allwinner t527 u-boot workaround
ifeq ($(BR2_PACKAGE_BATOCERA_TARGET_T527),y)
BATOCERA_INITRAMFS_INITRDA=arm
endif

ifeq ($(BR2_PACKAGE_BATOCERA_TARGET_X86_64_ANY)$(BR2_PACKAGE_BATOCERA_TARGET_A3GEN2)$(BR2_PACKAGE_BATOCERA_TARGET_S9GEN4),y)
    COMPRESSION_TYPE_COMMAND=(cd $(INITRAMFS_DIR) && \
	    find . | cpio -H newc -o | gzip -9 > $(BINARIES_DIR)/initrd.gz)
else
    BATOCERA_INITRAMFS_DEPENDENCIES += host-lz4
    # -l is needed to make initramfs boot, this compresses using Legacy format (Linux kernel compression)
    COMPRESSION_TYPE_COMMAND=(cd $(INITRAMFS_DIR) && \
	    find . | cpio -H newc -o | $(HOST_DIR)/bin/lz4 -l > $(BINARIES_DIR)/initrd.lz4)
endif

ifeq ($(BR2_PACKAGE_BATOCERA_TARGET_JH7110),y)
define BATOCERA_INITRAMFS_RISCV_EARLY_FIRMWARE
	mkdir -p $(INITRAMFS_DIR)
	cp -R $(BR2_EXTERNAL_BATOCERA_PATH)/board/batocera/starfive/jh7110/initrd/* \
	    $(INITRAMFS_DIR)/
endef
BATOCERA_INITRAMFS_PRE_INSTALL_TARGET_HOOKS += BATOCERA_INITRAMFS_RISCV_EARLY_FIRMWARE
endif

ifeq ($(BR2_PACKAGE_BATOCERA_TARGET_SM8550),y)
BATOCERA_INITRAMFS_DEPENDENCIES += firmware-armbian
define BATOCERA_INITRAMFS_SM8550_EARLY_FIRMWARE
    mkdir -p $(INITRAMFS_DIR)/lib/firmware/qcom/sm8550/
    cp -R $(FIRMWARE_ARMBIAN_DIR)/qcom/sm8550/* \
        $(INITRAMFS_DIR)/lib/firmware/qcom/sm8550/
endef
BATOCERA_INITRAMFS_PRE_INSTALL_TARGET_HOOKS += BATOCERA_INITRAMFS_SM8550_EARLY_FIRMWARE
endif

# Fairphone 2: custom init with kpartx for subpartition mapping (RAUC A/B)
ifeq ($(BR2_PACKAGE_BATOCERA_TARGET_FP2),y)
BATOCERA_INITRAMFS_DEPENDENCIES += multipath-tools lvm2
define BATOCERA_INITRAMFS_FP2_SETUP
	mkdir -p $(INITRAMFS_DIR)
	# Replace default init with FP2-specific init (kpartx + ext4 rootfs)
	cp $(BR2_EXTERNAL_BATOCERA_PATH)/board/batocera/qualcomm/fp2/init \
	    $(INITRAMFS_DIR)/init
	chmod +x $(INITRAMFS_DIR)/init
	# Copy kpartx and dmsetup binaries
	mkdir -p $(INITRAMFS_DIR)/sbin
	cp $(TARGET_DIR)/sbin/kpartx $(INITRAMFS_DIR)/sbin/ 2>/dev/null || \
	    cp $(TARGET_DIR)/usr/sbin/kpartx $(INITRAMFS_DIR)/sbin/ 2>/dev/null || true
	cp $(TARGET_DIR)/sbin/dmsetup $(INITRAMFS_DIR)/sbin/ 2>/dev/null || \
	    cp $(TARGET_DIR)/usr/sbin/dmsetup $(INITRAMFS_DIR)/sbin/ 2>/dev/null || true
	# Copy required shared libraries for kpartx and dmsetup
	$(BR2_EXTERNAL_BATOCERA_PATH)/board/batocera/qualcomm/fp2/scripts/copy-initramfs-libs.sh \
	    "$(TARGET_DIR)" "$(INITRAMFS_DIR)" "$(TARGET_CROSS)"
endef
BATOCERA_INITRAMFS_POST_INSTALL_TARGET_HOOKS += BATOCERA_INITRAMFS_FP2_SETUP
endif

define BATOCERA_INITRAMFS_INSTALL_TARGET_CMDS
	mkdir -p $(INITRAMFS_DIR)
	cp $(BR2_EXTERNAL_BATOCERA_PATH)/package/batocera/boot/batocera-initramfs/init \
	    $(INITRAMFS_DIR)/init
	$(BATOCERA_INITRAMFS_MAKE_ENV) $(MAKE) $(BATOCERA_INITRAMFS_MAKE_OPTS) -C $(@D) install
endef

# Pack the initramfs into cpio/uInitrd/compressed archives.
# This runs as the LAST post-install hook so that board-specific hooks
# (e.g. FP2 kpartx setup) have already modified the initramfs contents.
define BATOCERA_INITRAMFS_PACK
	(cd $(INITRAMFS_DIR) && find . | cpio -H newc -o > $(BINARIES_DIR)/initrd)
	(cd $(BINARIES_DIR) && $(HOST_DIR)/bin/mkimage -A $(BATOCERA_INITRAMFS_INITRDA) \
	    -O linux -T ramdisk -C none -a 0 -e 0 -n initrd -d ./initrd ./uInitrd)
	$(COMPRESSION_TYPE_COMMAND)
endef
BATOCERA_INITRAMFS_POST_INSTALL_TARGET_HOOKS += BATOCERA_INITRAMFS_PACK

$(eval $(kconfig-package))
