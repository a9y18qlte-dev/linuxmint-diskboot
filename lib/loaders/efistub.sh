#!/usr/bin/env bash
# shellcheck shell=bash
# shellcheck disable=SC2034 # globals shared with the other sourced modules
#
# EFI stub backend (UEFI only).
#
# The kernel is copied to the ESP as an .efi file and registered with
# efibootmgr. casper finds the ISO through iso-scan/filename.

_efistub_entry() {
  local label=$1 options=$2
  local dir="\\EFI\\linuxmint\\$TAG"

  efi_create_entry "Linux Mint Live ISO ($TAG, $label)" "$ESP_DISK" "$ESP_PARTNUM" \
    "$dir\\${ISO_STAGE_KERNEL}.efi" \
    "$options initrd=$dir\\$ISO_STAGE_INITRD"
}

loader_efistub_add() {
  ((${UEFI:-0})) || die "the EFI stub backend only works on UEFI systems"
  [[ -n ${ESP:-} ]] || die "the EFI stub backend needs a mounted ESP (use --esp)"
  [[ -n ${ESP_DISK:-} && -n ${ESP_PARTNUM:-} ]] ||
    die "cannot determine the ESP disk/partition number"

  local dir="$ESP/EFI/linuxmint/$TAG"
  run install -d "$dir"

  iso_extract "${ISO_KERNEL_MEMBER[linux]}" "$dir/${ISO_STAGE_KERNEL}.efi"
  iso_extract "${ISO_INITRAMFS[linux]}" "$dir/$ISO_STAGE_INITRD"
  _efistub_entry "$EDITION" "$CMDLINE"

  if ((LEGACY)); then
    _efistub_entry "compatibility mode" "$CMDLINE_LEGACY"
  fi
}

loader_efistub_remove() {
  efi_delete_label_prefix "Linux Mint Live ISO ($TAG"
  run rm -rf "$ESP/EFI/linuxmint/$TAG"
}

loader_efistub_install() {
  need_cmd efibootmgr efibootmgr
}