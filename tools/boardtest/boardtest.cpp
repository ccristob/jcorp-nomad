// Host-side profile checks; these do not exercise ESP32 hardware.
#include "NomadBoard.h"
#include "NomadJD9853.h"
#include <cassert>
#include <cstring>
#include <set>
using namespace NomadBoard;
int main() {
  const int pins[] = {LCD_SCK, LCD_MOSI, LCD_CS, LCD_DC, LCD_RST, LCD_BL,
                      SD_CLK, SD_CMD, SD_D0, SD_D1, SD_D2, SD_D3, BOOT};
  std::set<int> used(pins, pins + sizeof(pins) / sizeof(pins[0]));
  assert(used.size() == sizeof(pins) / sizeof(pins[0]));
  if (RGB_LED >= 0) assert(used.insert(RGB_LED).second);
#if BOARD_TOUCH_147
  const int expected[] = {38,39,21,45,40,46,16,15,17,18,13,14,0};
  assert(RGB_LED == -1);
  assert(std::strcmp(NOMAD_BOARD_ID, "s3-touch147") == 0);
  for (int touch : {41,42,47,48}) assert(!used.count(touch));
#else
  const int expected[] = {40,45,42,41,39,BOARD_USB_C ? 46 : 48,14,15,16,18,17,21,0};
  assert(RGB_LED == 38);
  assert(std::strcmp(NOMAD_BOARD_ID, BOARD_USB_C ? "s3-usbc" : "s3-usba") == 0);
#endif
  assert(std::memcmp(pins, expected, sizeof(pins)) == 0);
  for (const auto& step : kJD9853Setup) assert(step.n <= sizeof(step.data));
  assert(sizeof(kJD9853Setup) / sizeof(kJD9853Setup[0]) == 32);
}
