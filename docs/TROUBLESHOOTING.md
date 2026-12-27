# Troubleshooting

## Start here

Run these read-only diagnostics first:

```bash
sudo linuxmint-diskboot detect
sudo linuxmint-diskboot list
lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINTS
```

Then preview the exact changes:

```bash
sudo linuxmint-diskboot add --iso /path/to/linuxmint-27-cinnamon-64bit.iso \
  --store /mnt/mintiso --dry-run
```

## "store is not a mountpoint" / "store is not FAT32/vfat"

Mount the FAT32 partition first and pass its mountpoint with `--store`:

```bash
sudo mount /dev/nvme0n1pN /mnt/mintiso
sudo linuxmint-diskboot add --download --store /mnt/mintiso
```

The store must be `vfat` because the firmware and the boot loaders need to read
the staged kernel and initrd from FAT.

## "not enough space on the ESP"

Mint 27's `casper/initrd.lz` is ~95 MiB and `casper/vmlinuz` is ~17 MiB. If
systemd-boot, rEFInd or the EFI stub is selected and the ESP is mounted
separately from `--store`, that much space is needed on the ESP. Use a large
FAT32 store as the ESP, or disable those loaders and use GRUB/Limine, which do
not stage onto the ESP.

## "the ISO is 4 GiB or larger and cannot be stored on FAT32"

FAT32 cannot store files >= 4 GiB. Current Linux Mint ISOs are around 3 GiB, so
this usually means a custom or combined image. Use a smaller official ISO.

## "no casper/vmlinuz" or "no matching initrd found"

The selected file is not a standard Linux Mint ISO. Check with:

```bash
bsdtar -tf /path/to/your.iso | grep '^casper/'
```

Expected entries include `casper/vmlinuz` and `casper/initrd.lz`.

## "checksum mismatch"

The download is deleted on mismatch. Retry, use another `--mirror`, or download
the ISO manually and pass it with `--iso`. You can verify manually with:

```bash
cd /path/to/iso-directory
sha256sum -c sha256sum.txt --ignore-missing
```

## Boot menu entry appears, but casper drops to `(initramfs)` prompt

1. Check that `iso-scan/filename` matches the actual path on the FAT store:
   it must start with `/` and be relative to the partition root, e.g.
   `/linuxmint/linuxmint-27-cinnamon-64bit.iso`.
2. Verify the ISO is on a partition casper can see at boot (FAT32 or ext4).
3. Add `--legacy` for a compatibility-mode entry (`nomodeset noapic noacpi
   irqpoll`) when the GPU or ACPI causes a hang.
4. If the machine has little RAM, avoid `--toram`; casper will loop-mount the
   ISO from disk instead.

## Secure Boot blocks the entry

The staged kernel and initrd are not signed. Disable Secure Boot, or enroll your
own key and sign the boot chain.

## Nothing appears in the boot menu after `add`

- systemd-boot: run `bootctl list` and check the default entry / timeout.
- GRUB: `add` runs `grub-mkconfig` unless `--no-grub-update` was used. Check
  `/etc/grub.d/40_linuxmint_iso` and your `grub.cfg`.
- Limine: check `limine.conf` (on the ESP or the store) and that the Limine
  binary is installed (`loader install limine`).
- rEFInd: check `$ESP/EFI/refind/refind.conf` and that rEFInd is installed.
- EFI stub: check `efibootmgr -v`; `remove` deletes entries prefixed with
  `Linux Mint Live ISO (`.

## Removing everything

```bash
sudo linuxmint-diskboot remove --tag <tag> --delete-iso
```

This removes the marked blocks, staged kernel/initrd and the ISO. Your installed
system is not modified.