# fish completion for linuxmint-diskboot
# Install to /usr/share/fish/vendor_completions.d/linuxmint-diskboot.fish

set -l __linuxmint_diskboot_commands add remove list detect download loader help version
set -l __linuxmint_diskboot_loaders systemd-boot grub limine refind efistub all
set -l __linuxmint_diskboot_editions cinnamon mate xfce

complete -c linuxmint-diskboot -f

complete -c linuxmint-diskboot -n "not __fish_seen_subcommand_from $__linuxmint_diskboot_commands" \
    -a add -d 'Copy or download the ISO and create boot entries'
complete -c linuxmint-diskboot -n "not __fish_seen_subcommand_from $__linuxmint_diskboot_commands" \
    -a remove -d 'Remove the ISO entries and staged files'
complete -c linuxmint-diskboot -n "not __fish_seen_subcommand_from $__linuxmint_diskboot_commands" \
    -a list -d 'List installed ISO entries'
complete -c linuxmint-diskboot -n "not __fish_seen_subcommand_from $__linuxmint_diskboot_commands" \
    -a detect -d 'Show firmware, ESP, FAT partitions and loaders'
complete -c linuxmint-diskboot -n "not __fish_seen_subcommand_from $__linuxmint_diskboot_commands" \
    -a download -d 'Download the latest Linux Mint ISO'
complete -c linuxmint-diskboot -n "not __fish_seen_subcommand_from $__linuxmint_diskboot_commands" \
    -a loader -d 'Install a boot loader'
complete -c linuxmint-diskboot -n "not __fish_seen_subcommand_from $__linuxmint_diskboot_commands" \
    -a help -d 'Show help'
complete -c linuxmint-diskboot -n "not __fish_seen_subcommand_from $__linuxmint_diskboot_commands" \
    -a version -d 'Show the version'

# Boot loader arguments for add/remove and `loader install`.
complete -c linuxmint-diskboot -n "__fish_seen_subcommand_from add remove loader install" \
    -a "$__linuxmint_diskboot_loaders"

# Options.
complete -c linuxmint-diskboot -l iso -r -F -d 'Use an existing ISO file'
complete -c linuxmint-diskboot -l download -d 'Download the latest Linux Mint ISO'
complete -c linuxmint-diskboot -l edition -x -a "$__linuxmint_diskboot_editions" -d 'ISO edition'
complete -c linuxmint-diskboot -l mirror -x -d 'Mirror base URL'
complete -c linuxmint-diskboot -l tag -x -d 'Entry tag'
complete -c linuxmint-diskboot -l force -d 'Overwrite existing ISO and entries'
complete -c linuxmint-diskboot -l release -x -d 'Mint release (latest, 27, 22.3, ...)'
complete -c linuxmint-diskboot -l legacy -d 'Add a nomodeset legacy entry'
complete -c linuxmint-diskboot -l toram -d 'Load the ISO into RAM'
complete -c linuxmint-diskboot -l splash -d 'Use quiet splash instead of noquiet nosplash'
complete -c linuxmint-diskboot -l store -r -F -d 'FAT32 partition that holds the ISO'
complete -c linuxmint-diskboot -l esp -r -F -d 'ESP mountpoint'
complete -c linuxmint-diskboot -l boot -r -F -d 'Boot directory'
complete -c linuxmint-diskboot -l kernel-params -x -d 'Extra kernel parameters'
complete -c linuxmint-diskboot -l install-loader -d 'Install the selected loader'
complete -c linuxmint-diskboot -l no-grub-update -d 'Do not run grub-mkconfig'
complete -c linuxmint-diskboot -l delete-iso -d 'With remove: also delete the ISO'
complete -c linuxmint-diskboot -l firmware -x -a 'auto uefi bios' -d 'Firmware mode'
complete -c linuxmint-diskboot -l disk -r -d 'Disk for BIOS installs'
complete -c linuxmint-diskboot -l loader-id -x -d 'Loader and NVRAM label'
complete -c linuxmint-diskboot -l loader -x -a "$__linuxmint_diskboot_loaders" -d 'Boot loader'
complete -c linuxmint-diskboot -l dry-run -d 'Print commands and file contents'
complete -c linuxmint-diskboot -s y -l yes -d 'Do not ask for confirmation'
complete -c linuxmint-diskboot -s v -l verbose -d 'Verbose output'
complete -c linuxmint-diskboot -s q -l quiet -d 'Less output'
complete -c linuxmint-diskboot -l config -r -F -d 'Configuration file'
complete -c linuxmint-diskboot -l no-color -d 'Disable colored output'
complete -c linuxmint-diskboot -s h -l help -d 'Show help'
complete -c linuxmint-diskboot -s V -l version -d 'Show the version'
