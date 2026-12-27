#!/usr/bin/env bash
# shellcheck shell=bash
# shellcheck disable=SC2034 # globals shared with the other sourced modules
#
# GRUB backend (UEFI and BIOS).
#
# GRUB can read inside the ISO through its loopback module, so no kernel is
# extracted. Entries are written to a dedicated /etc/grub.d fragment so that
# grub-mkconfig keeps them across kernel updates.

GRUB_CUSTOM_FILE=${GRUB_CUSTOM_FILE:-/etc/grub.d/40_linuxmint_iso}

# grub.cfg that grub-mkconfig regenerates. Override GRUB_CFG for distributions
# that use another path.
grub_cfg_file() {
  printf '%s' "${GRUB_CFG:-$BOOT/grub/grub.cfg}"
}

_grub_entry() {
  local label=$1 options=$2 iso_member=${ISO_KERNEL_MEMBER[linux]} initrd_member=${ISO_INITRAMFS[linux]}
  printf 'menuentry "Linux Mint Live ISO (%s, %s)" --class linuxmint --class ubuntu {\n' "$TAG" "$label"
  printf '    insmod part_gpt\n'
  printf '    insmod part_msdos\n'
  printf '    insmod fat\n'
  printf '    insmod loopback\n'
  printf '    insmod search_fs_uuid\n'
  printf '    search --no-floppy --set=root --fs-uuid %s\n' "$STORE_UUID"
  printf '    set isofile="/%s"\n' "$ISO_REL"
  # shellcheck disable=SC2016 # $isofile is expanded by GRUB at boot time
  printf '    loopback loop $isofile\n'
  printf '    linux (loop)/%s %s --\n' "$iso_member" "$options"
  printf '    initrd (loop)/%s\n' "$initrd_member"
  printf '}\n'
}

loader_grub_add() {
  local content=""
  content+=$(_grub_entry "$EDITION" "$CMDLINE")$'\n'
  if ((LEGACY)); then
    content+=$(_grub_entry "compatibility mode" "$CMDLINE_LEGACY")$'\n'
  fi

  if [[ ! -f $GRUB_CUSTOM_FILE ]]; then
    # shellcheck disable=SC2016 # $0 is expanded when grub-mkconfig runs the fragment
    printf '#!/bin/sh\nexec tail -n +3 "$0"\n' | write_file "$GRUB_CUSTOM_FILE"
    if ((!DRY_RUN)); then
      chmod +x "$GRUB_CUSTOM_FILE"
    fi
  fi

  write_block "$GRUB_CUSTOM_FILE" "$TAG" "$content"

  if ((GRUB_REGENERATE)) && command -v grub-mkconfig >/dev/null 2>&1; then
    run install -d "$(dirname "$(grub_cfg_file)")"
    run grub-mkconfig -o "$(grub_cfg_file)"
  elif ((!GRUB_REGENERATE)); then
    debug "skipping grub-mkconfig (--no-grub-update)"
  else
    warn "grub-mkconfig not found; run it manually to activate the entries"
  fi
}

loader_grub_remove() {
  remove_block "$GRUB_CUSTOM_FILE" "$TAG"

  if ((GRUB_REGENERATE)) && command -v grub-mkconfig >/dev/null 2>&1; then
    run grub-mkconfig -o "$(grub_cfg_file)"
  fi
}

loader_grub_install() {
  local firmware=${FIRMWARE:-auto}
  need_cmd grub-install grub

  if [[ $firmware == auto ]]; then
    if ((${UEFI:-0})); then
      firmware=uefi
    else
      firmware=bios
    fi
  fi

  if [[ $firmware == uefi ]]; then
    ((${UEFI:-0})) || die "UEFI GRUB was requested but this system booted in BIOS mode"
    [[ -n ${ESP:-} ]] || die "GRUB UEFI needs a mounted ESP"
    need_cmd efibootmgr efibootmgr
    run grub-install \
      --target=x86_64-efi \
      --efi-directory="$ESP" \
      --boot-directory="$BOOT" \
      --bootloader-id="${LOADER_ID:-LinuxMint}" \
      --recheck
  else
    [[ -n ${DISK:-} ]] || die "cannot determine the disk for a BIOS GRUB install (use --disk)"
    run grub-install \
      --target=i386-pc \
      --boot-directory="$BOOT" \
      --recheck \
      "$DISK"
  fi
}