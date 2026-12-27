#!/usr/bin/env bash
# shellcheck shell=bash
# shellcheck disable=SC2034 # globals shared with the other sourced modules
#
# systemd-boot backend.
#
# systemd-boot only reads the ESP (and an optional XBOOTLDR partition), so the
# casper kernel and initrd are extracted to $ESP/linuxmint/<tag>/. The ISO
# itself may live on a different FAT32 partition: casper finds it with
# iso-scan/filename.

_systemd_boot_entry() {
  local file=$1 suffix=$2 options=$3
  local rel=${STAGE_ESP#"$ESP"}

  {
    printf 'title   Linux Mint Live ISO (%s' "$TAG"
    [[ -n $suffix ]] && printf ', %s' "$suffix"
    printf ')\n'
    printf 'linux   %s/%s\n' "$rel" "$ISO_STAGE_KERNEL"
    printf 'initrd  %s/%s\n' "$rel" "$ISO_STAGE_INITRD"
    printf 'options %s\n' "$options"
  } | write_file "$file"
}

loader_systemd_boot_add() {
  ((${UEFI:-0})) || die "systemd-boot only works on UEFI systems"
  [[ -n ${ESP:-} ]] || die "systemd-boot needs a mounted ESP (use --esp)"

  stage_kernels_on_esp
  run install -d "$ESP/loader/entries"

  _systemd_boot_entry "$ESP/loader/entries/linuxmint-$TAG.conf" "" "$CMDLINE"

  if ((LEGACY)); then
    _systemd_boot_entry "$ESP/loader/entries/linuxmint-$TAG-legacy.conf" \
      "legacy, compatibility mode" "$CMDLINE_LEGACY"
  fi
}

loader_systemd_boot_remove() {
  run rm -f "$ESP/loader/entries/linuxmint-$TAG.conf" \
    "$ESP/loader/entries/linuxmint-$TAG-legacy.conf"
}

loader_systemd_boot_install() {
  need_cmd bootctl systemd
  ((${UEFI:-0})) || die "systemd-boot only works on UEFI systems"
  [[ -n ${ESP:-} ]] || die "systemd-boot needs a mounted ESP (use --esp)"
  run bootctl --esp-path="$ESP" install
}