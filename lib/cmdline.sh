#!/usr/bin/env bash
# shellcheck shell=bash
# shellcheck disable=SC2034 # globals shared with the other sourced modules
#
# Kernel command line for booting a Linux Mint (casper) ISO from an internal disk.
#
# casper's iso-scan hook searches block devices for iso-scan/filename and mounts
# the ISO's squashfs as the live root. These are the parameters used by the
# official Linux Mint grub.cfg, minus the GRUB-only ${iso_path} expansion.

# Extra parameters for the normal boot entry (empty by default).
DEFAULT_KERNEL_PARAMS=${DEFAULT_KERNEL_PARAMS:-""}

# Parameters used by the official "compatibility mode" menu entry.
LEGACY_KERNEL_PARAMS=${LEGACY_KERNEL_PARAMS:-"noapic noacpi irqpoll nomodeset"}

_cmdline_join() {
  local IFS=' '
  printf '%s' "$*"
}

build_iso_cmdline() {
  local -a base=(
    "boot=casper"
    "iso-scan/filename=/${ISO_REL}"
    "username=mint"
    "hostname=mint"
  )
  local -a common=("${base[@]}")
  local -a legacy_common=("${base[@]}")
  local -a words=() extra=()

  if ((SPLASH)); then
    common+=("quiet splash")
  else
    common+=("noquiet nosplash")
  fi
  legacy_common+=("noquiet nosplash")
  if ((TORAM)); then
    common+=("toram")
    legacy_common+=("toram")
  fi
  if [[ -n ${EXTRA_KERNEL_PARAMS:-} ]]; then
    read -r -a extra <<<"$EXTRA_KERNEL_PARAMS"
  fi

  if [[ -n ${DEFAULT_KERNEL_PARAMS:-} ]]; then
    read -r -a words <<<"$DEFAULT_KERNEL_PARAMS"
    common+=("${words[@]}")
  fi
  read -r -a words <<<"$LEGACY_KERNEL_PARAMS"
  legacy_common+=("${words[@]}")

  CMDLINE=$(_cmdline_join "${common[@]}" "${extra[@]}")
  CMDLINE_LEGACY=$(_cmdline_join "${legacy_common[@]}" "${extra[@]}")
}