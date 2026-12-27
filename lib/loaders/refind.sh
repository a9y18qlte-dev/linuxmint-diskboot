#!/usr/bin/env bash
# shellcheck shell=bash
# shellcheck disable=SC2034 # globals shared with the other sourced modules
#
# rEFInd backend (UEFI only).
#
# rEFInd reads FAT through its own driver, but the kernel is still staged on the
# ESP so the entry keeps working even if the ISO partition is not readable by
# the firmware. casper locates the ISO itself via iso-scan/filename.

_refind_entry() {
  local label=$1 options=$2
  local rel="/linuxmint/$TAG"

  printf 'menuentry "Linux Mint Live ISO (%s, %s)" {\n' "$TAG" "$label"
  printf '    icon /EFI/refind/icons/os_ubuntu.png\n'
  printf '    loader %s/%s\n' "$rel" "$ISO_STAGE_KERNEL"
  printf '    initrd %s/%s\n' "$rel" "$ISO_STAGE_INITRD"
  printf '    options "%s"\n' "$options"
  printf '    graphics on\n'
  printf '}\n'
}

loader_refind_add() {
  ((${UEFI:-0})) || die "rEFInd only works on UEFI systems"
  [[ -n ${ESP:-} ]] || die "rEFInd needs a mounted ESP (use --esp)"
  [[ -d $ESP/EFI/refind ]] ||
    die "rEFInd is not installed on $ESP; use --install-loader or install the refind package"

  stage_kernels_on_esp

  local conf="$ESP/EFI/refind/refind.conf" content=""
  content+=$(_refind_entry "$EDITION" "$CMDLINE")$'\n'
  if ((LEGACY)); then
    content+=$(_refind_entry "compatibility mode" "$CMDLINE_LEGACY")$'\n'
  fi

  write_block "$conf" "$TAG" "$content"
}

loader_refind_remove() {
  remove_block "$ESP/EFI/refind/refind.conf" "$TAG"
}

loader_refind_install() {
  need_cmd refind-install refind
  ((${UEFI:-0})) || die "rEFInd only works on UEFI systems"
  [[ -n ${ESP:-} ]] || die "rEFInd needs a mounted ESP (use --esp)"
  run refind-install --yes
}