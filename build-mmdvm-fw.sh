#!/bin/bash

#   Copyright (C) 2017,2018,2019,2020 by Andy Uribe CA6JAU

#   This program is free software; you can redistribute it and/or modify
#   it under the terms of the GNU General Public License as published by
#   the Free Software Foundation; either version 2 of the License, or
#   (at your option) any later version.
#
#   This program is distributed in the hope that it will be useful,
#   but WITHOUT ANY WARRANTY; without even the implied warranty of
#   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
#   GNU General Public License for more details.
#
#   You should have received a copy of the GNU General Public License
#   along with this program; if not, write to the Free Software
#   Foundation, Inc., 675 Mass Ave, Cambridge, MA 02139, USA.

# Builds the modem firmware files (bin/*_fw.bin) from the source in this folder.
#
#   ./build-mmdvm-fw.sh                      all boards
#   ./build-mmdvm-fw.sh mmdvm_hs_hat_fw      only this one (more names are possible)
#   ./build-mmdvm-fw.sh list                 show the names
#
# It builds the source as it is here: it does not download newer code. To do that, run "git pull" yourself first.
# Config.h is put back as it was at the end.

set -euo pipefail

# Result file | config of the board | make target: "hs" = normal, "bl" = USB board with a bootloader
BOARDS="
zumspot_libre_fw|ZUMspot_Libre.h|bl
zumspot_rpi_fw|ZUMspot_RPi.h|hs
zumspot_usb_fw|ZUMspot_USB.h|bl
zumspot_duplex_fw|ZUMspot_duplex.h|hs
zumspot_dualband_fw|ZUMspot_dualband.h|hs
mmdvm_hs_hat_fw|MMDVM_HS_Hat.h|hs
mmdvm_hs_hat_fw-led-on|MMDVM_HS_Hat-led-on.h|hs
mmdvm_hs_hat_fw-led-off|MMDVM_HS_Hat-led-off.h|hs
mmdvm_hs_hat_fw-12mhz|MMDVM_HS_Hat-12mhz.h|hs
mmdvm_hs_dual_hat_fw|MMDVM_HS_Dual_Hat.h|hs
mmdvm_hs_dual_hat_fw-12mhz|MMDVM_HS_Dual_Hat-12mhz.h|hs
nano_hotspot_fw|Nano_hotSPOT.h|hs
nanodv_npi_fw|NanoDV_NPI.h|hs
nanodv_usb_fw|NanoDV_USB.h|bl
d2rg_mmdvm_hs|D2RG_MMDVM_HS.h|hs
generic_gpio_fw|generic_gpio.h|hs
generic_duplex_gpio_fw|generic_duplex_gpio.h|hs
generic_duplex_usb_fw|generic_duplex_usb.h|bl
skybridge_rpi_fw|SkyBridge_RPi.h|hs
lonestar_usb_fw|LoneStar_USB.h|bl
"

stop() { echo "ERROR: $*" >&2; exit 1; }

# Always work in the folder of this script, wherever it is started from
cd "$(dirname "${BASH_SOURCE[0]}")"
[ -f Makefile ] && [ -f Config.h ] && [ -d configs ] || stop "$PWD is not the MMDVM_HS source folder"

if [ "${1:-}" = "list" ]; then
  for board in $BOARDS; do echo "${board%%|*}"; done
  exit 0
fi

# Check the names before anything is built
for name in "$@"; do
  case "$BOARDS" in
    *"
$name|"*) ;;
    *) stop "unknown name '$name', see: ./build-mmdvm-fw.sh list" ;;
  esac
done

command -v arm-none-eabi-gcc >/dev/null || stop "arm-none-eabi-gcc not found (install the Arm GNU Toolchain)"
[ -d STM32F10X_Lib/CMSIS ] || stop "STM32F10X_Lib is empty, run: git submodule update --init"

SAVED="$(mktemp)"
cp Config.h "$SAVED"
trap 'cp "$SAVED" Config.h; rm -f "$SAVED"' EXIT

echo "Source: $(git log -1 --format='%h %cd %s' --date=short 2>/dev/null || echo 'no git information')"

built=0
for board in $BOARDS; do
  IFS='|' read -r name config target <<< "$board"

  if [ $# -gt 0 ]; then
    case " $* " in *" $name "*) ;; *) continue ;; esac
  fi

  echo
  echo "********* Building $name ($config) *********"
  [ -f "configs/$config" ] || stop "configs/$config not found"

  result=bin/mmdvm_f1.bin
  [ "$target" = "bl" ] && result=bin/mmdvm_f1bl.bin

  make clean >/dev/null
  cp "configs/$config" Config.h
  make -j4 "$target" || stop "$name was not built"
  mv "$result" "bin/$name.bin"
  built=$((built + 1))
done
make clean >/dev/null

echo
echo "Ready: $built file(s) in $PWD/bin"
