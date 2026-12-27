#!/usr/bin/env bash
# shellcheck disable=SC2034 # fixtures set globals read by the sourced libraries
#
# Hermetic test suite. It builds a fake casper/Linux Mint ISO (a tar with the
# same internal layout), fakes the boot loader tools and writes to temporary
# directories. No root, Mint install or real ISO required.
#
set -Eeuo pipefail

ROOT_DIR=$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)
NO_COLOR=1
export NO_COLOR

# shellcheck source=lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=lib/detect.sh
source "$ROOT_DIR/lib/detect.sh"
# shellcheck source=lib/iso.sh
source "$ROOT_DIR/lib/iso.sh"
# shellcheck source=lib/cmdline.sh
source "$ROOT_DIR/lib/cmdline.sh"
# shellcheck source=lib/entries.sh
source "$ROOT_DIR/lib/entries.sh"
# shellcheck source=lib/state.sh
source "$ROOT_DIR/lib/state.sh"
# shellcheck source=lib/loaders/systemd-boot.sh
source "$ROOT_DIR/lib/loaders/systemd-boot.sh"
# shellcheck source=lib/loaders/grub.sh
source "$ROOT_DIR/lib/loaders/grub.sh"
# shellcheck source=lib/loaders/limine.sh
source "$ROOT_DIR/lib/loaders/limine.sh"
# shellcheck source=lib/loaders/refind.sh
source "$ROOT_DIR/lib/loaders/refind.sh"
# shellcheck source=lib/loaders/efistub.sh
source "$ROOT_DIR/lib/loaders/efistub.sh"

TMP=$(mktemp -d)
trap 'rm -rf "${TMP:?}"' EXIT

FAKEBIN="$TMP/bin"
mkdir -p "$FAKEBIN"
for cmd in bootctl grub-install grub-mkconfig refind-install limine; do
  printf '#!/usr/bin/env bash\nexit 0\n' >"$FAKEBIN/$cmd"
  chmod +x "$FAKEBIN/$cmd"
done

EFI_LOG="$TMP/efibootmgr.log"
export EFI_LOG
cat >"$FAKEBIN/efibootmgr" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"${EFI_LOG:?}"
exit 0
EOF
chmod +x "$FAKEBIN/efibootmgr"
PATH="$FAKEBIN:$PATH"
export PATH

PASS=0
FAIL=0

ok() {
  PASS=$((PASS + 1))
  printf 'ok   - %s\n' "$1"
}

not_ok() {
  FAIL=$((FAIL + 1))
  printf 'FAIL - %s\n' "$1"
}

assert_eq() {
  local name=$1 expected=$2 actual=$3
  if [[ $actual == "$expected" ]]; then
    ok "$name"
  else
    not_ok "$name (expected '$expected', got '$actual')"
  fi
}

assert_contains() {
  local name=$1 needle=$2 file=$3
  if grep -qF -- "$needle" "$file"; then
    ok "$name"
  else
    not_ok "$name (missing '$needle' in $file)"
  fi
}

assert_not_contains() {
  local name=$1 needle=$2 file=$3
  if grep -qF -- "$needle" "$file" 2>/dev/null; then
    not_ok "$name (unexpected '$needle' in $file)"
  else
    ok "$name"
  fi
}

assert_string_contains() {
  local name=$1 needle=$2 haystack=$3
  if [[ $haystack == *"$needle"* ]]; then
    ok "$name"
  else
    not_ok "$name (missing '$needle' in '$haystack')"
  fi
}

assert_file() {
  local name=$1 file=$2
  if [[ -f $file ]]; then
    ok "$name"
  else
    not_ok "$name (missing $file)"
  fi
}

assert_no_file() {
  local name=$1 file=$2
  if [[ ! -e $file ]]; then
    ok "$name"
  else
    not_ok "$name (unexpected $file)"
  fi
}

# --- fake ISO ---------------------------------------------------------------

ISO_SRC="$TMP/isoroot"
mkdir -p "$ISO_SRC/casper"
printf 'KERNEL-MINT' >"$ISO_SRC/casper/vmlinuz"
printf 'INITRD-MINT' >"$ISO_SRC/casper/initrd.lz"
( cd "$ISO_SRC" && bsdtar -cf "$TMP/fake.iso" casper )

# --- pure helpers -----------------------------------------------------------

assert_eq "sanitize_name builds a safe tag" \
  "linux-mint-27-cinnamon-64bit" \
  "$(sanitize_name 'Linux Mint 27 Cinnamon 64bit')"

EDITION=cinnamon
if (validate_iso_name "linuxmint-27-cinnamon-64bit.iso") 2>/dev/null; then
  ok "validate_iso_name accepts a normal release name"
else
  not_ok "validate_iso_name accepts a normal release name"
fi

if (validate_iso_name "bad name.iso") 2>/dev/null; then
  not_ok "validate_iso_name rejects spaces"
else
  ok "validate_iso_name rejects spaces"
fi

if (validate_edition) 2>/dev/null; then
  ok "validate_edition accepts cinnamon"
else
  not_ok "validate_edition accepts cinnamon"
fi
EDITION=kde
if (validate_edition) 2>/dev/null; then
  not_ok "validate_edition rejects kde"
else
  ok "validate_edition rejects kde"
fi
EDITION=cinnamon

for rel in latest 27 22.3; do
  RELEASE=$rel
  if (validate_release) 2>/dev/null; then
    ok "validate_release accepts $rel"
  else
    not_ok "validate_release accepts $rel"
  fi
done
RELEASE=bad
if (validate_release) 2>/dev/null; then
  not_ok "validate_release rejects bad"
else
  ok "validate_release rejects bad"
fi
RELEASE=latest

# --- ISO inspection ---------------------------------------------------------

iso_inspect "$TMP/fake.iso"
assert_eq "iso_inspect finds the casper kernel" "casper/vmlinuz" \
  "${ISO_KERNEL_MEMBER[linux]}"
assert_eq "iso_inspect finds the casper initrd" "casper/initrd.lz" \
  "${ISO_INITRAMFS[linux]}"
assert_eq "iso_inspect sets the staged kernel name" "vmlinuz" "$ISO_STAGE_KERNEL"
assert_eq "iso_inspect sets the staged initrd name" "initrd.lz" "$ISO_STAGE_INITRD"
assert_eq "iso_inspect lists one bootable image" "linux" "${ISO_KERNELS[*]}"

# --- command line -----------------------------------------------------------

STORE_UUID="AAAA-BBBB"
ISO_REL="linuxmint/test.iso"
TORAM=0
SPLASH=0
EXTRA_KERNEL_PARAMS=""
DEFAULT_KERNEL_PARAMS=""
LEGACY_KERNEL_PARAMS="noapic noacpi irqpoll nomodeset"
build_iso_cmdline
assert_string_contains "cmdline boots casper" "boot=casper" "$CMDLINE"
assert_string_contains "cmdline points iso-scan at the stored ISO" \
  "iso-scan/filename=/linuxmint/test.iso" "$CMDLINE"
assert_string_contains "cmdline sets the casper user" "username=mint" "$CMDLINE"
assert_string_contains "cmdline sets the casper hostname" "hostname=mint" "$CMDLINE"
assert_string_contains "cmdline disables quiet by default" "noquiet nosplash" "$CMDLINE"
if [[ $CMDLINE == *toram* ]]; then
  not_ok "toram is off by default"
else
  ok "toram is off by default"
fi
assert_string_contains "legacy cmdline adds compatibility parameters" \
  "noapic noacpi irqpoll nomodeset" "$CMDLINE_LEGACY"
assert_string_contains "legacy cmdline keeps the ISO parameters" \
  "iso-scan/filename=/linuxmint/test.iso" "$CMDLINE_LEGACY"

SPLASH=1
build_iso_cmdline
assert_string_contains "--splash uses quiet splash" "quiet splash" "$CMDLINE"
assert_string_contains "legacy entry stays verbose" "noquiet nosplash" "$CMDLINE_LEGACY"
SPLASH=0

TORAM=1
build_iso_cmdline
assert_string_contains "--toram passes toram" "toram" "$CMDLINE"
assert_string_contains "--toram also applies to the legacy entry" "toram" "$CMDLINE_LEGACY"
TORAM=0

EXTRA_KERNEL_PARAMS="locale=es_ES"
build_iso_cmdline
assert_string_contains "extra kernel parameters are appended" "locale=es_ES" "$CMDLINE"
EXTRA_KERNEL_PARAMS=""

# --- shared state for the loader tests --------------------------------------

prepare_state() {
  rm -rf "${TMP:?}/esp" "${TMP:?}/store" "${TMP:?}/boot"
  mkdir -p "$TMP/esp" "$TMP/store" "$TMP/boot"
  ESP="$TMP/esp"
  STORE="$TMP/store"
  BOOT="$TMP/boot"
  STORE_UUID="AAAA-BBBB"
  TAG="test-iso"
  EDITION=cinnamon
  ISO_KERNELS=(linux)
  declare -gA ISO_KERNEL_MEMBER=([linux]="casper/vmlinuz")
  declare -gA ISO_INITRAMFS=([linux]="casper/initrd.lz")
  declare -gA ISO_FALLBACK=()
  ISO_STAGE_KERNEL=vmlinuz
  ISO_STAGE_INITRD=initrd.lz
  ISO_REL="linuxmint/test.iso"
  CMDLINE="boot=casper iso-scan/filename=/linuxmint/test.iso username=mint hostname=mint noquiet nosplash"
  CMDLINE_LEGACY="$CMDLINE noapic noacpi irqpoll nomodeset"
  TIMEOUT=5
  LEGACY=0
  GRUB_REGENERATE=0
  UEFI=1
  ESP_DISK=/dev/fake
  ESP_PARTNUM=1
  DRY_RUN=0
  STAGE_ESP=""
  STAGE_STORE=""
  ISO_FILE="$TMP/fake.iso"
}

# --- systemd-boot -----------------------------------------------------------

prepare_state
loader_systemd_boot_add

assert_file "systemd-boot creates the main entry" \
  "$ESP/loader/entries/linuxmint-test-iso.conf"
assert_contains "systemd-boot entry uses the ESP path" \
  "linux   /linuxmint/test-iso/vmlinuz" \
  "$ESP/loader/entries/linuxmint-test-iso.conf"
assert_contains "systemd-boot entry loads the initrd" \
  "initrd  /linuxmint/test-iso/initrd.lz" \
  "$ESP/loader/entries/linuxmint-test-iso.conf"
assert_contains "systemd-boot entry passes the ISO cmdline" \
  "options $CMDLINE" \
  "$ESP/loader/entries/linuxmint-test-iso.conf"
assert_file "systemd-boot stages the kernel on the ESP" \
  "$ESP/linuxmint/test-iso/vmlinuz"
assert_eq "staged kernel content matches the ISO" \
  "KERNEL-MINT" "$(cat "$ESP/linuxmint/test-iso/vmlinuz")"
assert_eq "staged initrd content matches the ISO" \
  "INITRD-MINT" "$(cat "$ESP/linuxmint/test-iso/initrd.lz")"

loader_systemd_boot_add
assert_eq "systemd-boot entries are idempotent" "1" \
  "$(find "$ESP/loader/entries" -name 'linuxmint-test-iso*.conf' | wc -l)"

LEGACY=1
loader_systemd_boot_add
assert_file "systemd-boot creates a legacy entry" \
  "$ESP/loader/entries/linuxmint-test-iso-legacy.conf"
assert_contains "legacy entry adds compatibility flags" "nomodeset" \
  "$ESP/loader/entries/linuxmint-test-iso-legacy.conf"
LEGACY=0

loader_systemd_boot_remove
assert_no_file "systemd-boot removes its entries" \
  "$ESP/loader/entries/linuxmint-test-iso.conf"
assert_no_file "systemd-boot removes the legacy entry" \
  "$ESP/loader/entries/linuxmint-test-iso-legacy.conf"

# --- GRUB -------------------------------------------------------------------

prepare_state
GRUB_CUSTOM_FILE="$TMP/grub.d/40_linuxmint_iso"
loader_grub_add

assert_file "GRUB creates the grub.d fragment" "$GRUB_CUSTOM_FILE"
# shellcheck disable=SC2016 # asserting literal GRUB syntax
assert_contains "GRUB fragment keeps the exec header" 'exec tail -n +3 "$0"' "$GRUB_CUSTOM_FILE"
assert_contains "GRUB roots on the ISO partition" \
  "search --no-floppy --set=root --fs-uuid AAAA-BBBB" "$GRUB_CUSTOM_FILE"
# shellcheck disable=SC2016 # asserting literal GRUB syntax
assert_contains "GRUB loop-mounts the ISO" 'loopback loop $isofile' "$GRUB_CUSTOM_FILE"
assert_contains "GRUB sets the ISO path" 'set isofile="/linuxmint/test.iso"' "$GRUB_CUSTOM_FILE"
assert_contains "GRUB reads the kernel inside the ISO" \
  "linux (loop)/casper/vmlinuz $CMDLINE --" "$GRUB_CUSTOM_FILE"
assert_contains "GRUB reads the initrd inside the ISO" \
  "initrd (loop)/casper/initrd.lz" "$GRUB_CUSTOM_FILE"

loader_grub_add
assert_eq "GRUB block is idempotent" "1" \
  "$(grep -c 'BEGIN linuxmint-diskboot: test-iso' "$GRUB_CUSTOM_FILE")"

loader_grub_remove
assert_not_contains "GRUB removes its block" \
  "BEGIN linuxmint-diskboot: test-iso" "$GRUB_CUSTOM_FILE"

# --- Limine -----------------------------------------------------------------

prepare_state
loader_limine_add

assert_file "Limine writes limine.conf on the FAT partition" "$ESP/limine.conf"
assert_contains "Limine uses the uuid() volume" \
  "path: uuid(AAAA-BBBB):/linuxmint/test-iso/vmlinuz" "$ESP/limine.conf"
assert_contains "Limine loads the initrd as a module" \
  "module_path: uuid(AAAA-BBBB):/linuxmint/test-iso/initrd.lz" "$ESP/limine.conf"
assert_contains "Limine passes the ISO cmdline" \
  "cmdline: $CMDLINE" "$ESP/limine.conf"
assert_file "Limine stages the kernel on the FAT store" \
  "$STORE/linuxmint/test-iso/vmlinuz"

loader_limine_add
assert_eq "Limine block is idempotent" "1" \
  "$(grep -c 'BEGIN linuxmint-diskboot: test-iso' "$ESP/limine.conf")"

loader_limine_remove
assert_not_contains "Limine removes its block" \
  "BEGIN linuxmint-diskboot: test-iso" "$ESP/limine.conf"

# Without an ESP, Limine writes its config to the FAT store (BIOS setups).
prepare_state
ESP=""
loader_limine_add
assert_file "Limine falls back to the store when there is no ESP" \
  "$STORE/limine.conf"
assert_contains "the store config still uses uuid()" \
  "path: uuid(AAAA-BBBB):/linuxmint/test-iso/vmlinuz" "$STORE/limine.conf"
loader_limine_remove
assert_not_contains "Limine removes the store block" \
  "BEGIN linuxmint-diskboot: test-iso" "$STORE/limine.conf"

# --- rEFInd -----------------------------------------------------------------

prepare_state
mkdir -p "$ESP/EFI/refind"
loader_refind_add

assert_file "rEFInd updates refind.conf" "$ESP/EFI/refind/refind.conf"
assert_contains "rEFInd sets the loader" \
  "loader /linuxmint/test-iso/vmlinuz" "$ESP/EFI/refind/refind.conf"
assert_contains "rEFInd sets the initrd" \
  "initrd /linuxmint/test-iso/initrd.lz" "$ESP/EFI/refind/refind.conf"
assert_contains "rEFInd quotes the ISO cmdline" \
  "options \"$CMDLINE\"" "$ESP/EFI/refind/refind.conf"

loader_refind_remove
assert_not_contains "rEFInd removes its block" \
  "BEGIN linuxmint-diskboot: test-iso" "$ESP/EFI/refind/refind.conf"

# --- EFI stub ---------------------------------------------------------------

prepare_state
: >"$EFI_LOG"
loader_efistub_add

assert_file "EFI stub copies the kernel as .efi" \
  "$ESP/EFI/linuxmint/test-iso/vmlinuz.efi"
assert_file "EFI stub stores the initrd" \
  "$ESP/EFI/linuxmint/test-iso/initrd.lz"
assert_contains "EFI stub registers a NVRAM entry" \
  "--label Linux Mint Live ISO (test-iso, cinnamon)" "$EFI_LOG"
assert_contains "EFI stub passes the initrd path" \
  'initrd=\EFI\linuxmint\test-iso\initrd.lz' "$EFI_LOG"

loader_efistub_remove
assert_no_file "EFI stub removes its directory" "$ESP/EFI/linuxmint/test-iso"

# --- ESP staging size estimation --------------------------------------------

prepare_state
stage_expected=$(
  bsdtar -tvf "$ISO_FILE" 2>/dev/null |
    awk '$NF == "casper/vmlinuz" || $NF == "casper/initrd.lz" { sum += $5 } END { print sum + 0 }'
)
assert_eq "estimate_esp_staging sums kernel and initrd sizes" \
  "$stage_expected" "$(estimate_esp_staging)"

# --- checksum verification --------------------------------------------------

prepare_state
SUMS_DIR="$TMP/sums"
mkdir -p "$SUMS_DIR"
cp "$TMP/fake.iso" "$TMP/verify.iso"
SUM=$(iso_sha256 "$TMP/verify.iso")
printf '%s *linuxmint-27-cinnamon-64bit.iso\n' "$SUM" >"$SUMS_DIR/sha256sum.txt"
cat >"$FAKEBIN/curl" <<'EOF'
#!/usr/bin/env bash
for arg in "$@"; do
  url=$arg
done
printf '%s' "${url##*/}"
EOF
chmod +x "$FAKEBIN/curl"
curl() { cat "$SUMS_DIR/sha256sum.txt"; }
export -f curl
if ( iso_verify "$TMP/verify.iso" "https://example.invalid/27/linuxmint-27-cinnamon-64bit.iso" ) >/dev/null 2>&1; then
  ok "iso_verify accepts a matching sha256sum.txt"
else
  not_ok "iso_verify accepts a matching sha256sum.txt"
fi
printf '%064d *linuxmint-27-cinnamon-64bit.iso\n' 0 >"$SUMS_DIR/sha256sum.txt"
if ( iso_verify "$TMP/verify.iso" "https://example.invalid/27/linuxmint-27-cinnamon-64bit.iso" ) >/dev/null 2>&1; then
  not_ok "iso_verify rejects a mismatched checksum"
else
  ok "iso_verify rejects a mismatched checksum"
fi
assert_no_file "iso_verify deletes the corrupted download" "$TMP/verify.iso"
unset -f curl
rm -f "$FAKEBIN/curl"

# --- ISO resolution --------------------------------------------------------

ISO_STORE="$TMP/store-iso"
mkdir -p "$ISO_STORE"

ISO_PLAN_ONLY=0
ISO_INSPECT_FILE=""
DRY_RUN=1
DOWNLOAD=0
STORE="$ISO_STORE"
ISO_SOURCE="$TMP/fake.iso"
TAG=""
FORCE=0
STORE_AVAIL=10000000000

if resolve_iso >/dev/null 2>&1; then
  ok "dry-run resolves an ISO given with --iso"
else
  not_ok "dry-run resolves an ISO given with --iso"
fi
assert_eq "dry-run inspects the --iso source without copying it" \
  "$TMP/fake.iso" "$ISO_INSPECT_FILE"
assert_no_file "dry-run does not copy the ISO into the store" \
  "$ISO_STORE/linuxmint/fake.iso"
assert_eq "the tag is derived from the ISO name" "fake" "$TAG"
assert_eq "the kernels are read from the source ISO" "linux" "${ISO_KERNELS[*]}"

# `--download --dry-run` with no ISO on disk must not fail: it reports a plan.
ISO_PLAN_ONLY=0
DOWNLOAD=1
ISO_SOURCE=""
TAG=""
STORE_UUID="AAAA-BBBB"
mirror_latest_iso() { printf '%s\n' "https://example.invalid/27/linuxmint-27-cinnamon-64bit.iso"; }
remote_size() { printf '1000'; }

if resolve_iso >/dev/null 2>&1; then
  ok "dry-run --download works without a local ISO"
else
  not_ok "dry-run --download works without a local ISO"
fi
assert_eq "dry-run --download switches to plan-only" "1" "$ISO_PLAN_ONLY"
assert_eq "plan-only keeps a usable staged kernel name" "vmlinuz" "$ISO_STAGE_KERNEL"
assert_eq "plan-only derives the tag from the URL" "linuxmint-27-cinnamon-64bit" "$TAG"
assert_eq "plan-only does not claim kernels it did not read" "0" "${#ISO_KERNELS[@]}"

# A real (non-dry-run) run copies the ISO into the store and inspects it.
ISO_PLAN_ONLY=0
DRY_RUN=0
DOWNLOAD=0
ISO_SOURCE="$TMP/fake.iso"
TAG="copied"
FORCE=0
STORE="$ISO_STORE"

if resolve_iso >/dev/null 2>&1; then
  ok "a normal run copies the ISO into the store"
else
  not_ok "a normal run copies the ISO into the store"
fi
assert_file "the ISO is stored under <store>/linuxmint" \
  "$ISO_STORE/linuxmint/fake.iso"
assert_eq "the stored ISO is the one that gets inspected" \
  "$ISO_STORE/linuxmint/fake.iso" "$ISO_FILE"
assert_eq "an explicit tag is kept" "copied" "$TAG"

# --- dry-run ----------------------------------------------------------------

prepare_state
DRY_RUN=1
loader_systemd_boot_add >/dev/null 2>&1
assert_no_file "dry-run does not write entries" \
  "$ESP/loader/entries/linuxmint-test-iso.conf"
DRY_RUN=0

# --- CLI smoke tests --------------------------------------------------------

if "$ROOT_DIR/bin/linuxmint-diskboot" --help >/dev/null 2>&1; then
  ok "CLI --help exits successfully"
else
  not_ok "CLI --help exits successfully"
fi

if "$ROOT_DIR/bin/linuxmint-diskboot" version 2>/dev/null | grep -q '^linuxmint-diskboot 0\.1\.0$'; then
  ok "CLI version prints the tool name and version"
else
  not_ok "CLI version prints the tool name and version"
fi

if "$ROOT_DIR/bin/linuxmint-diskboot" --definitely-not-an-option >/dev/null 2>&1; then
  not_ok "CLI rejects unknown options"
else
  ok "CLI rejects unknown options"
fi

if "$ROOT_DIR/bin/linuxmint-diskboot" list --store "$TMP/does-not-exist" >/dev/null 2>&1; then
  ok "CLI list does not fail when the store is missing"
else
  not_ok "CLI list does not fail when the store is missing"
fi

# ---------------------------------------------------------------------------

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
if ((FAIL > 0)); then
  exit 1
fi