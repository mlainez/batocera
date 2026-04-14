#!/bin/bash
#
# post-genimage.sh for Fairphone 2
#
# Writes the initial U-Boot environment into batocera.img at raw offset
# 0x10000 (64KB). This env is read by lk2nd to select the A/B boot slot.
#
# Called from post-image-script.sh after genimage creates batocera.img.
#
# Args: HOST_DIR BOARD_DIR BUILD_DIR BINARIES_DIR TARGET_DIR BATOCERA_BINARIES_DIR

set -e

HOST_DIR="$1"
BOARD_DIR="$2"
BUILD_DIR="$3"
BINARIES_DIR="$4"
TARGET_DIR="$5"
BATOCERA_BINARIES_DIR="$6"

SDCARD_IMG="${BATOCERA_BINARIES_DIR}/batocera.img"
UBOOT_ENV_OFFSET=$((0x10000))   # 64 KiB
UBOOT_ENV_SIZE=$((0x20000))     # 128 KiB

echo "=== FP2: Initializing U-Boot Environment in Image ==="

if [ ! -f "${SDCARD_IMG}" ]; then
    echo "ERROR: ${SDCARD_IMG} not found!" >&2
    exit 1
fi

# Find mkenvimage (host tool from host-uboot-tools)
MKENVIMAGE=""
if [ -x "${HOST_DIR}/bin/mkenvimage" ]; then
    MKENVIMAGE="${HOST_DIR}/bin/mkenvimage"
elif command -v mkenvimage >/dev/null 2>&1; then
    MKENVIMAGE="$(command -v mkenvimage)"
fi

if [ -z "${MKENVIMAGE}" ]; then
    echo "ERROR: mkenvimage not found." >&2
    echo "       Ensure BR2_PACKAGE_HOST_UBOOT_TOOLS=y is set." >&2
    exit 1
fi

# Create temporary files, clean up on exit
TMPENV="$(mktemp)"
TMPENV_IMG="$(mktemp)"
cleanup() { rm -f "${TMPENV}" "${TMPENV_IMG}"; }
trap cleanup EXIT

# Initial RAUC A/B boot environment:
#   BOOT_ORDER="A B"  — prefer slot A on first boot
#   BOOT_A_LEFT=3     — slot A has 3 boot attempts
#   BOOT_B_LEFT=0     — slot B is empty/untested
cat > "${TMPENV}" << 'EOF'
BOOT_ORDER=A B
BOOT_A_LEFT=3
BOOT_B_LEFT=0
EOF

echo "Initial U-Boot environment:"
cat "${TMPENV}"

# Build the env image (CRC32 header + data, padded to full size)
"${MKENVIMAGE}" -s "${UBOOT_ENV_SIZE}" -o "${TMPENV_IMG}" "${TMPENV}"

# Sanity check
IMG_SIZE=$(stat -c%s "${TMPENV_IMG}")
if [ "${IMG_SIZE}" -ne "${UBOOT_ENV_SIZE}" ]; then
    echo "ERROR: Generated env size (${IMG_SIZE}) != expected (${UBOOT_ENV_SIZE})" >&2
    exit 1
fi

# Write the environment blob at the target offset in the image
dd if="${TMPENV_IMG}" of="${SDCARD_IMG}" \
   bs=1 seek="${UBOOT_ENV_OFFSET}" conv=notrunc status=none

printf "U-Boot environment written at offset 0x%x (size 0x%x) in %s\n" \
       "${UBOOT_ENV_OFFSET}" "${UBOOT_ENV_SIZE}" "${SDCARD_IMG}"

echo "=== FP2: U-Boot environment initialization complete ==="

# --- Convert raw image to Android sparse format for fastboot ---
echo "=== FP2: Converting raw image to Android sparse format ==="

IMG2SIMG=""
if [ -x "/usr/bin/img2simg" ]; then
    IMG2SIMG="/usr/bin/img2simg"
elif [ -x "${HOST_DIR}/bin/img2simg" ]; then
    IMG2SIMG="${HOST_DIR}/bin/img2simg"
fi

if [ -z "${IMG2SIMG}" ]; then
    echo "WARNING: img2simg not found, skipping sparse conversion." >&2
    echo "         Flash with: fastboot flash userdata batocera.img" >&2
else
    SPARSE_IMG="${SDCARD_IMG%.img}.simg"
    "${IMG2SIMG}" "${SDCARD_IMG}" "${SPARSE_IMG}"
    SPARSE_SIZE=$(stat -c%s "${SPARSE_IMG}")
    RAW_SIZE=$(stat -c%s "${SDCARD_IMG}")
    printf "Sparse image created: %s (%s -> %s bytes)\n" \
           "${SPARSE_IMG}" "${RAW_SIZE}" "${SPARSE_SIZE}"
    echo "Flash with: fastboot flash userdata $(basename "${SPARSE_IMG}")"
fi

echo "=== FP2: Image generation complete ==="
