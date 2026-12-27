# bash completion for linuxmint-diskboot
# Install to /usr/share/bash-completion/completions/linuxmint-diskboot

_linuxmint_diskboot() {
  local cur prev words cword
  if declare -F _init_completion >/dev/null 2>&1; then
    _init_completion -n = || return
  else
    COMPREPLY=()
    cur=${COMP_WORDS[COMP_CWORD]}
    prev=${COMP_WORDS[COMP_CWORD - 1]}
  fi

  local commands="add remove list detect download loader help version"
  local loaders="systemd-boot grub limine refind efistub all"
  local iso_opts="--iso --download --release --edition --mirror --tag --force --toram --no-toram --splash --no-splash --legacy"
  local target_opts="--store --esp --boot --kernel-params --install-loader --no-grub-update --delete-iso"
  local general_opts="--firmware --disk --loader-id --dry-run --yes --verbose --quiet --config --no-color --help --version"

  case $prev in
    --iso | --store | --esp | --boot | --config)
      compopt -o filenames 2>/dev/null
      COMPREPLY=($(compgen -f -- "$cur"))
      return
      ;;
    --disk)
      COMPREPLY=($(compgen -W "$(lsblk -dpno NAME 2>/dev/null)" -- "$cur"))
      return
      ;;
    --edition)
      COMPREPLY=($(compgen -W "cinnamon mate xfce" -- "$cur"))
      return
      ;;
    --firmware)
      COMPREPLY=($(compgen -W "auto uefi bios" -- "$cur"))
      return
      ;;
    --mirror)
      COMPREPLY=($(compgen -W "$(printf '%s\n' 'https://mirrors.edge.kernel.org/linuxmint/stable')" -- "$cur"))
      return
      ;;
    --loader)
      COMPREPLY=($(compgen -W "$loaders" -- "$cur"))
      return
      ;;
    --release)
      COMPREPLY=($(compgen -W "latest 27 22.3" -- "$cur"))
      return
      ;;
  esac

  if ((cword == 1)); then
    COMPREPLY=($(compgen -W "$commands $loaders $iso_opts $target_opts $general_opts" -- "$cur"))
    return
  fi

  if [[ $cword -eq 2 && (${words[1]} == add || ${words[1]} == remove) ]]; then
    COMPREPLY=($(compgen -W "$loaders $iso_opts $target_opts $general_opts" -- "$cur"))
    return
  fi

  if [[ ${words[1]} == loader && $cword -eq 3 ]]; then
    COMPREPLY=($(compgen -W "$loaders" -- "$cur"))
    return
  fi

  COMPREPLY=($(compgen -W "$iso_opts $target_opts $general_opts" -- "$cur"))
}

complete -F _linuxmint_diskboot linuxmint-diskboot
