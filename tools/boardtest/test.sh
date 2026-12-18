#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TEMP="$(mktemp -d)"
trap 'rm -rf "$TEMP"' EXIT
for board in usba usbc touch147; do
  flags=()
  case "$board" in
    usbc) flags=(-DBOARD_USB_C=1);;
    touch147) flags=(-DBOARD_TOUCH_147=1);;
  esac
  "${CXX:-c++}" -std=c++11 -Wall -Wextra -Werror "${flags[@]}" -I"$ROOT/firmware/JcorpNomadProject" "$ROOT/tools/boardtest/boardtest.cpp" -o "$TEMP/test"
  "$TEMP/test"
  echo "PASS: $board GPIO profile and JD9853 record sizes"
done
if "${CXX:-c++}" -std=c++11 -DBOARD_USB_C=1 -DBOARD_TOUCH_147=1 -I"$ROOT/firmware/JcorpNomadProject" -fsyntax-only "$ROOT/tools/boardtest/boardtest.cpp" >"$TEMP/error" 2>&1; then
  echo "FAIL: incompatible board flags accepted" >&2
  exit 1
fi
grep -q 'Select only one Nomad board variant' "$TEMP/error"
echo "PASS: conflicting flags rejected"
