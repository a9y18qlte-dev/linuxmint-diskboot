#!/usr/bin/env bash
# shellcheck shell=bash
# shellcheck disable=SC2034 # globals shared with the other sourced modules
#
# Linux Mint ISO handling: mirror discovery, download, sha256sum.txt
# verification, casper layout inspection and extraction with libarchive.

require_archive_tool() {
  need_cmd bsdtar libarchive-tools
}

iso_size() {
  stat -c %s -- "$1"
}

remote_size() {
  local url=$1 size
  size=$(curl -fsIL -- "$url" 2>/dev/null |
    awk 'BEGIN {IGNORECASE = 1} /^content-length:/ {gsub(/\r/, "", $2); value = $2} END {print value}')
  printf '%s' "${size:-0}"
}

# Prints the stable release directory to use (e.g. 27 or 22.3).
mirror_release() {
  local base=${MIRROR%/}
  local index dir

  if [[ ${RELEASE:-latest} != latest ]]; then
    printf '%s' "$RELEASE"
    return 0
  fi

  index=$(curl -fsSL "${base}/") || return 1
  dir=$(printf '%s\n' "$index" |
    grep -oE 'href="[0-9]+(\.[0-9]+)?/"' |
    sed 's/href="//; s|/"||' |
    sort -V |
    tail -n1)
  [[ -n $dir ]] || return 1
  printf '%s' "$dir"
}

# Prints the URL of the newest ISO for an edition (cinnamon, mate, xfce).
mirror_latest_iso() {
  local edition=${1:-cinnamon}
  local base=${MIRROR%/}
  local release index name

  release=$(mirror_release) || return 1
  index=$(curl -fsSL "${base}/${release}/") || return 1
  name=$(printf '%s\n' "$index" |
    grep -oE "href=\"linuxmint-[^\"]+-${edition}-[^\"]*\\.iso\"" |
    sed 's/href="//; s/"//' |
    sort |
    tail -n1)
  [[ -n $name ]] || return 1
  printf '%s/%s/%s\n' "$base" "$release" "$name"
}

iso_download() {
  local url=$1 dest=$2
  local -a curl_args=(
    -fL --progress-bar --retry 3 --retry-delay 2
    -o "$dest" "$url"
  )

  run install -d "$(dirname "$dest")"
  info "downloading $url"

  if ((DRY_RUN)); then
    run curl "${curl_args[@]}"
    return 0
  fi

  # Download to a partial file so an interrupted transfer is never mistaken
  # for a complete ISO.
  local part="$dest.part"
  curl_args=(-fL --progress-bar --retry 3 --retry-delay 2 -o "$part" "$url")
  if ! curl "${curl_args[@]}"; then
    rm -f "$part"
    die "download failed: $url"
  fi
  mv -f "$part" "$dest"
}

iso_sha256() {
  sha256sum -- "$1" | awk '{print $1}'
}

# iso_verify FILE ISO_URL - compares against the sha256sum.txt in the same directory.
iso_verify() {
  local file=$1 url=$2 dir name sums expected actual
  dir=${url%/*}
  name=${url##*/}

  sums=$(curl -fsSL "${dir}/sha256sum.txt") ||
    die "could not download ${dir}/sha256sum.txt"
  expected=$(printf '%s\n' "$sums" |
    awk -v n="$name" '$2 == n || $2 == "*" n {print $1; exit}')
  [[ -n $expected ]] || die "no checksum for $name in ${dir}/sha256sum.txt"
  actual=$(iso_sha256 "$file")
  if [[ $expected != "$actual" ]]; then
    rm -f -- "$file"
    die "checksum mismatch for $url (expected $expected, got $actual); the download was deleted, retry or use another --mirror"
  fi
  success "checksum verified: $actual"
}

iso_member_exists() {
  grep -qxF -- "$1" <<<"${ISO_LISTING:-}"
}

# iso_inspect FILE - detects the casper kernel and initrd inside a Linux Mint ISO.
iso_inspect() {
  local file=$1
  ISO_FILE=$file
  ISO_LISTING=$(bsdtar -tf "$ISO_FILE" 2>/dev/null) ||
    die "cannot read $ISO_FILE with bsdtar (is it a valid ISO?)"

  local kernel="" initrd="" candidate suffix
  for candidate in casper/vmlinuz casper/vmlinuz-*; do
    if iso_member_exists "$candidate"; then
      kernel=$candidate
      break
    fi
  done
  [[ -n $kernel ]] ||
    die "$ISO_FILE does not look like a Linux Mint (casper) ISO (no casper/vmlinuz)"

  suffix=${kernel#casper/vmlinuz}
  for candidate in \
    "casper/initrd.lz$suffix" \
    "casper/initrd.gz$suffix" \
    "casper/initrd.img$suffix" \
    "casper/initrd$suffix"; do
    if iso_member_exists "$candidate"; then
      initrd=$candidate
      break
    fi
  done
  [[ -n $initrd ]] ||
    die "no matching initrd found next to $kernel in $ISO_FILE"

  ISO_KERNELS=(linux)
  declare -gA ISO_KERNEL_MEMBER=([linux]="$kernel")
  declare -gA ISO_INITRAMFS=([linux]="$initrd")
  declare -gA ISO_FALLBACK=()
  ISO_STAGE_KERNEL=${kernel##*/}
  ISO_STAGE_INITRD=${initrd##*/}

  debug "casper kernel: $kernel"
  debug "casper initrd: $initrd"
}

# iso_extract MEMBER DEST - stream one file out of the ISO.
iso_extract() {
  local member=$1 dest=$2 tmp
  if ((DRY_RUN)); then
    info "would extract $member to $dest"
    return 0
  fi
  install -d "$(dirname "$dest")"
  tmp=$(mktemp "$(dirname "$dest")/.extract.XXXXXX")
  if ! bsdtar -xOf "$ISO_FILE" "$member" >"$tmp"; then
    rm -f "$tmp"
    die "failed to extract $member from $ISO_FILE"
  fi
  mv -f "$tmp" "$dest"
}

check_store_space() {
  local bytes=$1
  local margin=$((64 * 1024 * 1024))
  if [[ ${STORE_AVAIL:-0} -gt 0 ]] && ((bytes + margin > STORE_AVAIL)); then
    die "not enough space on $STORE: need $(human_size $((bytes + margin))), available $(human_size "$STORE_AVAIL")"
  fi
}

resolve_iso() {
  local size url name source inspect_file

  if ((DOWNLOAD)); then
    # shellcheck disable=SC2153 # EDITION is a global from lib/state.sh
    url=$(mirror_latest_iso "$EDITION") ||
      die "cannot find a Linux Mint '$EDITION' ISO for release '$RELEASE' on $MIRROR"
    ISO_URL=$url
    name=${url##*/}
    validate_iso_name "$name"
    ISO_BASENAME=$name
    ISO_REL="linuxmint/$ISO_BASENAME"
    ISO_FILE="$STORE/$ISO_REL"

    if [[ -f $ISO_FILE ]] && ((!FORCE)); then
      info "using the ISO already present at $ISO_FILE"
      if ((!DRY_RUN)); then
        iso_verify "$ISO_FILE" "$url"
      fi
    else
      size=$(remote_size "$url")
      [[ ${size:-0} -gt 0 ]] && check_store_space "$size"
      iso_download "$url" "$ISO_FILE"
      if ((!DRY_RUN)); then
        iso_verify "$ISO_FILE" "$url"
      fi
    fi
  else
    [[ -n $ISO_SOURCE ]] || die "provide an ISO with --iso PATH, or use --download"
    source=$(realpath -m "$ISO_SOURCE")
    [[ -f $source ]] || die "ISO not found: $ISO_SOURCE"
    ISO_BASENAME=${source##*/}
    validate_iso_name "$ISO_BASENAME"
    ISO_REL="linuxmint/$ISO_BASENAME"
    ISO_FILE="$STORE/$ISO_REL"

    if [[ $source != "$ISO_FILE" ]]; then
      size=$(iso_size "$source")
      check_store_space "$size"
      if [[ -e $ISO_FILE ]] && ((!FORCE)); then
        die "destination already exists: $ISO_FILE (use --force to overwrite)"
      fi
      run install -d "$(dirname "$ISO_FILE")"
      info "copying $(human_size "$size") from $source to $ISO_FILE"
      run cp -f -- "$source" "$ISO_FILE"
    fi
  fi

  if [[ -z ${TAG:-} ]]; then
    TAG=$(sanitize_name "${ISO_BASENAME%.iso}")
  fi
  validate_tag

  inspect_file=""
  if [[ ! -f $ISO_FILE ]] && ((DRY_RUN)); then
    if ((DOWNLOAD)); then
      ISO_PLAN_ONLY=1
      ISO_STAGE_KERNEL=vmlinuz
      ISO_STAGE_INITRD=initrd.lz
      ISO_KERNELS=()
      ISO_LISTING=""
      warn "dry-run: the ISO is not downloaded yet; showing the plan only"
      return 0
    fi
    if [[ -n $source && -f $source ]]; then
      inspect_file=$source
      info "dry-run: inspecting $source (it would be copied to $ISO_FILE)"
    fi
  fi

  [[ -n $inspect_file ]] || inspect_file=$ISO_FILE
  [[ -f $inspect_file ]] ||
    die "ISO not available: $ISO_FILE (download it first with: $PROJECT_NAME download --store $STORE)"
  ISO_INSPECT_FILE=$inspect_file

  size=$(iso_size "$inspect_file")
  if ((size >= 4294967296)); then
    die "the ISO is 4 GiB or larger and cannot be stored on FAT32"
  fi

  iso_inspect "$inspect_file"
}