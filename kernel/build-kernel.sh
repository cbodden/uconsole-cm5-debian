#!/usr/bin/env bash
# Builds Linux $KVER with the uConsole panel/backlight/battery patches and DTSs.
# Output: $OUT/kernel/{Image,dtbs/,modules/lib/modules/<rel>}
source "$(dirname "$0")/env.sh"
K="$SRC/linux-$KVER"
P="$TOP/kernel/patches"
DTSDIR="$K/arch/arm64/boot/dts/rockchip"

# --- apply additions (idempotent) ---
cp "$P/panel-cwu50.c" "$K/drivers/gpu/drm/panel/"
if ! grep -q DRM_PANEL_CLOCKWORKPI_CWU50 "$K/drivers/gpu/drm/panel/Kconfig"; then
	cat >> "$K/drivers/gpu/drm/panel/Kconfig" <<'KC'

config DRM_PANEL_CLOCKWORKPI_CWU50
	tristate "ClockworkPi uConsole CWU50 panel (JD9365DA-H3)"
	depends on OF
	depends on DRM_MIPI_DSI
	depends on BACKLIGHT_CLASS_DEVICE
	depends on REGULATOR
	help
	  ClockworkPi uConsole 5" 720x1280 DSI panel.
	  Supports TXW500170B0 and TXW500170B0-BL (Dec 2025+).
KC
	echo 'obj-$(CONFIG_DRM_PANEL_CLOCKWORKPI_CWU50) += panel-cwu50.o' >> "$K/drivers/gpu/drm/panel/Makefile"
fi
cp "$P/ocp8178_bl.c" "$K/drivers/video/backlight/"
if ! grep -q BACKLIGHT_OCP8178 "$K/drivers/video/backlight/Kconfig"; then
	sed -i '/^endif # BACKLIGHT_CLASS_DEVICE/i \
config BACKLIGHT_OCP8178\n\ttristate "Orient-Chip OCP8178 one-wire backlight (ClockworkPi uConsole)"\n\tdepends on GPIOLIB \&\& OF\n\thelp\n\t  32-level brightness control for the OCP8178 LED driver on the\n\t  ClockworkPi uConsole mainboard, over its single EN line.\n' \
		"$K/drivers/video/backlight/Kconfig"
	echo 'obj-$(CONFIG_BACKLIGHT_OCP8178)	+= ocp8178_bl.o' >> "$K/drivers/video/backlight/Makefile"
fi
[ "$(grep -c '^config BACKLIGHT_OCP8178' "$K/drivers/video/backlight/Kconfig")" = 1 ]
if ! grep -q 'charge-termination\|report-full' "$K/.uconsole-patched" 2>/dev/null; then
	patch -d "$K" -p1 --forward < "$P/0001-axp20x_battery-report-full-after-charge-termination.patch"
	echo report-full > "$K/.uconsole-patched"
fi
cp "$P"/*.dts "$P"/*.dtsi "$DTSDIR/"
for d in rk3588s-radxa-cm5-uconsole rk3588s-radxa-cm5-uconsole-aio rk3588s-radxa-cm5-uconsole-aio-lora rk3588s-radxa-cm5-uconsole-aio-std; do
	grep -q "+= $d.dtb" "$DTSDIR/Makefile" || echo "dtb-\$(CONFIG_ARCH_ROCKCHIP) += $d.dtb" >> "$DTSDIR/Makefile"
done

# --- configure ---
cd "$K"
make defconfig >/dev/null
scripts/kconfig/merge_config.sh -m .config "$TOP/kernel/uconsole.config" >/dev/null
make olddefconfig >/dev/null
fail=0
while IFS= read -r line; do
	case "$line" in CONFIG_*=*) sym="${line%%=*}"; grep -qx "$line" .config || { echo "config mismatch: want $line, got: $(grep "^$sym=" .config || echo unset)"; fail=1; } ;; esac
done < "$TOP/kernel/uconsole.config"
[ "$fail" = 0 ] || { echo "(mismatches above; critical ones abort)"; for s in DRM_PANEL_CLOCKWORKPI_CWU50 BACKLIGHT_OCP8178 ROCKCHIP_DW_MIPI_DSI2 MFD_AXP20X_I2C MMC_DW_ROCKCHIP RTC_DRV_PCF85063; do grep -q "^CONFIG_$s=y" .config || { echo "FATAL: $s"; exit 1; }; done; }

# --- build ---
# Neutral identity in the version banner (uname -v, dmesg): published kernels must not carry the build host's
# user/host names. Override by exporting KBUILD_BUILD_USER / KBUILD_BUILD_HOST.
export KBUILD_BUILD_USER="${KBUILD_BUILD_USER:-builder}" KBUILD_BUILD_HOST="${KBUILD_BUILD_HOST:-uconsole-cm5}"
make -j"$JOBS" Image modules dtbs >"$OUT/kernel.log" 2>&1 || { grep -E 'error|Error' "$OUT/kernel.log" | head -30; exit 1; }
KREL="$(cat include/config/kernel.release)"
rm -rf "$OUT/kernel"; mkdir -p "$OUT/kernel/dtbs"
cp arch/arm64/boot/Image "$OUT/kernel/"
cp arch/arm64/boot/dts/rockchip/rk3588s-radxa-cm5-uconsole*.dtb "$OUT/kernel/dtbs/"
make -j"$JOBS" modules_install INSTALL_MOD_PATH="$OUT/kernel/modules" INSTALL_MOD_STRIP=1 >/dev/null
rm -f "$OUT/kernel/modules/lib/modules/$KREL/build"
cp .config "$OUT/kernel/config-$KREL"
echo "$KREL" > "$OUT/kernel/release"
echo "built $KREL"; ls "$OUT/kernel/dtbs"

# --- update package for running units: $OUT/kernel-$KREL.tar.xz ---
# Contents use the on-device paths; install with: uconsole-kernel-install install kernel-$KREL.tar.xz
# The DTBs the image boots are the proven tdeval-7.2.3 + fdtput ones (rootfs/arch-mainline/), next to the
# kernel-built ones, in /boot/dtbs/$KREL/.
PK="$OUT/kernel-pkg"
rm -rf "$PK"; mkdir -p "$PK/boot/dtbs/$KREL" "$PK/usr/lib/modules" "$PK/usr/local/sbin"
cp "$OUT/kernel/Image" "$PK/boot/Image-$KREL"
cp "$OUT/kernel/config-$KREL" "$PK/boot/"
cp "$OUT"/kernel/dtbs/*.dtb "$TOP"/rootfs/arch-mainline/*.dtb "$PK/boot/dtbs/$KREL/"
cp -a "$OUT/kernel/modules/lib/modules/$KREL" "$PK/usr/lib/modules/"
install -m755 "$TOP/rootfs/overlay/usr/local/sbin/uconsole-kernel-install" "$PK/usr/local/sbin/"
echo "$KREL" > "$PK/RELEASE"
tar -C "$PK" --owner=0 --group=0 --numeric-owner --sort=name -cf - . | xz -T0 -6 > "$OUT/kernel-$KREL.tar.xz"
(cd "$OUT" && sha256sum "kernel-$KREL.tar.xz" > "kernel-$KREL.tar.xz.sha256")
rm -rf "$PK"
ls -l "$OUT/kernel-$KREL.tar.xz"
