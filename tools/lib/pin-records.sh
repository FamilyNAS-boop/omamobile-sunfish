#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Sunfish follows the same checksum-pinned Omarchy pair as released phones.
# Other local device builds keep their existing package selection.
omamobile_pin_records() {
  local list=$1 device=${2:-}
  if [[ $device == sunfish ]]; then
    sed -e 's/#.*//' -e '/^[[:space:]]*$/d' "$list" |
      awk '$2 ~ /\/omarchy(-settings)?-[0-9][^/]*-aarch64[.]pkg[.]tar[.]zst$/ {print}'
  else
    sed -e 's/#.*//' -e '/^[[:space:]]*$/d' "$list"
  fi
}
