# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and this project adheres to [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.0] - 2026-12-26

First release, adapted from `cachyos-diskboot` to the Linux Mint casper layout.

### Added

- `add` command: download or copy a Linux Mint ISO to a mounted FAT32 partition,
  verify the SHA256 in `sha256sum.txt`, extract `/casper/vmlinuz` and
  `/casper/initrd.lz`, and write boot entries.
- Mirror discovery for the latest stable release (`--release latest`, or pin
  `27`, `22.3`, ...) and editions `cinnamon`, `mate`, `xfce`.
- Boot loader backends:
  - systemd-boot (UEFI): kernel and initrd staged in `ESP/linuxmint/<tag>/`,
    entries in `loader/entries/`.
  - GRUB (UEFI and BIOS): `loopback` entries in an executable
    `/etc/grub.d/40_linuxmint_iso` fragment.
  - Limine (UEFI and BIOS): kernel and initrd staged on the FAT store with
    `uuid(<fs-uuid>):/...` paths.
  - rEFInd (UEFI): `menuentry` blocks in `refind.conf`.
  - EFI stub (UEFI): kernel copied as `.efi` plus `efibootmgr` NVRAM entries.
- `remove` command with optional ISO deletion.
- `list`, `detect` and `download` commands.
- `loader install NAME` for systemd-boot, GRUB, Limine, rEFInd and the EFI stub.
- Casper command line modeled on the official Linux Mint `grub.cfg`:
  `boot=casper iso-scan/filename=... username=mint hostname=mint`, with
  `--toram`, `--splash`, extra parameters and a `--legacy` compatibility entry
  (`noapic noacpi irqpoll nomodeset`).
- Safety checks: root, FAT32 mountpoint, free space on the store and the ESP,
  FAT32 4 GiB file limit, checksum verification and kernel/initrd presence.
- `--dry-run` mode that prints every command and file without changing
  anything.
- Marked blocks make every operation idempotent and removable.
- Configuration file in `/etc/linuxmint-diskboot.conf` with every option
  overridable on the command line.
- bash, zsh and fish completions.
- Hermetic test suite with a fake casper ISO and fake boot loader tools.
- CI workflow running ShellCheck, the test suite and an install-layout check.