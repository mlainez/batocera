#!/bin/sh
# RAUC custom bootloader backend for lk2nd with U-Boot environment support
#
# lk2nd reads BOOT_ORDER, BOOT_A_LEFT, BOOT_B_LEFT from a U-Boot env blob
# at raw offset 0x10000 in mmcblk0p20. This script bridges RAUC's bootloader
# API to those variables via fw_printenv/fw_setenv.

set -e

# Disable terminal color codes
export TERM=dumb
export NO_COLOR=1

# --- Helpers ---

uboot_env_get() {
    fw_printenv -n "$1" 2>/dev/null || echo ""
}

uboot_env_set() {
    fw_setenv "$1" "$2"
}

get_booted_slot() {
    local root_dev
    root_dev=$(awk '$2 == "/" {print $1}' /proc/mounts)
    case "$root_dev" in
        */dev/mmcblk0p20p5|*/dev/mapper/mmcblk0p20p5) echo "A" ;;
        */dev/mmcblk0p20p6|*/dev/mapper/mmcblk0p20p6) echo "B" ;;
        *) echo "unknown" ;;
    esac
}

ensure_env_defaults() {
    local order
    order=$(uboot_env_get BOOT_ORDER)
    if [ -z "$order" ]; then
        fw_setenv BOOT_ORDER "A B" 2>/dev/null || true
        fw_setenv BOOT_A_LEFT "3"  2>/dev/null || true
        fw_setenv BOOT_B_LEFT "0"  2>/dev/null || true
    fi
}

# --- RAUC bootloader backend commands ---

case "$1" in
    get-primary)
        ensure_env_defaults
        BOOT_ORDER=$(uboot_env_get BOOT_ORDER)
        if [ -n "$BOOT_ORDER" ]; then
            echo "$BOOT_ORDER" | awk '{print $1}'
        else
            echo "A"
        fi
        ;;

    set-primary)
        ensure_env_defaults
        SLOT="$2"
        case "$SLOT" in
            A)
                uboot_env_set BOOT_ORDER "A B"
                uboot_env_set BOOT_A_LEFT "3"
                ;;
            B)
                uboot_env_set BOOT_ORDER "B A"
                uboot_env_set BOOT_B_LEFT "3"
                ;;
            *)
                echo "ERROR: Invalid slot: $SLOT" >&2
                exit 1
                ;;
        esac
        ;;

    get-state)
        ensure_env_defaults
        SLOT="$2"
        LEFT=$(uboot_env_get "BOOT_${SLOT}_LEFT")
        if [ -z "$LEFT" ] || [ "$LEFT" -eq 0 ] 2>/dev/null; then
            echo "bad"
        elif [ "$LEFT" -eq 3 ] 2>/dev/null; then
            echo "good"
        else
            echo "$LEFT"
        fi
        ;;

    set-state)
        ensure_env_defaults
        SLOT="$2"
        STATE="$3"
        case "$STATE" in
            good) uboot_env_set "BOOT_${SLOT}_LEFT" "3" ;;
            bad)  uboot_env_set "BOOT_${SLOT}_LEFT" "0" ;;
            [0-9]*) uboot_env_set "BOOT_${SLOT}_LEFT" "$STATE" ;;
            *)
                echo "ERROR: Invalid state: $STATE" >&2
                exit 1
                ;;
        esac
        ;;

    get-booted-slot)
        get_booted_slot
        ;;

    *)
        echo "ERROR: Unknown command: $1" >&2
        echo "Usage: $0 {get-primary|set-primary|get-state|set-state|get-booted-slot}" >&2
        exit 1
        ;;
esac
