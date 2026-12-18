#!/usr/bin/env bash
# Build and flash Nomad S3 firmware, with no physical replug.
#
#   ./tools/flash-nomad.sh [--usbc|--touch147] [--compile-only] <sketch-dir> [build-dir] [port]
#
# Default: USB-A ESP32-S3-LCD-1.47. --usbc selects LCD-1.47B.
# --touch147 selects ESP32-S3-Touch-LCD-1.47 (different display and SD pins).
# --compile-only builds into build-dir without requiring a connected board.
#
# esptool's default hard reset drives RTS, and the S3's built-in USB-Serial-JTAG
# has no real RTS line, so the chip stays in the ROM bootloader printing
# "ESP-ROM:esp32s3-20210327" until a power cycle. --after watchdog-reset resets
# through the RTC watchdog instead, so the board boots the app and re-enumerates
# by itself. --before default-reset enters the bootloader fine. If the port is
# ever wedged, /flash-mode on the running device does the same through
# usb_persist_restart(RESTART_BOOTLOADER).
set -euo pipefail

BOARD=usba
COMPILE_ONLY=0
while [[ "${1:-}" == --* ]]; do
  case "$1" in
    --usbc|--touch147)
      [ "$BOARD" = usba ] || { echo "Select only one board" >&2; exit 2; }
      BOARD="${1#--}";;
    --compile-only) COMPILE_ONLY=1;;
    *) echo "Unknown option: $1" >&2; exit 2;;
  esac
  shift
done
SKETCH="${1:?usage: flash-nomad.sh [--usbc|--touch147] [--compile-only] <sketch-dir> [build-dir] [port]}"
BUILD="${2:-$SKETCH/build}"
# The port moves: a watchdog reset re-enumerates the USB-Serial-JTAG device and
# the kernel hands out the next free minor (ttyACM0 becomes ttyACM1), so a
# hard-coded path fails with "no device". Find it by USB id.
find_port() {
  local dev id
  for dev in /dev/ttyACM* /dev/ttyUSB*; do
    [ -c "$dev" ] || continue
    id=$(udevadm info -q property -n "$dev" 2>/dev/null \
         | awk -F= '/^ID_VENDOR_ID=/{v=$2} /^ID_MODEL_ID=/{m=$2} END{print v":"m}')
    [ "$id" = "303a:1001" ] && { echo "$dev"; return 0; }
  done
  return 1
}
PORT="${3:-}"
if [ "$COMPILE_ONLY" = 0 ] && [ -z "$PORT" ]; then PORT="$(find_port || true)"; fi

FQBN="esp32:esp32:esp32s3:CDCOnBoot=cdc,FlashSize=16M,PSRAM=opi,PartitionScheme=app3M_fat9M_16MB"
BOARD_FLAG=""
case "$BOARD" in
  usbc) BOARD_FLAG=" -DBOARD_USB_C=1";;
  touch147) BOARD_FLAG=" -DBOARD_TOUCH_147=1";;
esac
CLI="${ARDUINO_CLI:-$(command -v arduino-cli || true)}"
CORE="$HOME/.arduino15/packages/esp32/hardware/esp32/3.3.3"
ESPTOOL="$HOME/.arduino15/packages/esp32/tools/esptool_py/5.1.0/esptool"

[ -x "$CLI" ] || { echo "arduino-cli not found (put it on PATH or set ARDUINO_CLI=)" >&2; exit 1; }
if [ "$COMPILE_ONLY" = 0 ]; then
  [ -x "$ESPTOOL" ] || { echo "esptool not at $ESPTOOL" >&2; exit 1; }
  [ -n "$PORT" ] && [ -c "$PORT" ] || { echo "no Espressif device found (looked for USB 303a:1001 on /dev/ttyACM* and /dev/ttyUSB*)" >&2; exit 1; }
  echo "==> port $PORT"
fi
echo "==> compile ($BOARD)"
# NOMAD_LIBS=dir: use the libraries in dir ahead of the installed ones
LIBARG=(); [ -n "${NOMAD_LIBS:-}" ] && LIBARG=(--libraries "$NOMAD_LIBS")
"$CLI" compile "${LIBARG[@]}" --fqbn "$FQBN" --build-path "$BUILD" \
  --build-property "compiler.cpp.extra_flags=-DLV_CONF_INCLUDE_SIMPLE -I$SKETCH$BOARD_FLAG" \
  --build-property "compiler.c.extra_flags=-DLV_CONF_INCLUDE_SIMPLE -I$SKETCH$BOARD_FLAG" \
  "$SKETCH"

if [ "$COMPILE_ONLY" = 1 ]; then
  echo "==> build complete: $BUILD"
  exit 0
fi

NAME="$(basename "$SKETCH")"
echo "==> flash $PORT"
# Only the four app images. The FAT partition holding nothing of ours is left
# alone, and so is anything already on the card.
"$ESPTOOL" --chip esp32s3 --port "$PORT" --baud 921600 \
  --before default-reset --after watchdog-reset \
  write-flash -z --flash-mode dio --flash-freq 80m --flash-size 16MB \
  0x0     "$BUILD/$NAME.ino.bootloader.bin" \
  0x8000  "$BUILD/$NAME.ino.partitions.bin" \
  0xe000  "$CORE/tools/partitions/boot_app0.bin" \
  0x10000 "$BUILD/$NAME.ino.bin"

echo "==> waiting for the AP (no replug needed)"
for i in $(seq 1 20); do
  sleep 5
  if nmcli -t -f SSID device wifi list ${IFACE:+ifname "$IFACE"} --rescan yes 2>/dev/null \
       | grep -q '^Jcorp_Nomad$'; then
    echo "    up after $((i*5))s"; exit 0
  fi
done
echo "!! AP did not return in 100s - check the board" >&2
exit 1
