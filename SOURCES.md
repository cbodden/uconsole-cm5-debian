# Sources

This file lists where every part of the released image comes from. For the GPL-licensed parts (Linux, U-Boot, and others), it is where to get the corresponding source.

<!-- auto:kernel-heading -->
## Linux kernel: 7.3.11-uconsole (v5 image, release `kernel-7.3.11-uconsole`) and 7.3.8-uconsole (v4 image)

- **Base:** Linux **7.3.11** and **7.3.8** from kernel.org (`https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-<version>.tar.xz`), with the patches and config fragment in [`kernel/`](kernel/).
<!-- /auto:kernel-heading -->
- **Changes on top**, all in [`kernel/`](kernel/):

| File | What it is |
|---|---|
| `patches/panel-cwu50.c` | uConsole CWU50 panel driver (TXW500170B0 + TXW500170B0-BL), from agrucza/tdeval, with a small 7.3 compatibility change |
| `patches/ocp8178_bl.c` | OCP8178 one-wire backlight driver (agrucza) |
| `patches/0001-axp20x_battery-report-full-after-charge-termination.patch` | AXP228 battery status fix (agrucza) |
| `patches/*.dts`, `*.dtsi` | uConsole + Radxa CM5 device trees (tdeval/agrucza) |
| `uconsole.config` | config fragment applied on top of `arm64 defconfig` |
| `config-<version>-uconsole` | the **complete** `.config` of each released kernel (listed below the table) |
| `build-kernel.sh` | how the patches and the fragment are applied, the kernel is built and the update package is made (paths refer to the original build tree) |
| `fetch-kernel.sh` | downloads a kernel tarball and checks it against kernel.org's sha256 list |
| `uconsole-kernel-install` | the on-device tool in every kernel package (install / try / default / list / remove) |

<!-- auto:kernel-configs -->
**Released kernel configs** (the complete `.config` of each): `config-7.3.6-uconsole`, `config-7.3.8-uconsole`, `config-7.3.10-uconsole`, `config-7.3.11-uconsole`.
<!-- /auto:kernel-configs -->

- **Upstream projects:**
  - [agrucza/uconsole-radxa-cm5-mainline](https://github.com/agrucza/uconsole-radxa-cm5-mainline)
  - [tdeval/uconsole-radxa-cm5-mainline](https://github.com/tdeval/uconsole-radxa-cm5-mainline)
- **Licence:** GPL-2.0+ (the device trees are GPL-2.0+ OR MIT).

## Device trees used at boot: [`dtb/`](dtb/)

These are tdeval's mainline-7.2.3 release DTB (`rk3588s-radxa-cm5-uconsole.dtb`), modified with `fdtput`. The exact changes are in [`dtb/README.md`](dtb/README.md). The boot default is `uconsole-aio-quiet-nopcie.dtb`.

## Bootloader

The first 32 MiB of the image (GPT, loader at sector 64, an empty vfat `config` partition) come unchanged from the community **Arch Linux uConsole image (v2)** for the Radxa CM5. They contain:
- Rockchip's binary **DDR init v1.16** and **BL31 v1.45** (from [rockchip-linux/rkbin](https://github.com/rockchip-linux/rkbin))
- Radxa's **U-Boot 2017.09** (`rknext` branch, source at [radxa/u-boot](https://github.com/radxa/u-boot))

## Userspace

- **Debian 13 (trixie) arm64**, built with `mmdebstrap`. Source for every Debian package is available from Debian (`apt-get source <package>`, or <https://sources.debian.org>).
  - This includes KDE Plasma 6.3, SDDM, PowerDevil, gqrx, gpsd, Firefox ESR, NetworkManager and BlueZ.
- **SDR++:** Debian trixie-backports (`sdrpp`).
- **readsb 3.16.23** and **tar1090:** [wiedehopf/readsb](https://github.com/wiedehopf/readsb) and [wiedehopf/tar1090](https://github.com/wiedehopf/tar1090), installed with wiedehopf's official install scripts.
- **meshtasticd 2.7.26 (beta):** Meshtastic's Debian 13 repository on the openSUSE Build Service (`network:Meshtastic:beta`); source at [meshtastic/firmware](https://github.com/meshtastic/firmware).
- **mesh-deck 0.4** (v5; GPL-3): from ak-rex's ClockworkPi apt repository ([ak-rex/ClockworkPi-apt](https://github.com/ak-rex/ClockworkPi-apt)); source at [ak-rex/mesh-deck](https://github.com/ak-rex/mesh-deck). v4 had **meshtastic-mui 1.16** from the same repository instead.
- **fonts-font-awesome** (v5): Debian, for the sway session's waybar icons.
- **PyGPSClient 1.8.3:** PyPI ([semuconsulting/PyGPSClient](https://github.com/semuconsulting/PyGPSClient)), in a venv at `/opt/pygpsclient`.
- **Small uConsole scripts and units in the image:**
  - `aio` (AIO power rails), `battery-guard`, the AXP power-off hook, `display-kick`, `tar1090-launch`
  - based on agrucza/tdeval's runtime files; installed as plain scripts in `/usr/local` and `/etc`
