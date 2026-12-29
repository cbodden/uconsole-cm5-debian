# Installing the image on a uConsole (Radxa CM5)

The image goes onto the **CM5's eMMC**. Booting from the SD card never worked on this hardware.

**Requirements:** a Radxa CM5 on the **HackerGadgets CM5 adapter** in a ClockworkPi uConsole. The image is built for the Dec-2025 TXW500170B0-BL panel and the HackerGadgets AIO v2; the original panel is detected too. **Flashing overwrites the whole eMMC.**

## Get the image

The current image is **v5** (Linux 7.3.11). The previous one, **v4** (Linux 7.3.8), stays on the [releases page](https://github.com/cbodden/uconsole-cm5-debian/releases) as a fallback.

```sh
wget https://github.com/cbodden/uconsole-cm5-debian/releases/download/image-20261229-v5/uconsole-cm5-debian13-generic-20261229-v5.img.xz
wget https://github.com/cbodden/uconsole-cm5-debian/releases/download/image-20261229-v5/uconsole-cm5-debian13-generic-20261229-v5.img.xz.sha256
sha256sum -c uconsole-cm5-debian13-generic-20261229-v5.img.xz.sha256
xz -dk uconsole-cm5-debian13-generic-20261229-v5.img.xz      # rkdeveloptool needs the raw .img
```

## What you need

- A Linux PC with [`rkdeveloptool`](https://github.com/rockchip-linux/rkdeveloptool).
- The RK3588 USB loader. Build it from [rkbin](https://github.com/rockchip-linux/rkbin):
  ```sh
  tools/boot_merger RKBOOT/RK3588MINIALL.ini      # -> rk3588_loader_v1.24.114.bin
  ```
- A **USB-A to USB-C** cable. On a USB-C host port, `rkdeveloptool db` hangs.
- Charged batteries in the uConsole.

## Flash the eMMC

1. Power off the uConsole. Set the **Maskrom switch** on the HackerGadgets adapter to **ON**. Don't use the button on the CM5 module.
2. Connect the adapter's **Flash** USB-C port to the PC's USB-A port, then power on. `lsusb` should show `2207:350b`.
3. Load the USB loader **once** (a second `db` in the same session hangs), then write and reset:
   ```sh
   sudo rkdeveloptool db rk3588_loader_v1.24.114.bin
   sudo rkdeveloptool rfi                                   # should report the eMMC
   sudo rkdeveloptool wl 0 uconsole-cm5-debian13-generic-20261229-v5.img
   sudo rkdeveloptool rd
   ```
4. Set the Maskrom switch back to **OFF**, unplug USB, and power on. **Don't skip the switch:** left ON, the uConsole boots straight back into Maskrom mode, which looks like a failed flash (black screen, solid blue LED).

## First boot

- The **blue LED blinks** once Linux is running. A solid LED means it stopped before the kernel started.
- The first boot grows the root partition to the full eMMC and creates SSH host keys.
- **SDDM** shows the login screen. Log in as `uconsole` / `uconsole`, pick the **Plasma (Wayland)** session, and **change the password**.
- **Wi-Fi:** use the network applet in the panel, or `nmtui`.
- **Clock:** the AIO RTC has no backup cell. After the batteries have been out, the clock is wrong until chrony syncs, a few seconds after the network comes up, and HTTPS fails in that window. Then run `sudo hwclock -w` to store the time.
  - After a flash the clock starts at **13 Apr 2026**. The image sets `makestep 1 -1` (`/etc/chrony/conf.d/uconsole-makestep.conf`), so chrony steps the clock as soon as it reaches an NTP server, however far off it is. Wait for `chronyc tracking` to show `Leap status : Normal` before running `sudo hwclock -w`.
  - **Upgrading from v2?** v2 lacked that file. On a v2 install, create it once:
    ```sh
    echo 'makestep 1 -1' | sudo tee /etc/chrony/conf.d/uconsole-makestep.conf
    sudo systemctl restart chrony
    ```
- **Network blocks public NTP?** Point chrony at your own time server (replace the example address); the file survives reboots:
  ```sh
  echo 'server 192.0.2.10 iburst' | sudo tee /etc/chrony/sources.d/local.sources
  sudo chronyc reload sources
  ```
  Keep comments on their own lines: chrony silently skips a `server` line with a comment after it.
- **Black screen on the first boot after another OS:** do a true cold start (batteries and charger out for 30 s). The AXP power chip sometimes needs that.
- **Keep the batteries in.** On the charger alone, the board browns out under load.

## Apps

| App | Notes |
|---|---|
| gqrx, SDR++ | use the AIO RTL-SDR directly |
| tar1090 (ADS-B map) | the menu entry starts `readsb`, opens Firefox, and stops `readsb` when Firefox closes |
| PyGPSClient | connect to gpsd at `localhost:2947` (gpsd already owns `/dev/ttyS2`) |
| Mesh Deck | Meshtastic + MeshCore client that runs the LoRa radio itself (the AIO radio after the wire mod, or an ESP32-S3 + SX1262 board on USB); shows "no radio" otherwise. Don't run it while `meshtasticd` is running |
| meshtasticd | `meshtasticd` is **disabled** until the AIO LoRa MISO wire mod is done; the config is in `/etc/meshtasticd/config.d/aio-v2-lora.yaml` |

**AIO power rails:** `sudo aio status` shows them; switch with `sudo aio gps|sdr|lora on|off`.

## Updating the kernel

Kernel updates install on a running uConsole; no reflash, and your files and settings stay. Each update is a release named `kernel-<version>`, with a `kernel-<version>.tar.xz` package. It contains the kernel, its modules, the device trees and the `uconsole-kernel-install` tool.

<!-- auto:kernel-update -->
**Current kernel update:** [kernel-7.3.11-uconsole](https://github.com/cbodden/uconsole-cm5-debian/releases/tag/kernel-7.3.11-uconsole). It's for v4 installs (which ship 7.3.8). v5 already ships 7.3.11 or newer, so you don't need it there.

```sh
# once, on images up to v3: the kexec tool for the one-time test boot
sudo apt-get update && sudo apt-get install -y kexec-tools

cd /var/tmp
wget https://github.com/cbodden/uconsole-cm5-debian/releases/download/kernel-7.3.11-uconsole/kernel-7.3.11-uconsole.tar.xz
wget https://github.com/cbodden/uconsole-cm5-debian/releases/download/kernel-7.3.11-uconsole/kernel-7.3.11-uconsole.tar.xz.sha256
sha256sum -c kernel-7.3.11-uconsole.tar.xz.sha256

# images up to v3 don't have the tool yet; take it from the package
sudo tar -xJf kernel-7.3.11-uconsole.tar.xz -C / ./usr/local/sbin/uconsole-kernel-install

sudo uconsole-kernel-install install kernel-7.3.11-uconsole.tar.xz   # copies files; the boot menu is unchanged
sudo uconsole-kernel-install try 7.3.11-uconsole                     # reboots into 7.3.11 ONCE
```

After `try`, the uConsole restarts straight into 7.3.11, without going through the bootloader. Log in and check it:
- `uname -r` shows `7.3.11-uconsole`
- the screen and brightness keys work, and so does Wi-Fi
- the hardware you use works (GPS, SDR and so on)

If anything is wrong, or it doesn't come back, power it off and on: it boots the old kernel, as nothing has changed yet. If it works, make it the default:

```sh
sudo uconsole-kernel-install default 7.3.11-uconsole   # the old kernel stays as the second boot entry
sudo reboot                                # a normal boot, now on 7.3.11
sudo uconsole-kernel-install list          # shows what's installed, running, default and fallback
```

You can only pick the second boot entry with a serial console, or by editing `/boot/extlinux/extlinux.conf` from another system. Never skip the `try` step. `uconsole-kernel-install remove <version>` deletes an old kernel once it's no longer in the boot menu.
<!-- /auto:kernel-update -->
