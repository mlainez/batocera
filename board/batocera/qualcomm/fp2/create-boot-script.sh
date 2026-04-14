#!/bin/bash

# HOST_DIR = host dir
# BOARD_DIR = board specific dir
# BUILD_DIR = base dir/build
# BINARIES_DIR = images dir
# TARGET_DIR = target dir
# BATOCERA_BINARIES_DIR = batocera binaries sub directory

HOST_DIR=$1
BOARD_DIR=$2
BUILD_DIR=$3
BINARIES_DIR=$4
TARGET_DIR=$5
BATOCERA_BINARIES_DIR=$6

set -e

mkdir -p "${BATOCERA_BINARIES_DIR}/boot/boot"     || exit 1

# Copy kernel, DTB, and initrd into the boot directory
cp "${BINARIES_DIR}/zImage"                                    "${BATOCERA_BINARIES_DIR}/boot/boot/zImage"                          || exit 1
cp "${BINARIES_DIR}/qcom-msm8974pro-fairphone-fp2.dtb"        "${BATOCERA_BINARIES_DIR}/boot/boot/qcom-msm8974pro-fairphone-fp2.dtb" || exit 1
cp "${BINARIES_DIR}/initrd.lz4"                                "${BATOCERA_BINARIES_DIR}/boot/boot/initrd.lz4"                      || exit 1

# For the RAUC A/B layout, we don't put the rootfs in the boot partition.
# Instead, the rootfs goes into separate ext4 partitions (rootfs-a, rootfs-b).
# The boot partition only contains kernel + DTB + initrd + extlinux.conf.

# Copy extlinux.conf into the boot directory
mkdir -p "${BATOCERA_BINARIES_DIR}/boot/boot/extlinux"
cp "${BOARD_DIR}/extlinux.conf" "${BATOCERA_BINARIES_DIR}/boot/boot/extlinux/extlinux.conf" || exit 1

# Create the ext2 boot images for slot A and slot B
# These are standalone ext2 images that lk2nd will mount directly
BOOT_SIZE_MB=64

create_boot_ext2() {
    local SLOT=$1
    # Place in BINARIES_DIR; genimage.cfg uses ../../ relative paths
    # (inputpath is BATOCERA_BINARIES_DIR/boot, so ../../ reaches BINARIES_DIR)
    local OUTPUT="${BINARIES_DIR}/boot-${SLOT}.ext2"
    local STAGING="${BINARIES_DIR}/boot_${SLOT}_staging"

    echo "Creating boot-${SLOT}.ext2 (${BOOT_SIZE_MB}MB)..."

    rm -rf "${STAGING}"
    mkdir -p "${STAGING}/extlinux"

    cp "${BINARIES_DIR}/zImage"                                    "${STAGING}/zImage"
    cp "${BINARIES_DIR}/qcom-msm8974pro-fairphone-fp2.dtb"        "${STAGING}/qcom-msm8974pro-fairphone-fp2.dtb"
    cp "${BINARIES_DIR}/initrd.lz4"                                "${STAGING}/initrd.lz4"
    cp "${BOARD_DIR}/extlinux.conf"                                "${STAGING}/extlinux/extlinux.conf"

    rm -f "${OUTPUT}"
    "${HOST_DIR}/bin/genext2fs" -B 1024 \
        -b $((BOOT_SIZE_MB * 1024)) \
        -d "${STAGING}" \
        -L "boot-${SLOT}" \
        "${OUTPUT}"

    echo "  Created ${OUTPUT} ($(stat -c%s "${OUTPUT}") bytes)"
    rm -rf "${STAGING}"
}

create_boot_ext2 "A"
create_boot_ext2 "B"

# Create rootfs copies for A/B slots
# Place in BINARIES_DIR; genimage.cfg uses ../../ relative paths to reach them
# (genimage --inputpath is BATOCERA_BINARIES_DIR/boot = BINARIES_DIR/batocera/boot,
#  so ../../ = BINARIES_DIR)
echo "Creating rootfs-A.ext4 and rootfs-B.ext4..."
cp "${BINARIES_DIR}/rootfs.ext4" "${BINARIES_DIR}/rootfs-A.ext4" || exit 1
cp "${BINARIES_DIR}/rootfs.ext4" "${BINARIES_DIR}/rootfs-B.ext4" || exit 1

exit 0
