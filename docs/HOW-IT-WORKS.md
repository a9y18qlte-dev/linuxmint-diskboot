# How it works

## Linux Mint's live boot (casper)

Linux Mint ISOs are built with `casper` on top of Ubuntu/Debian. Their relevant
contents are:

```text
/boot/grub/grub.cfg         official menu entries
/casper/vmlinuz             live kernel
/casper/initrd.lz           casper initramfs
/casper/filesystem.squashfs live root filesystem
```

When booting from a hard disk instead of a USB stick, casper needs to know where
the ISO is. The official `grub.cfg` passes:

```text
boot=casper iso-scan/filename=${iso_path} username=mint hostname=mint quiet splash --
```

`iso-scan/filename` is an absolute path from the root of whichever block device
contains the ISO. `linuxmint-diskboot` puts the ISO at
`<store>/linuxmint/<iso-name>.iso` and passes
`iso-scan/filename=/linuxmint/<iso-name>.iso`. casper scans block devices,
mounts the ISO and uses its squashfs as the live root.

## Download and verification

`--download` resolves the newest release directory from the mirror index when
`--release=latest` (or uses the pinned release), then picks the ISO for
`--edition` (cinnamon, mate or xfce). The SHA256 is looked up by file name in
`sha256sum.txt` in the same release directory. A mismatch deletes the download
and aborts before any boot configuration is written.

## Staging

GRUB can read the ISO directly with `loopback`, so it needs no extracted files.
systemd-boot, Limine, rEFInd and the EFI stub need the kernel and initrd on a
FAT filesystem, so they are extracted from `/casper/` into
`<esp|store>/linuxmint/<tag>/` (`vmlinuz` and `initrd.lz`).

## Idempotency and removal

Every generated config file section is wrapped in markers:

```text
# BEGIN linuxmint-diskboot: <tag>
...
# END linuxmint-diskboot: <tag>
```

Re-running `add` replaces only that tag's block. `remove` deletes the blocks,
the staged files and (with `--delete-iso`) the ISO itself. Nothing else in your
boot configuration is touched.

## Safety checks

- root privileges
- `--store` is a mounted FAT32 (`vfat`) filesystem, with a readable UUID
- enough free space on the store and, when needed, on the ESP
- ISO smaller than 4 GiB (FAT32 file size limit)
- valid ISO name, tag, release, edition and timeout
- SHA256 checksum for downloads
- kernel and initrd present in the ISO before writing entries
- `--dry-run` prints every command and generated file without modifying anything