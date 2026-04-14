#!/bin/sh
#
# Copy shared library dependencies for kpartx and dmsetup into the initramfs.
#
# Called from batocera-initramfs.mk FP2 hook:
#   copy-initramfs-libs.sh <TARGET_DIR> <INITRAMFS_DIR> <TARGET_CROSS>
#
# TARGET_DIR   = buildroot target rootfs (source of binaries + libs)
# INITRAMFS_DIR = initramfs root being assembled
# TARGET_CROSS = cross-compile prefix, e.g. arm-linux-gnueabihf-
#

set -e

TARGET_DIR="$1"
INITRAMFS_DIR="$2"
TARGET_CROSS="$3"

READELF="${TARGET_CROSS}readelf"

# Tracks already-processed files to avoid infinite recursion
PROCESSED=""

is_processed() {
    echo "$PROCESSED" | grep -qxF "$1"
}

mark_processed() {
    PROCESSED="$PROCESSED
$1"
}

# Copy a file from TARGET_DIR into INITRAMFS_DIR, preserving its relative path.
# Then recursively copy its shared library dependencies.
copy_with_deps() {
    local file="$1"

    # Resolve to absolute path
    file=$(realpath "$file" 2>/dev/null) || return 0

    # Skip if already done
    is_processed "$file" && return 0
    mark_processed "$file"

    # Only copy files that live under TARGET_DIR
    case "$file" in
        ${TARGET_DIR}/*) ;;
        *) echo "  Skipping $file (outside TARGET_DIR)"; return 0 ;;
    esac

    local relpath="${file#${TARGET_DIR}}"
    local dest="${INITRAMFS_DIR}${relpath}"

    echo "  Copying: ${relpath}"
    mkdir -p "$(dirname "$dest")"
    cp -aL "$file" "$dest"

    # Also copy any symlinks in TARGET_DIR that resolve to this file
    # (e.g. libdevmapper.so.1.02 -> libdevmapper.so.1.02.197)
    find "${TARGET_DIR}/lib" "${TARGET_DIR}/usr/lib" -maxdepth 2 -type l 2>/dev/null | \
    while read -r link; do
        local resolved
        resolved=$(realpath -e "$link" 2>/dev/null) || continue
        if [ "$resolved" = "$file" ]; then
            local rel_link="${link#${TARGET_DIR}}"
            local dest_link="${INITRAMFS_DIR}${rel_link}"
            local link_target
            link_target=$(readlink "$link")

            mkdir -p "$(dirname "$dest_link")"
            ln -snf "$link_target" "$dest_link" 2>/dev/null || true
        fi
    done

    # Find DT_NEEDED shared libraries
    local needed
    needed=$($READELF -d "$file" 2>/dev/null | grep '(NEEDED)' | sed 's/.*\[\(.*\)\]/\1/') || true

    for lib in $needed; do
        # Search for library in TARGET_DIR
        local lib_path
        lib_path=$(find "${TARGET_DIR}/lib" "${TARGET_DIR}/usr/lib" \
            -follow \( -type f -o -type l \) -name "$lib" 2>/dev/null | head -n1)
        if [ -n "$lib_path" ]; then
            copy_with_deps "$lib_path"
        else
            echo "  WARNING: $lib not found in TARGET_DIR"
        fi
    done

    # Copy the ELF interpreter (PT_INTERP) if present
    local interp
    interp=$($READELF -l "$file" 2>/dev/null | \
        sed -n 's/.*Requesting program interpreter: \(.*\)\]/\1/p') || true

    if [ -n "$interp" ]; then
        local interp_path="${TARGET_DIR}${interp}"
        if [ -f "$interp_path" ]; then
            copy_with_deps "$interp_path"
        else
            echo "  WARNING: Interpreter $interp not found at $interp_path"
        fi
    fi
}

echo "Copying shared library dependencies into initramfs..."

# Copy libs for kpartx
for bin in "${INITRAMFS_DIR}/sbin/kpartx" "${INITRAMFS_DIR}/sbin/dmsetup"; do
    if [ -f "$bin" ]; then
        echo "Processing: $(basename "$bin")"
        # Find the original binary in TARGET_DIR to read its deps
        local_name=$(basename "$bin")
        target_bin=$(find "${TARGET_DIR}/sbin" "${TARGET_DIR}/usr/sbin" \
            -name "$local_name" -type f 2>/dev/null | head -n1)
        if [ -n "$target_bin" ]; then
            copy_with_deps "$target_bin"
        else
            echo "  WARNING: $local_name not found in TARGET_DIR, skipping deps"
        fi
    fi
done

echo "Library copy complete."
