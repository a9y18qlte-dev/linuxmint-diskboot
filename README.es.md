# linuxmint-diskboot

[![CI](https://github.com/a9y18qlte-dev/linuxmint-diskboot/actions/workflows/ci.yml/badge.svg)](https://github.com/a9y18qlte-dev/linuxmint-diskboot/actions/workflows/ci.yml)
[![Licencia: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Arranca el **ISO live de Linux Mint desde un disco interno**, sin USB, desde
**cualquier** gestor de arranque: systemd-boot, GRUB, Limine, rEFInd o EFI stub.

Read this in: [English](README.md)

---

## Qué hace

1. Descarga (o copia) un ISO de Linux Mint a una partición FAT32 del disco interno.
2. Verifica el SHA256 publicado en el `sha256sum.txt` de la release.
3. Extrae `/casper/vmlinuz` y `/casper/initrd.lz`.
4. Escribe entradas de arranque para los gestores que ya tengas instalados.
5. Al reiniciar eliges **Linux Mint Live ISO** y arranca el entorno live con el
   instalador, igual que con un USB.

El ISO se queda en el disco: `casper` lo localiza con `iso-scan/filename` y
monta su squashfs como root live. No se escribe nada dentro del ISO y tu sistema
actual sigue arrancando normal.

> [!WARNING]
> Esta herramienta **no** crea ni redimensiona particiones. Necesitas una
> partición FAT32 montada con espacio suficiente (4 GiB sobran). Haz copia de
> seguridad antes de tocar particiones y deja que el instalador de Linux Mint
> haga la instalación real.

## Requisitos

- Linux con bash 5+, `util-linux`, `coreutils`, `findmnt`, `blkid`, `lsblk`
- `curl` y `sha256sum` para descargas y verificación
- `libarchive` (`bsdtar`) para leer el ISO y extraer kernel/initrd
- Uno de: `systemd` (bootctl), `grub`, `limine`, `refind`
- UEFI para systemd-boot, rEFInd y EFI stub; GRUB y Limine funcionan también en BIOS
- Una **partición FAT32 montada** con ~4 GiB libres para el ISO (el ESP sirve si
  tiene espacio, pero normalmente es demasiado pequeño)
- Secure Boot desactivado, o cadena de arranque firmada

En Linux Mint / Ubuntu / Debian:

```bash
sudo apt install --no-install-recommends libarchive-tools curl
```

## Inicio rápido

### 1. Prepara una partición FAT32

Si ya tienes una partición FAT32 montada con 4 GiB libres, salta este paso y usa
su punto de montaje en `--store`.

```bash
lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINTS
sudo sgdisk --new=0:0:+4G --typecode=0:0700 --change-name=0:MINTISO /dev/nvme0n1
sudo partprobe /dev/nvme0n1
sudo mkfs.vfat -F 32 -n MINTISO /dev/nvme0n1pN   # N es la nueva partición
sudo mkdir -p /mnt/mintiso
sudo mount /dev/nvme0n1pN /mnt/mintiso
```

### 2. Añade el ISO al menú de arranque

```bash
jj git clone https://github.com/a9y18qlte-dev/linuxmint-diskboot.git
cd linuxmint-diskboot
sudo ./install.sh              # o: sudo make install

sudo linuxmint-diskboot detect
sudo linuxmint-diskboot add --download --store /mnt/mintiso
```

Por defecto baja la release estable más nueva (`27` hoy) y la edición
`cinnamon` desde `https://mirrors.edge.kernel.org/linuxmint/stable/`. Puedes
fijar otra con `--release 22.3 --edition xfce`.

Para elegir un gestor concreto:

```bash
sudo linuxmint-diskboot add systemd-boot --iso ~/Descargas/linuxmint-27-cinnamon-64bit.iso --store /mnt/mintiso
sudo linuxmint-diskboot add grub --download --store /mnt/mintiso
sudo linuxmint-diskboot add limine --download --release 22.3 --edition xfce --store /mnt/mintiso
```

### 3. Arranca

Reinicia y elige **Linux Mint Live ISO (<tag>)**. Arranca el live normal; ejecuta
el instalador desde ahí.

### 4. Limpieza tras instalar

```bash
sudo linuxmint-diskboot remove --tag linuxmint-27-cinnamon-64bit --delete-iso
```

Se eliminan las entradas y los archivos temporales del ISO; tu instalación nueva
no se toca.

## Cómo arranca el ISO

Parámetros del `grub.cfg` oficial de Linux Mint adaptados a disco interno:

| Parámetro | Valor |
| --- | --- |
| `boot` | `casper` |
| `iso-scan/filename` | `/linuxmint/<iso>.iso` (ruta absoluta desde la partición) |
| `username`, `hostname` | `mint`, `mint` |
| quiet | `noquiet nosplash` por defecto; `quiet splash` con `--splash` |
| `toram` | solo con `--toram` |
| `--legacy` | añade `noapic noacpi irqpoll nomodeset` (modo compatibilidad) |

| Gestor | Firmware | Mecanismo |
| --- | --- | --- |
| systemd-boot | UEFI | kernel + initrd en `ESP/linuxmint/<tag>/` |
| GRUB | UEFI, BIOS | `loopback loop` sobre el ISO (`/etc/grub.d/40_linuxmint_iso`) |
| Limine | UEFI, BIOS | kernel + initrd en el store FAT, rutas `uuid(...)` |
| rEFInd | UEFI | kernel + initrd en `ESP/linuxmint/<tag>/` |
| EFI stub | UEFI | kernel copiado como `.efi` + `efibootmgr` (opt-in) |

Más detalles: [docs/BOOTLOADERS.md](docs/BOOTLOADERS.md) y
[docs/HOW-IT-WORKS.md](docs/HOW-IT-WORKS.md).

## Comandos y opciones

`add`, `remove`, `list`, `detect`, `download`, `loader install NAME`, `help`,
`version`. Opciones principales: `--iso`, `--download`, `--release`,
`--edition`, `--store`, `--esp`, `--tag`, `--legacy`, `--toram`, `--splash`,
`--kernel-params`, `--dry-run`, `--yes`. Ver `linuxmint-diskboot --help`.

Archivo de configuración opcional: `/etc/linuxmint-diskboot.conf` (plantilla en
[config/linuxmint-diskboot.conf.example](config/linuxmint-diskboot.conf.example)).

## Desarrollo

```bash
make check          # ShellCheck + tests herméticos
bash tests/run.sh
```

Licencia MIT. Proyecto no afiliado a Linux Mint.