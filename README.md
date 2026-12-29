# Debian 13 + mainline Linux 7.3 on a uConsole with a Radxa CM5, the new (Dec-2025) panel and the HackerGadgets AIO v2

After none of the published images worked on my uConsole (a Radxa CM5 on the HackerGadgets adapter, with the newer panel), I put together a Debian 13 (trixie) install on the CM5's **eMMC**. It runs a **mainline 7.3.11 kernel**, KDE Plasma, and the usual radio apps. This post covers the hardware, everything that was changed or patched, what works and what doesn't, and how to flash it.

> **Image download:** [uconsole-cm5-debian13-generic-20261229-v5.img.xz](https://github.com/cbodden/uconsole-cm5-debian/releases/download/image-20261229-v5/uconsole-cm5-debian13-generic-20261229-v5.img.xz) (release [image-20261229-v5](https://github.com/cbodden/uconsole-cm5-debian/releases/tag/image-20261229-v5)) (~866 MB xz, ~5.4 GB raw; the root partition grows to the full eMMC on first boot)
> sha256: `ec3c17717a2a6f891bd5452d20f289ac46be639097362c78a2bcd3cd190ef9a1`
>
> The previous image (v4, Linux 7.3.8) stays on the [releases page](https://github.com/cbodden/uconsole-cm5-debian/releases) as a fallback.

---

## Hardware

| Part | Details |
|---|---|
| Device | ClockworkPi uConsole |
| Compute module | **Radxa CM5 v2.21**: RK3588S2, **32 GB RAM**, **256 GB eMMC** (Samsung) |
| Adapter | **HackerGadgets Radxa CM5 adapter board** (with the Maskrom slide switch and the "Flash" USB-C port) |
| Display | **TXW500170B0-BL**, the Dec-2025 panel revision (the original TXW500170B0 is detected too) |
| Expansion | **HackerGadgets AIO v2**: u-blox GPS, PCF85063A RTC, RTL-SDR (R820T), USB hub, RJ45, LoRa SX1262 |
| Wi-Fi / Bluetooth | **HackerGadgets AC1200 USB-C card**, a MediaTek **MT7921AU** (`0e8d:7961`) |
| Power | the stock 2× 18650 battery setup (see the caveat about batteries below) |
| Fan | none |

---

## OS, kernel and patches

### Base system

- **Debian 13.8 (trixie) arm64**, built from scratch with `mmdebstrap`. There are no Radxa or ClockworkPi vendor packages.
- **Kernel: Linux 7.3.11**, mainline stable, with no BSP kernel.
- Desktop: **KDE Plasma 6.3.6 (Wayland)** with SDDM 0.21 (Wayland greeter); **sway** is also installed. Mesa 25.0.7 with **panthor** gives the Mali-G610 GPU acceleration.

### Bootloader

- The Rockchip BSP **U-Boot 2017.09** (DDR init v1.16, BL31 v1.45). I took its first 32 MiB, unchanged, from the community **Arch Linux v2 uConsole image**: it was the only loader that reliably booted this CM5 from eMMC.
- **Boot setup:** U-Boot reads `/boot/extlinux/extlinux.conf` from the root partition. That partition's GPT type has to be **"EFI System"**, which this U-Boot treats as bootable.

Two things I learned the hard way. Each one alone gives a **black screen with a solid blue LED**:
  1. **`/boot` must not contain sparse files.** `mkfs.ext4 -d` stores runs of zero blocks as holes, and this old U-Boot can't load a kernel with holes. The fix is to rewrite `/boot` with real blocks.
  2. **Keep `extlinux.conf` plain:** `default`, `label`, `menu label`, `kernel`, `fdt` and `append`. A config with `timeout 0` / `menu title` lines did not boot.

### Kernel patches

All of these come from **agrucza/uconsole-radxa-cm5-mainline** (a fork of **tdeval/uconsole-radxa-cm5-mainline**). Many thanks to both.

| Patch | Purpose |
|---|---|
| `panel-cwu50.c` | uConsole panel driver with new-panel detection and init sequence; I ported it to 7.3 (`drm_of_get_panel_orientation` rename) |
| `ocp8178_bl.c` | OCP8178 one-wire backlight driver: **31 brightness levels** |
| axp20x battery patch | the AXP228 reports "Full" after charge termination |
| uConsole DTS | the uConsole carrier device tree for the Radxa CM5 |
| kernel config fragment | the display chain built in, AXP228, PCIe, RTW88/RTW89/MT76 USB Wi-Fi, zram with zstd, and more |

### Device-tree changes

The base is tdeval's mainline-7.2.3 DTB, patched with `fdtput`:

| Change | Effect |
|---|---|
| backlight → `orientchip,ocp8178` | 31-level brightness instead of on/off |
| `uart2` on `uart2m0` pins | AIO GPS on `/dev/ttyS2` (9600 baud) |
| `i2c7` on `i2c7m2` + `pcf85063a@51` | AIO RTC on `/dev/rtc0` |
| UART4 console off + GPIO hog holding **PA_EN** low | stops the speaker amplifier hissing (PA_EN shares the UART4 TX pin) |
| PCIe controller disabled | nothing uses it on this unit, and its suspend path hangs |

### System fixes and configuration

- **Display-kick service:** cycles the DSI output once at boot, working around the first-enable bug in mainline `dw-mipi-dsi2`.
- **`aio` tool + service:** switches the AIO v2 power rails (GPS, LoRa, SDR, USB) and turns USB on at boot.
- **AXP228 power hook:** cuts the power rails on power-off.
- **Battery:**
  - a low-battery guard that shuts down cleanly at 3.50 V
  - the charge LED follows the charger
- **zram swap** using zstd.
- **Plasma:** display scale set to 1.0 (KWin auto-picked 1.95, which makes everything huge on the 5" screen).
- **Suspend:**
  - masked (see "Not working"); in Plasma a short press of the power button opens the logout dialog
- **PowerDevil** (Plasma's power manager, not pulled in by `kde-plasma-desktop`): makes the brightness keys and the tray slider work; set to never auto-suspend.
  - long press = power off

---

## Installed software

| App | Version | Source |
|---|---|---|
| gqrx | 2.17.6 | Debian |
| SDR++ | git 2026-05-20 | Debian trixie-backports |
| readsb | 3.16.23 | wiedehopf (Debian's trixie build has **no RTL-SDR input**) |
| tar1090 | 3.14.1829 | wiedehopf installer, served by lighttpd |
| PyGPSClient | 1.8.3 | PyPI, in its own venv |
| meshtasticd | 2.7.26 beta | Meshtastic OBS repo (Debian 13) |
| Mesh Deck | 0.4 | ak-rex's ClockworkPi apt repo (pinned so only `mesh-deck` comes from it) |
| gpsd | 3.25 | Debian (on `/dev/ttyS2`, starts at boot) |
| Firefox ESR | 153.9 | Debian |
| NetworkManager, BlueZ, chrony | | Debian |

All the apps are in the Plasma app menu. The **tar1090** menu entry starts `readsb`, opens the map in Firefox, and stops `readsb` again when Firefox closes, so the one RTL-SDR stays free for gqrx and SDR++ the rest of the time.

---

## What works

- **Display:** the new panel, right way up, Plasma at scale 1.0, 31-level brightness (keyboard keys and tray slider).
- **HDMI:** a TV is detected, and Plasma uses it as a second, extended screen (not mirrored). Rearrange or mirror it in System Settings → Display. **HDMI audio works too.**
- **Keyboard and trackball.**
- **GPU acceleration** (panthor + Mesa).
- **AIO v2:**
  - GPS: gpsd gets NMEA, the receiver is a u-blox
  - RTC
  - RTL-SDR: R820T tuner detected, readsb decodes, and tar1090 serves its map
  - USB hub
  - RJ45 Ethernet (gigabit)
- **Wi-Fi:** 2.4 and 5 GHz on the MT7921AU.
- **Bluetooth:** scans and pairs.
- **Battery:** charging, the charge LED, the low-voltage guard, and full power-off.
- **zram swap** (zstd).
- **gqrx, SDR++, tar1090, PyGPSClient:** these start.
- **Mesh Deck:** starts and shows "no radio" until the AIO LoRa radio works (see LoRa below) or a USB LoRa board (ESP32-S3 + SX1262) is plugged in. It replaced Meshtastic MUI in v5, after ak-rex removed MUI from his repo.

## What doesn't work (yet)

- **Suspend.** Deep suspend (`mem`) hangs in the kernel's lowest suspend stage. As far as I can tell, RK3588 deep suspend isn't supported in mainline yet. s2idle resumed once in testing, but via the power button the display doesn't come back and the system then dies. So **suspend is disabled**; in Plasma the power button opens the logout dialog instead.
- **Hardware long-press power-off.** Holding the power button doesn't force it off, even with the AXP228 set to a 4 s hold. If it ever hangs, you have to pull the batteries and the charger.
- **LoRa (AIO v2).** On a Radxa CM5 the SX1262's MISO line lands on a module pin the CM5 doesn't connect, so it needs the **one-wire mod** (MISO pad → TP2) and a device tree with a bit-banged SPI bus. `meshtasticd` is installed and **disabled**, with the CM5 config ready in `/etc/meshtasticd/config.d/aio-v2-lora.yaml`.
- **Built-in speaker and headphone jack.** The Radxa CM5 has no analog audio codec, so the only sound output is HDMI audio, which works.
- **The clock after pulling the batteries.** The AIO's RTC has no backup cell. Until chrony syncs (a few seconds after the network comes up), the clock is wrong and HTTPS fails with "certificate is not yet valid".
- **SD-card boot.** It never worked on this setup, so this is an **eMMC** install only.

### Caveats

- **Keep the batteries in.** On the charger alone, the board browns out and resets under load, for example when logging in to Plasma.
- **The first mainline boot after another OS** may show a black screen. A true cold start (batteries and charger out for 30 s) fixes it: the AXP power chip needs it.

---

## How to flash (eMMC, over USB)

**You need:**
- A Linux PC with **`rkdeveloptool`**.
- The RK3588 USB loader `rk3588_loader_v1.24.114.bin`. Build it from rkbin with `tools/boot_merger RKBOOT/RK3588MINIALL.ini`.
- A **USB-A to USB-C** cable: on a USB-C host port, `rkdeveloptool db` hangs.
- Charged batteries in the uConsole.

**Steps:**
1. Decompress the image. `rkdeveloptool` needs the raw file:
   ```
   xz -dk uconsole-cm5-debian13-generic-20261229-v5.img.xz
   ```
2. Power off. Set the **Maskrom switch on the HackerGadgets adapter to ON**. Don't use the button on the CM5 itself.
3. Connect the adapter's **Flash** USB-C port to the PC's USB-A port, then power on. `lsusb` should show `2207:350b`.
4. Run these, sending `db` **only once** per power-on (a second one hangs):
   ```
   sudo rkdeveloptool db rk3588_loader_v1.24.114.bin
   sudo rkdeveloptool rfi
   sudo rkdeveloptool wl 0 uconsole-cm5-debian13-generic-20261229-v5.img
   sudo rkdeveloptool rd
   ```
   `rfi` should show the eMMC.
5. Set the Maskrom switch back to **OFF**, unplug USB, and power on. **Don't skip the switch:** left ON, the uConsole boots straight back into Maskrom mode, which looks like a failed flash (black screen, solid blue LED).

**First boot:**
- The blue LED starts blinking, and the root partition grows to fill the eMMC.
- SDDM shows the login screen. Log in as **`uconsole` / `uconsole`** in the **Plasma (Wayland)** session, then change the password.
- Connect Wi-Fi from the network icon in the panel, or with `nmtui`.
- The clock corrects itself once chrony reaches an NTP server: the image sets `makestep 1 -1`, so even a clock that's months off is stepped. When `chronyc tracking` shows `Leap status : Normal`, run `sudo hwclock -w` to store the time in the AIO RTC.
- **Network blocks public NTP?** Point chrony at your own time server (replace the example address):
  ```sh
  echo 'server 192.0.2.10 iburst' | sudo tee /etc/chrony/sources.d/local.sources
  sudo chronyc reload sources
  ```
  Keep comments on their own lines: chrony silently skips a `server` line with a comment after it.

**Useful commands:**
- `sudo aio status` shows the AIO power rails; switch them with `sudo aio gps|sdr|lora on|off`.
- PyGPSClient: connect to gpsd at `localhost:2947`.

<!-- auto:kernel-line link=docs/INSTALL.md#updating-the-kernel -->
**Kernel updates:** newer kernels install on a running uConsole without reflashing. You test-boot each one once before it becomes the default. The current update is **7.3.11** (v5 ships 7.3.11 and v4 ships 7.3.8); see [Updating the kernel](docs/INSTALL.md#updating-the-kernel).
<!-- /auto:kernel-line -->

---

**Credits:**
- **tdeval** and **agrucza**: the mainline uConsole CM5 work (panel, backlight, battery, device trees, and a lot of documentation of the hardware's quirks).
- **ak-rex**: the ClockworkPi apt repo and Mesh Deck.
- **wiedehopf**: readsb and tar1090.
- **HackerGadgets**: the adapter and the AIO board.

Questions and test reports welcome, especially from anyone who has done the **LoRa wire mod** on a CM5.

---

## This repository

| Path | Contents |
|---|---|
| [Releases](https://github.com/cbodden/uconsole-cm5-debian/releases) | the image (`.img.xz`) and its `.sha256`, plus kernel updates (`kernel-<version>`) |
| [docs/INSTALL.md](docs/INSTALL.md) | download, verify and flash, step by step; [updating the kernel](docs/INSTALL.md#updating-the-kernel) without reflashing |
| [SOURCES.md](SOURCES.md) | where every part of the image comes from, including GPL source |
| [kernel/](kernel/) | kernel patches, device-tree sources, config fragment and the full `.config` of the released kernel |
| [dtb/](dtb/) | the device trees the image boots with, and how they were made |
