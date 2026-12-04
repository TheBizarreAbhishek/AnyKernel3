### AnyKernel3 Ramdisk Mod Script
## Bizarre Kernel for Galaxy M35/A35 (s5e8835)
## by TheBizarreAbhishek

### AnyKernel setup
properties() { '
kernel.string=Bizarre Kernel by TheBizarreAbhishek
do.devicecheck=0
do.modules=1
do.systemless=1
do.cleanup=1
do.cleanuponabort=0
device.name1=
device.name2=
device.name3=
device.name4=
device.name5=
supported.versions=
supported.patchlevels=
supported.vendorpatchlevels=
'; } # end properties

### AnyKernel install
## boot shell variables
BLOCK=boot;
IS_SLOT_DEVICE=auto;
RAMDISK_COMPRESSION=auto;
PATCH_VBMETA_FLAG=auto;
NO_MAGISK_CHECK=1;

# import functions/variables and setup patching (DO NOT REMOVE)
. tools/ak3-core.sh

ui_print " "
ui_print "****************************************"
ui_print "*      Bizarre Kernel | s5e8835        *"
ui_print "*      by Abhishek Babu                *"
ui_print "****************************************"
ui_print " "

ui_print "- Preparing installation environment..."
split_boot

if [ -f "split_img/ramdisk.cpio" ]; then
    ui_print "- Unpacking ramdisk..."
    unpack_ramdisk
    ui_print "- Writing new kernel Image..."
    write_boot
else
    ui_print "- Flashing kernel Image..."
    flash_boot
fi

# Patch vendor_boot Mali KMD if multi-version Mali modules are packaged
MOD_DIR="$AKHOME/modules/system/vendor/lib/modules"
if [ -f "$MOD_DIR/mali_kbase_r38p1.ko" ]; then
    MALI_VER="r38p1"
    GPU_MOD="/data/adb/modules/exynos_valhall_gpudriver"
    if [ -f "$GPU_MOD/module.prop" ] && [ ! -f "$GPU_MOD/disable" ] && [ ! -f "$GPU_MOD/remove" ]; then
        DRV_VER=$(grep -m1 "^driverVersion=" "$GPU_MOD/module.prop" | cut -d= -f2 | tr -d '[:space:]')
        if [ -n "$DRV_VER" ] && [ -f "$MOD_DIR/mali_kbase_${DRV_VER}.ko" ]; then
            MALI_VER="$DRV_VER"
        fi
    fi

    VB_BLOCK=""
    for cand in "/dev/block/by-name/vendor_boot${SLOT}" "/dev/block/by-name/vendor_boot"; do
        if [ -e "$cand" ]; then
            VB_BLOCK="$cand"
            break
        fi
    done

    if [ -n "$VB_BLOCK" ] && [ -f "$MOD_DIR/mali_kbase_${MALI_VER}.ko" ]; then
        ui_print "- Updating vendor_boot Mali KMD ($MALI_VER)..."
        VB_WORK="$AKHOME/vb_work"
        rm -rf "$VB_WORK" && mkdir -p "$VB_WORK"
        (
            cd "$VB_WORK" || exit 1
            dd if="$VB_BLOCK" of=vendor_boot.img bs=4096 2>/dev/null
            $BIN/magiskboot unpack vendor_boot.img >/dev/null 2>&1
            rc=$?
            if [ $rc -ne 0 ] && [ $rc -ne 2 ] && [ $rc -ne 3 ]; then
                ui_print "! Warning: vendor_boot unpack failed (rc=$rc), skipping"
                exit 1
            fi
            CPIO_TARGET=""
            for cpio_f in vendor_ramdisk/dlkm.cpio vendor_ramdisk/*.cpio ramdisk.cpio; do
                if [ -f "$cpio_f" ] && $BIN/magiskboot cpio "$cpio_f" "exists lib/modules/mali_kbase.ko" 2>/dev/null; then
                    CPIO_TARGET="$cpio_f"
                    break
                fi
            done
            if [ -z "$CPIO_TARGET" ]; then
                ui_print "! Warning: mali_kbase.ko not found in vendor_boot, skipping"
                exit 1
            fi
            $BIN/magiskboot cpio "$CPIO_TARGET" "add 0644 lib/modules/mali_kbase.ko $MOD_DIR/mali_kbase_${MALI_VER}.ko" >/dev/null 2>&1 || exit 1
            $BIN/magiskboot repack vendor_boot.img new-vendor_boot.img >/dev/null 2>&1 || exit 1
            if [ -s new-vendor_boot.img ]; then
                PART_SZ=$(blockdev --getsize64 "$VB_BLOCK" 2>/dev/null || echo 33554432)
                IMG_SZ=$(wc -c < new-vendor_boot.img)
                if [ "$IMG_SZ" -le "$PART_SZ" ]; then
                    dd if=new-vendor_boot.img of="$VB_BLOCK" bs=4096 2>/dev/null && sync
                    ui_print "- vendor_boot Mali KMD updated to $MALI_VER!"
                    mkdir -p "$AKHOME/modules/mali_kmd"
                    mv -f "$MOD_DIR"/mali_kbase_r*.ko "$AKHOME/modules/mali_kmd/" 2>/dev/null
                    rm -f "$MOD_DIR"/mali_kbase.ko
                    cp -f "$BIN/magiskboot" "$AKHOME/modules/mali_kmd/magiskboot" 2>/dev/null
                    chmod 755 "$AKHOME/modules/mali_kmd/magiskboot" 2>/dev/null
                else
                    ui_print "! Warning: repacked vendor_boot ($IMG_SZ) > partition ($PART_SZ), skipping"
                fi
            fi
        )
        rm -rf "$VB_WORK"
    fi
fi

ui_print " "
ui_print "Done! Reboot to enjoy Bizarre Kernel!"
ui_print " "
