# Device trees in the image

All four are tdeval's mainline-7.2.3 release `rk3588s-radxa-cm5-uconsole.dtb`, patched with `fdtput`. Each builds on the one before:

- **`uconsole-ocp8178.dtb`:** `/backlight` becomes `compatible = "orientchip,ocp8178"`, with no `default-on` and `default-brightness-level = 31`. This needs `CONFIG_BACKLIGHT_OCP8178`.
- **`uconsole-aio.dtb`:** the above, plus the AIO v2:
  - `uart2` on pins `uart2m0` for the GPS (`/dev/ttyS2`, 9600 baud)
  - `i2c7` on pins `i2c7m2`, with a `pcf85063a@51` RTC (`/dev/rtc0`)

  The two pin groups were added from `rk3588-base-pinctrl.dtsi` (phandles 0x7000 and 0x7001).
- **`uconsole-aio-quiet.dtb`:** the above, plus amplifier quieting:
  - UART4 (`serial@feb70000`) disabled
  - `/chosen/stdout-path` removed
  - a `pa-en-hog` holding gpio1 pin 11 (PB3, PA_EN, the amplifier enable) low

  PA_EN is also UART4 TX, so with the serial console active the speaker amplifier hisses on battery.
- **`uconsole-aio-quiet-nopcie.dtb`** (**boot default**): the above with `/pcie@fe190000` disabled. PCIe isn't used, and its suspend step hangs.

In the image they live in `/boot/dtbs/7.3.6-ocp/`. To switch, edit the `fdt` line in `/boot/extlinux/extlinux.conf`, and keep its plain style: **no `timeout` or `menu title` lines**, which this U-Boot doesn't boot with.
