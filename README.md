# linuxmint-diskboot

[![CI](https://github.com/a9y18qlte-dev/linuxmint-diskboot/actions/workflows/ci.yml/badge.svg)](https://github.com/a9y18qlte-dev/linuxmint-diskboot/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Boot the **Linux Mint live ISO from an internal disk**, without a USB stick, from
**any** boot loader: systemd-boot, GRUB, Limine, rEFInd or the EFI stub.

Read this in: [Español](README.es.md)

---

## What it does

1. Downloads (or copies) a Linux Mint ISO to a FAT32 partition on your internal disk.
2. Verifies the SHA256 published in the release's `sha256sum.txt`.
3. Extracts `/casper/vmlinuz` and `/casper/initrd.lz`.
4. Writes boot entries for the boot loaders you already use.
5. On the next reboot you pick **Linux Mint Live ISO** and the live system starts
   exactly as if you had used a USB stick — installer, desktop and all.

The ISO stays on disk, so casper's `iso-scan` hook finds it by path and mounts
its squashfs as the live root. Nothing is written to the ISO itself, and your
existing system keeps booting normally.

Typical use case: you already run Linux, you want to install Linux Mint, and you
do not have a spare USB stick (or writing one is too slow).

> [!WARNING]
> This tool does **not** create or resize partitions. You need a mounted FAT32
> partition with enough free space (4 GiB is plenty). Back up your data before
> touching partitions, and let the Linux Mint installer do the real installation.

## Requirements

- Linux with bash 5+, `util-linux`, `coreutils`, `findmnt`, `blkid`, `lsblk`
- `curl` and `sha256sum` for downloads and checksum verification
- `libarchive` (`bsdtar`) to read the ISO and extract the kernel/initrd
- One of: `systemd` (bootctl), `grub`, `limine`, `refind`
- UEFI for systemd-boot, rEFInd and the EFI stub; GRUB and Limine work on both
  UEFI and BIOS
- A **mounted FAT32 partition** with at least ~4 GiB free to store the ISO
  (the ESP works too, but it is usually too small)
- Secure Boot disabled, or a signed boot chain (the live ISO and the staged
  kernels are not signed)

On Linux Mint / Ubuntu / Debian:

```bash
sudo apt install --no-install-recommends libarchive-tools curl
```

## Quick start

### 1. Prepare a FAT32 partition

If you already have a mounted FAT32 partition with 4 GiB free, skip this step
and use its mountpoint as `--store`.

The safe way is to create a **new** partition in free space. Do not shrink a
mounted root filesystem while it is in use. Example for a GPT disk with free
space at the end (`/dev/nvme0n1` — replace it with your disk):

```bash
lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINTS
sudo sgdisk --new=0:0:+4G --typecode=0:0700 --change-name=0:MINTISO /dev/nvme0n1
sudo partprobe /dev/nvme0n1
sudo mkfs.vfat -F 32 -n MINTISO /dev/nvme0n1pN   # N is the new partition
sudo mkdir -p /mnt/mintiso
sudo mount /dev/nvme0n1pN /mnt/mintiso
```

`0700` is the Microsoft basic data type, which works fine for a plain FAT32
store. If you want the store to be your ESP instead, pass `--store /boot/efi`
and make sure it has enough space.

### 2. Add the live ISO to the boot menu

```bash
jj git clone https://github.com/a9y18qlte-dev/linuxmint-diskboot.git
cd linuxmint-diskboot
sudo ./install.sh              # or: sudo make install

sudo linuxmint-diskboot detect   # check ESP, store and loaders
sudo linuxmint-diskboot add --download --store /mnt/mintiso
```

`--download` picks the newest stable release (`27` today) and the `cinnamon`
edition from `https://mirrors.edge.kernel.org/linuxmint/stable/`. Pin another
release or edition with `--release 22.3 --edition xfce`.

`add` without a loader name configures **every boot loader detected** on the
system. The EFI stub is never auto-detected because it has no menu: it is only
configured when you name it explicitly. To target one loader explicitly:

```bash
sudo linuxmint-diskboot add systemd-boot --iso ~/Downloads/linuxmint-27-cinnamon-64bit.iso --store /mnt/mintiso
sudo linuxmint-diskboot add grub         --download --store /mnt/mintiso
sudo linuxmint-diskboot add limine       --download --release 22.3 --edition xfce --store /mnt/mintiso
sudo linuxmint-diskboot add refind       --download --store /mnt/mintiso
sudo linuxmint-diskboot add efistub      --download --store /mnt/mintiso
```

### 3. Boot it

Reboot and choose **Linux Mint Live ISO (<tag>)** in your boot menu. The entry
starts the normal Linux Mint live environment; run the installer from there.

### 4. Clean up after installing Linux Mint

```bash
sudo linuxmint-diskboot remove --tag linuxmint-27-cinnamon-64bit --delete-iso
```

The ISO's boot entries and staged files are removed. Your new Linux Mint
installation is untouched. The FAT32 partition itself is not removed; delete or
reuse it once you no longer need it.

## How the ISO is booted

The live kernel is started with the parameters from the official Linux Mint
`grub.cfg`, pointing casper at the ISO file on disk:

| Parameter | Value |
| --- | --- |
| `boot` | `casper` |
| `iso-scan/filename` | `/linuxmint/<iso-name>.iso` (absolute from the store root) |
| `username`, `hostname` | `mint`, `mint` |
| quiet | `noquiet nosplash` by default; `quiet splash` with `--splash` |
| `toram` | only with `--toram` |
| `--legacy` | adds `noapic noacpi irqpoll nomodeset` (compatibility mode) |

Each loader gets the kernel/initrd in the way it understands best:

| Boot loader | Firmware | Mechanism |
| --- | --- | --- |
| systemd-boot | UEFI | `casper/vmlinuz` + `casper/initrd.lz` staged in `ESP/linuxmint/<tag>/`, entries in `ESP/loader/entries/` |
| GRUB | UEFI, BIOS | `loopback loop` into the ISO from a `/etc/grub.d/40_linuxmint_iso` fragment |
| Limine | UEFI, BIOS | Kernel + initrd staged on the FAT store, `uuid(<fs-uuid>):/...` paths in `limine.conf` (ESP or store) |
| rEFInd | UEFI | Kernel + initrd staged in `ESP/linuxmint/<tag>/`, `menuentry` in `refind.conf` |
| EFI stub | UEFI | Kernel copied as `.efi`, NVRAM entry created with `efibootmgr` (opt-in) |

Details and generated examples: [docs/BOOTLOADERS.md](docs/BOOTLOADERS.md).
Internals: [docs/HOW-IT-WORKS.md](docs/HOW-IT-WORKS.md).

## Commands

| Command | What it does |
| --- | --- |
| `add [loader]` | Copy/download the ISO and create entries (default: all detected) |
| `remove [loader]` | Remove entries and staged files |
| `list` | Show ISO files and installed live entries |
| `detect` | Show firmware, ESP, FAT partitions and detected loaders |
| `download` | Download the latest Linux Mint ISO into the store |
| `loader install NAME` | Install a boot loader (`systemd-boot`, `grub`, `limine`, `refind`, `efistub`) |
| `help`, `version` | Help and version |

Run `linuxmint-diskboot --help` for every option. The most useful ones:

```text
--iso PATH            use an existing ISO instead of downloading
--download            download the latest Linux Mint ISO
--release VERSION     latest (default), 27, 22.3, ...
--edition NAME        cinnamon (default), mate or xfce
--store PATH          mounted FAT32 partition that holds the ISO
--esp PATH            ESP mountpoint (auto-detected by default)
--tag NAME            entry tag (default: the ISO file name)
--legacy              add a compatibility-mode (nomodeset) entry
--toram               load the ISO into RAM (casper toram)
--splash              use quiet splash instead of noquiet nosplash
--kernel-params STR   extra kernel parameters
--install-loader      install the selected loader if it is missing
--dry-run             print commands and file contents, change nothing
--yes                 no confirmation prompt
```

### Installing a boot loader

The tool can also set up the boot loader for you:

```bash
sudo linuxmint-diskboot loader install systemd-boot
sudo linuxmint-diskboot loader install grub --firmware uefi
sudo linuxmint-diskboot loader install grub --firmware bios --disk /dev/sda
sudo linuxmint-diskboot loader install limine
sudo linuxmint-diskboot loader install refind
sudo linuxmint-diskboot loader install efistub
```

Boot manager installation overwrites or registers EFI boot entries. Review the
output of `detect` first, and keep a live USB or your existing entries intact
until the new setup boots.

## Configuration file

Optional settings can live in `/etc/linuxmint-diskboot.conf`:

```bash
STORE=/mnt/mintiso
RELEASE=22.3
EDITION=xfce
TORAM=1
LEGACY=1
```

See [config/linuxmint-diskboot.conf.example](config/linuxmint-diskboot.conf.example).
Command line options always win over the file.

## Why FAT32 and not a normal Linux filesystem?

The firmware, systemd-boot, Limine and rEFInd all need to read the kernel from
FAT. Using one FAT32 partition for the ISO also makes the store visible from
every loader and from the live environment. FAT32 cannot store a single file
larger than 4 GiB, so the tool refuses ISOs of 4 GiB or more (current Linux Mint
ISOs are around 3 GiB).

## Development

```bash
make check          # ShellCheck + hermetic test suite
bash tests/run.sh   # tests only
```

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT. See [LICENSE](LICENSE). This project is not affiliated with Linux Mint.