// Shared board profile for every firmware translation unit.
#pragma once

#ifndef BOARD_USB_C
#define BOARD_USB_C 0
#endif
#ifndef BOARD_TOUCH_147
#define BOARD_TOUCH_147 0
#endif
#if BOARD_USB_C && BOARD_TOUCH_147
#error "Select only one Nomad board variant"
#endif

namespace NomadBoard {
constexpr int BOOT = 0;
#if BOARD_TOUCH_147
// Waveshare ESP32-S3-Touch-LCD-1.47 (not the non-touch 1.47B).
constexpr int LCD_SCK = 38, LCD_MOSI = 39, LCD_CS = 21, LCD_DC = 45, LCD_RST = 40, LCD_BL = 46;
constexpr int SD_CLK = 16, SD_CMD = 15, SD_D0 = 17, SD_D1 = 18, SD_D2 = 13, SD_D3 = 14;
constexpr int RGB_LED = -1; // no addressable LED; GPIO38 is the LCD clock
#else
constexpr int LCD_SCK = 40, LCD_MOSI = 45, LCD_CS = 42, LCD_DC = 41, LCD_RST = 39;
constexpr int LCD_BL = BOARD_USB_C ? 46 : 48;
constexpr int SD_CLK = 14, SD_CMD = 15, SD_D0 = 16, SD_D1 = 18, SD_D2 = 17, SD_D3 = 21;
constexpr int RGB_LED = 38;
#endif
}

#ifndef NOMAD_BOARD_ID
#if BOARD_TOUCH_147
#define NOMAD_BOARD_ID "s3-touch147"
#elif BOARD_USB_C
#define NOMAD_BOARD_ID "s3-usbc"
#else
#define NOMAD_BOARD_ID "s3-usba"
#endif
#endif
