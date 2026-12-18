# Experimental Nomad Mk5.1 port: Waveshare ESP32-S3-Touch-LCD-1.47

Base: Jstudner/jcorp-nomad commit `49810d076dcbb20202804670cdb5ec0f4070c14b`.
Hardware: Waveshare SKU 31202 / 31199, ESP32-S3R8, 16 MB flash, 8 MB octal PSRAM.
This is **not** the non-touch ESP32-S3-LCD-1.47B.

## Audit and design

The full Mk5.1 backend, LVGL screens, SD file system, web interface, networking,
USB MSC mode and BOOT button behavior are retained. There is no new touch or battery UI.
The board has no addressable RGB LED; the original LED pin is the new LCD clock.
Both normal media mode and raw USB disk mode now share one SDMMC profile.
No changes to the SdFat sector bridge or the 4-bit/1-bit media mount fallback are required.

| Signal | USB-A | USB-C (1.47B) | Touch 1.47 |
|---|---:|---:|---:|
| LCD CLK | 40 | 40 | 38 |
| LCD MOSI | 45 | 45 | 39 |
| LCD CS | 42 | 42 | 21 |
| LCD DC | 41 | 41 | 45 |
| LCD RESET | 39 | 39 | 40 |
| LCD BL | 48 | 46 | 46 |
| SD CLK | 14 | 14 | 16 |
| SD CMD | 15 | 15 | 15 |
| SD D0 | 16 | 16 | 17 |
| SD D1 | 18 | 18 | 18 |
| SD D2 | 17 | 17 | 13 |
| SD D3 | 21 | 21 | 14 |
| RGB LED | 38 | 38 | none |
| BOOT | 0 | 0 | 0 |

Touch pins 41/42/47/48 are left alone, as is battery ADC.
The JD9853 register sequence is taken from the Waveshare ESP-IDF factory example.
It uses 34 columns of offset, zero rows, including when flipped 180 degrees.
Its RGB565 wire order is big-endian (vendor LVGL uses byte swapping); the port
swaps the native LVGL band in place and restores it after the synchronous SPI
transfer. The ST7789 setup and unswapped flush remain unchanged.
The touch target initially uses 40 MHz SPI, below the vendor's 80 MHz, to
prioritize bring-up. No extra DMA buffers or full-screen allocation are introduced.
The manufacturer Arduino demo also has a JD9853-specific register table, despite
constructing an Arduino_ST7789 wrapper.

The distinct firmware ID `s3-touch147` means signed stock updates cannot replace
this image through Nomad's update handler. A public release/signing key for
this new target is not provided; flash future builds via USB. Do not install a
stock 1.47 or 1.47B firmware on this board.

References:
- https://docs.waveshare.com/ESP32-S3-Touch-LCD-1.47
- https://github.com/waveshareteam/ESP32-S3-Touch-LCD-1.47/tree/eaaeaa3aa79828d1a4259a776760083065459817/examples/esp-idf/01_factory/components
- https://github.com/waveshareteam/ESP32-S3-Touch-LCD-1.47/tree/eaaeaa3aa79828d1a4259a776760083065459817/examples/arduino/examples/03_lvgl_arduino_v8

## Build (Arduino CLI)

Install exact upstream dependencies:

```sh
arduino-cli core update-index --additional-urls https://espressif.github.io/arduino-esp32/package_esp32_index.json
arduino-cli core install esp32:esp32@3.3.3 --additional-urls https://espressif.github.io/arduino-esp32/package_esp32_index.json
arduino-cli lib install "ArduinoJson@7.3.0" "Async TCP@3.6.0" "lvgl@8.3.10" "SdFat@2.3.0"
```

Use Bash on Linux (or build with equivalent Arduino CLI flags on Windows):
```sh
tools/flash-nomad.sh --touch147 --compile-only "$PWD/firmware/JcorpNomadProject" "$PWD/build-touch147"
```
Remove `--touch147` for the original USB-A board, or use `--usbc` for 1.47B.
Do not combine board flags. The touch target passes `-DBOARD_TOUCH_147=1`
to every C/C++ translation unit.
Keep the upstream S3 configuration (16MB flash, OPI PSRAM, USB CDC, 3MB
app/9MB FAT 16MB partition scheme). The display is still 172x320, so no assets
or UI geometry need changing.

Use the upstream SD_Card_Template from the base commit, with all hidden files,
on a spare FAT32/exFAT card. It is intentionally unmodified.
The source-only bundle omits the bulky SD template; download it from the base repo.

## Flash the precompiled image (Windows or Linux)

The merged image is named `nomad-mk5.1-touch147-merged.bin`. It includes the
bootloader, partition table, OTA boot marker and application. The write starts at
0x0 and overwrites the flash region that includes NVS/boot metadata; back up
any existing firmware and settings before flashing. The SD card is not part of
this image. With esptool 5.x installed:

```sh
python -m esptool --chip esp32s3 --port COM5 --baud 460800 write-flash 0x0 nomad-mk5.1-touch147-merged.bin
```

Replace COM5 with the actual port (e.g. /dev/ttyACM0 on Linux). If automatic reset
leaves the board in the ROM loader, press RESET or power cycle it. Do not erase
the whole flash unless you explicitly want to remove all remaining flash content.

## First hardware checks (not performed here)

1. Back up any existing flash you need and use a spare SD card with no important data.
2. Flash the touch-specific merged image at address 0x0 (if provided), or use the
   build-and-flash script without --compile-only. Use ESP32-S3 and 16MB flash.
   Never use the official USB-C image; that target is electrically different.
3. For initial power-up use USB power, no battery required. Hold BOOT while
   resetting to enter the ROM loader if normal flash mode does not work.
4. Confirm serial output at 115200 baud, PSRAM present, startup and card status
   screen readable, no clipped edges, correct colors, upright and flipped orientation,
   and screen brightness changes via admin settings.
5. Check media mode: card detected, Wi-Fi AP `Jcorp_Nomad` (default password
   `password`), web UI at http://192.168.4.1, index scan and playback.
6. Use admin controls or existing BOOT action for USB disk mode. Check recognition
   and read access on the PC. Test writing only on the spare card; safely eject
   and confirm reboot into media mode and rescan.
7. Test sustained streaming, card recovery, restart and screen refresh concurrently.
8. Verify battery-powered runtime and touch input separately in a later phase.

Host profile checks: `tools/boardtest/test.sh`. These verify pin maps, non-overlap,
board IDs and conflicting target rejection; they do not validate electrical behavior.
