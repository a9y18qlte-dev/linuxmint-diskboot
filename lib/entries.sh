#!/usr/bin/env bash
# shellcheck shell=bash
# shellcheck disable=SC2034 # globals shared with the other sourced modules
#
# Shared entry helpers: marked blocks for text configs, kernel staging and
# UEFI NVRAM management.

block_begin() {
  printf '# BEGIN linuxmint-diskboot: %s' "$1"
}

block_end() {
  printf '# END linuxmint-diskboot: %s' "$1"
}

# remove_block FILE TAG - drops a previously written marked block.
remove_block() {
  local file=$1 tag=$2
  [[ -f $file ]] || return 0

  if ((DRY_RUN)); then
    info "would remove block '$tag' from $file"
    return 0
  fi

  local tmp
  tmp=$(mktemp)
  awk -v b="$(block_begin "$tag")" -v e="$(block_end "$tag")" '
    $0 == b { skip = 1; next }
    $0 == e { skip = 0; next }
    !skip { print }
  ' "$file" >"$tmp"
  cat "$tmp" >"$file"
  rm -f "$tmp"
}

# write_block FILE TAG CONTENT - replaces the block for TAG and appends it.
write_block() {
  local file=$1 tag=$2 content=$3

  if ((DRY_RUN)); then
    info "would update $file (block '$tag'):"
    printf '%s\n' "$content" | sed 's/^/    /' >&2
    return 0
  fi

  install -d "$(dirname "$file")"
  remove_block "$file" "$tag"

  {
    if [[ -s $file ]]; then
      printf '\n'
    fi
    printf '%s\n' "$(block_begin "$tag")"
    printf '%s\n' "$content"
    printf '%s\n' "$(block_end "$tag")"
  } >>"$file"
}

# stage_kernels_to DIR - extracts the casper kernel and initrd from the ISO.
stage_kernels_to() {
  local dir=$1
  run install -d "$dir"
  stage_member "${ISO_KERNEL_MEMBER[linux]}" "$dir/$ISO_STAGE_KERNEL"
  stage_member "${ISO_INITRAMFS[linux]}" "$dir/$ISO_STAGE_INITRD"
}

stage_member() {
  local member=$1 dest=$2
  if [[ -s $dest ]]; then
    debug "already staged: $dest"
    return 0
  fi
  iso_extract "$member" "$dest"
}

stage_kernels_on_esp() {
  STAGE_ESP="$ESP/linuxmint/$TAG"
  stage_kernels_to "$STAGE_ESP"
}

stage_kernels_on_store() {
  STAGE_STORE="$STORE/linuxmint/$TAG"
  stage_kernels_to "$STAGE_STORE"
}

estimate_esp_staging() {
  local listing size
  listing=$(bsdtar -tvf "${ISO_INSPECT_FILE:-$ISO_FILE}" 2>/dev/null || true)
  size=$(printf '%s\n' "$listing" |
    awk -v k="${ISO_KERNEL_MEMBER[linux]}" -v i="${ISO_INITRAMFS[linux]}" \
      '$NF == k || $NF == i { sum += $5 } END { print sum + 0 }')
  printf '%s' "$size"
}

# efi_entries_with_prefix PREFIX - prints "bootnum<TAB>label" for matching labels.
efi_entries_with_prefix() {
  local prefix=$1
  command -v efibootmgr >/dev/null 2>&1 || return 0
  efibootmgr 2>/dev/null | awk -v p="$prefix" '
    /^Boot[0-9A-Fa-f]+/ {
      num = substr($1, 5)
      sub(/\*$/, "", num)
      line = $0
      sub(/^Boot[0-9A-Fa-f]+\*?[ \t]+/, "", line)
      if (index(line, p) == 1) print num "\t" line
    }'
}

efi_delete_label_prefix() {
  local prefix=$1
  [[ -n $prefix ]] || return 0

  local num label
  while IFS=$'\t' read -r num label; do
    [[ -n $num ]] || continue
    debug "deleting UEFI entry $num ($label)"
    run efibootmgr --quiet --delete-bootnum --bootnum "$num"
  done < <(efi_entries_with_prefix "$prefix")
}

# efi_create_entry LABEL DISK PART LOADER [OPTIONS]
efi_create_entry() {
  local label=$1 disk=$2 part=$3 loader=$4 options=${5:-}

  [[ -n $disk ]] || die "cannot determine the disk that holds the ESP"
  [[ -n $part ]] || die "cannot determine the ESP partition number"
  need_cmd efibootmgr efibootmgr

  efi_delete_label_prefix "$label"

  if [[ -n $options ]]; then
    run efibootmgr --create --disk "$disk" --part "$part" \
      --label "$label" --loader "$loader" --unicode "$options"
  else
    run efibootmgr --create --disk "$disk" --part "$part" \
      --label "$label" --loader "$loader" --unicode
  fi
}