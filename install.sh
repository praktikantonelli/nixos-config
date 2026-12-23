#!/usr/bin/env bash
set -euo pipefail

die() { echo "Stopped: $*" >&2; exit 1; }

usage() {
  cat <<'HELP'
install-system [--host desktop|laptop|homelab] [--check|--resume|--recover] [--key PATH]
  Default     Fresh install. Requires the exact serial of every disk to erase.
  --check     Verify disks, secrets and builds without touching the target.
  --resume    Continue a marked installation. Never repartition or format.
  --recover   Mount existing filesystems at /mnt without installing anything.
  --ssh-key PATH  Temporarily load a GitHub SSH key for the private input.
  --key PATH  Path to the selected host's age identity (prompted if omitted).
HELP
}

select_mode() {
  [[ -z $mode ]] || die "Choose only one mode."
  mode=$1
}

parse_options() {
  host="" mode="" key="" ssh_key=""
  while (($#)); do
    case "$1" in
      --host) host=${2:?Missing host}; shift ;;
      --ssh-key) ssh_key=${2:?Missing SSH key path}; shift ;;
      --key) key=${2:?Missing key path}; shift ;;
      --check|--resume|--recover) select_mode "${1#--}" ;;
      -h|--help) usage; exit 0 ;;
      *) usage; die "Unknown argument $1" ;;
    esac
    shift
  done
  if [[ -n ${OFFLINE_HOST:-} ]]; then
    [[ -z $host || $host == "$OFFLINE_HOST" ]] || die "This image only supports $OFFLINE_HOST."
    [[ -z $ssh_key ]] || die "Offline installation needs no SSH key. Use --key for the age identity."
    echo "Offline image for $OFFLINE_HOST."
  fi
  if [[ -z $host ]]; then
    if [[ -n ${OFFLINE_HOST:-} ]]; then
      host=$OFFLINE_HOST
    else
      select host in desktop laptop homelab; do [[ -n $host ]] && break; done
    fi
    if [[ -z $mode ]]; then
      select mode in check install resume recover; do [[ -n $mode ]] && break; done
      [[ -n $mode ]] || die "No action selected."
    fi
  fi
  case "$host" in desktop|laptop|homelab) ;; *) die "Invalid host" ;; esac
  mode=${mode:-install}
  if [[ $mode == recover && ( -n $key || -n $ssh_key ) ]]; then die "Recovery needs no keys."; fi
}

# Match a partition to its physical disk, even when boot uses a UUID.
partition() {
  local path=$1 disk=$2 fs=$3
  [[ -b $path && $(lsblk -ndo PKNAME -p "$path") == "$disk" &&
     $(lsblk -ndo FSTYPE "$path") == "$fs" ]] || die "Unexpected partition: $path on $disk ($fs)"
}

choose_disks() {
  lsblk -o NAME,MODEL,SERIAL,SIZE,FSTYPE,PARTLABEL,MOUNTPOINTS
  local path disk serial
  paths=()
  case "$host" in
    laptop)
      read -rp 'Laptop whole disk (for example /dev/nvme0n1): ' path
      paths=("$path")
      root=/dev/disk/by-uuid/d763b0db-e264-4bdf-940b-14defa55c380
      esp=/dev/disk/by-uuid/AEE5-AF3D ;;
    desktop)
      sudo modprobe zfs
      paths=("$PRIMARY_DISK" "$SECONDARY_DISK")
      root=zroot/root
      esp=/dev/disk/by-partlabel/disk-primary-ESP
      esp2=/dev/disk/by-partlabel/disk-secondary-ESP ;;
    homelab)
      paths=("$SYSTEM_DISK")
      root=/dev/disk/by-partlabel/disk-system-root
      esp=/dev/disk/by-partlabel/disk-system-ESP
      data=/dev/disk/by-partlabel/disk-data-srv
      partition "$data" "$(realpath -e "$DATA_DISK")" ext4
      echo "Preserving $DATA_DISK. No data drive will be formatted." ;;
  esac
  disks=() serials=()
  for path in "${paths[@]}"; do
    disk=$(realpath -e -- "$path")
    [[ -b $disk && $(lsblk -ndo TYPE "$disk") == disk ]] || die "Expected a whole disk: $path"
    serial=$(lsblk -ndo SERIAL "$disk")
    [[ -n $serial && $serial != "${serials[0]:-}" ]] || die "Missing or duplicate serial."
    disks+=("$disk")
    serials+=("$serial")
  done
  if [[ $host == laptop ]]; then
    for path in "$PRIMARY_DISK" "$SECONDARY_DISK" "$SYSTEM_DISK" "$DATA_DISK"; do
      [[ ! $disk -ef $path ]] || die "This disk belongs to a different host."
    done
  fi
  identity="$host ${serials[*]}"
}

check_unused() {
  local i disk mounts types labels pools
  mounts=$(findmnt -rn -o TARGET)
  if grep -Eq '^/mnt(/|$)' <<<"$mounts"; then die "Unmount /mnt first or use --resume."; fi
  if [[ $host == desktop ]] && sudo zpool list -H zroot &>/dev/null; then die "zroot is imported."; fi
  if [[ $host == laptop && ( -e /dev/laptop-install-target || -L /dev/laptop-install-target ) ]]; then
    die "The temporary laptop disk alias already exists. Inspect it before proceeding."
  fi
  sudo modprobe zfs
  pools=$(sudo zpool list -H -o name)
  if [[ -n $pools ]]; then pools=$(sudo zpool status -LP); fi
  for i in "${!disks[@]}"; do
    disk=${disks[i]}
    [[ $(lsblk -ndo SERIAL "$disk") == "${serials[i]}" && $(lsblk -ndo RO "$disk") == 0 ]] ||
      die "Disk identity changed or disk is read-only."
    [[ $pools != *"$disk"* ]] || die "$disk belongs to an imported pool."
    mounts=$(lsblk -nr -o MOUNTPOINTS "$disk")
    types=$(lsblk -nr -o TYPE "$disk")
    [[ -z $mounts ]] || die "$disk is in use."
    if grep -Evq '^(disk|part)$' <<<"$types"; then die "$disk has active mappings."; fi
    if [[ $host != laptop ]]; then
      [[ $(realpath -e "${paths[i]}") == "$disk" ]] || die "Disk identity changed."
    fi
  done
  # Reject duplicate identifiers on other disks before Disko resolves symlinks.
  labels=$(lsblk -nrpo NAME,PKNAME,PARTLABEL,UUID)
  while read -r name parent label uuid; do
    case "$host:$label:$uuid" in
      laptop:disk-laptop-*|laptop:*d763b0db-e264-4bdf-940b-14defa55c380*|laptop:*AEE5-AF3D*|desktop:disk-primary-*|desktop:disk-secondary-*|homelab:disk-system-*)
        [[ $parent == "${disks[0]}" || $parent == "${disks[1]:-none}" ]] ||
          die "Conflicting target identifier on $name" ;;
    esac
  done <<<"$labels"
}

preflight() {
  [[ -d /sys/firmware/efi/efivars ]] || die "Boot the USB in UEFI mode."
  local secrets
  if [[ -n ${OFFLINE_HOST:-} ]]; then
    system=$OFFLINE_SYSTEM
    secrets=$OFFLINE_SECRETS
    [[ -x $system/bin/switch-to-configuration && -x $OFFLINE_LAYOUT/bin/disko-destroy-format-mount &&
       -s $secrets ]] || die "Incomplete offline image."
    ln -s "$OFFLINE_LAYOUT" "$work/layout"
    echo "Checking the bundled Nix store paths for $host."
    nix-store --query --requisites "$system" "$OFFLINE_LAYOUT" | xargs -r nix-store --check-validity
  else
    if ! nm-online -q -t 5; then nmtui; fi
    if [[ -n $ssh_key ]]; then
      local agent_env
      agent_env=$(ssh-agent -s)
      eval "$agent_env"
      agent_started=yes
      ssh-add "$ssh_key"
    fi
    echo "Checking private input access. Load your GitHub key with ssh-add if needed."
    secrets=$(nix eval --raw --no-update-lock-file "$flake#nixosConfigurations.$host.config.sops.defaultSopsFile")
  fi
  if [[ -z $key ]]; then read -erp "Path to $host age identity: " key; fi
  [[ -f $key ]] || die "Missing identity file."
  sudo install -m600 -- "$key" "$work/identity"
  sudo env SOPS_AGE_KEY_FILE="$work/identity" sops decrypt "$secrets" >/dev/null
  if [[ -n ${OFFLINE_HOST:-} ]]; then return 0; fi
  echo "Building $host in the live store before installation. Check free space below."
  df -h /nix/store
  local build="$flake#nixosConfigurations.$host.config.system.build"
  nix build --no-update-lock-file "$build.toplevel" -o "$work/system"
  system=$(realpath -e "$work/system")
  if [[ $mode != resume ]]; then
    nix build --no-update-lock-file "$build.destroyFormatMount" -o "$work/layout"
  fi
}

confirm_erase() {
  local i answer
  echo "WARNING: Fresh $host installation erases ALL partitions on the following disks."
  if [[ $host == desktop ]]; then echo "This also removes the former Windows EFI entry."; fi
  lsblk -d -o NAME,MODEL,SIZE,SERIAL "${disks[@]}"
  for i in "${!disks[@]}"; do
    read -rp "Type the serial of ${disks[i]} to erase it: " answer
    [[ $answer == "${serials[i]}" ]] || die "Serial mismatch. Nothing erased."
  done
}

format_disks() {
  [[ $mode == install ]] || die "Formatting is only available during a fresh install."
  confirm_erase
  check_unused
  if [[ $host == laptop ]]; then
    sudo ln -sT -- "${disks[0]}" /dev/laptop-install-target
    alias_created=yes
  fi
  sudo "$work/layout/bin/disko-destroy-format-mount" --yes-wipe-all-disks
}

ensure_mount() {
  local src=$1 target=/mnt$2 current
  if [[ -b $src ]]; then src=$(realpath -e "$src"); fi
  if ! mountpoint -q "$target"; then
    sudo mkdir -p "$target"
    if [[ $src == zroot/* ]]; then
      sudo mount -t zfs "$src" "$target"
    else
      sudo mount "$src" "$target"
    fi
  fi
  current=$(findmnt -n -o SOURCE -M "$target")
  if [[ -b $current ]]; then current=$(realpath -e "$current"); fi
  [[ $current == "$src" ]] || die "Unexpected mount at $target: $current"
}

mount_target() {
  partition "$esp" "${disks[0]}" vfat
  if [[ $host == desktop ]]; then
    partition "$esp2" "${disks[1]}" vfat
    local first=/dev/disk/by-partlabel/disk-primary-zfs second=/dev/disk/by-partlabel/disk-secondary-zfs status
    partition "$first" "${disks[0]}" zfs_member
    partition "$second" "${disks[1]}" zfs_member
    if ! sudo zpool list -H zroot &>/dev/null; then
      sudo zpool import -N -d "$first" -d "$second" zroot
    fi
    status=$(sudo zpool status -LP zroot)
    echo "$status"
    [[ $status == *mirror-* && $status == *"$(realpath "$first")"* && $status == *"$(realpath "$second")"* &&
       $(sudo zpool list -Ho health zroot) == ONLINE ]] || die "Check the ZFS mirror."
  else
    partition "$root" "${disks[0]}" ext4
  fi
  ensure_mount "$root" ""
  if [[ $host == desktop ]]; then
    ensure_mount zroot/nix /nix
    ensure_mount zroot/home /home
    ensure_mount "$esp2" /boot2
  fi
  ensure_mount "$esp" /boot
  if [[ $mode == resume && $(sudo cat /mnt/.nixos-install-pending) != "$identity" ]]; then
    die "No matching pending install. Use --recover to inspect the filesystems."
  fi
  if [[ $host == homelab && $mode == recover ]]; then ensure_mount "$data" /srv; fi
  findmnt -R /mnt
}

install_target() {
  local marker=/mnt/.nixos-install-pending dest=/mnt/var/lib/sops-nix/key.txt
  if [[ $mode == resume ]]; then
    [[ $(sudo cat "$marker") == "$identity" ]] || die "Missing or mismatched installation marker. Use --recover."
  else
    printf '%s\n' "$identity" | sudo tee "$marker" >/dev/null
  fi
  sudo install -D -o root -g root -m600 "$work/identity" "$dest"
  sudo nixos-install --root /mnt --system "$system" --no-root-passwd --no-channel-copy
  sudo nixos-enter --root /mnt -c '/nix/var/nix/profiles/system/sw/bin/passwd luca'
  sudo test -s "$dest"
  sudo cmp -s "$work/identity" "$dest" || die "Installed age identity differs."
  sudo nixos-enter --root /mnt -c "test \"\$(/nix/var/nix/profiles/system/sw/bin/readlink -f /nix/var/nix/profiles/system)\" = '$system'"
  local boot
  local -a boots=(/mnt/boot)
  if [[ $host == desktop ]]; then boots+=(/mnt/boot2); fi
  for boot in "${boots[@]}"; do
    [[ -n $(sudo find "$boot/EFI" -type f -iname '*.efi' -print -quit) ]] || die "Missing EFI loader on $boot"
  done
  sudo rm -- "$marker"
  sync
  sudo umount -R /mnt
  if [[ $host == desktop ]]; then sudo zpool export zroot; fi
  echo "Installation complete. Remove the USB when rebooting."
  read -rp "Reboot now? [y/N] " answer
  if [[ $answer == [yY] ]]; then sudo systemctl reboot; fi
}

cleanup() {
  if [[ $agent_started == yes ]]; then ssh-agent -k >/dev/null || true; fi
  if [[ $alias_created == yes ]]; then sudo unlink /dev/laptop-install-target || true; fi
  rm -rf -- "$work"
}

main() {
  parse_options "$@"
  [[ $(id -un) == nixos && -d /iso && -e /etc/installer-flake/flake.nix ]] ||
    die "Run as the nixos user on the installer ISO."
  exec 9>"${XDG_RUNTIME_DIR:?}/install-system.lock"
  flock -n 9 || die "Another installation is active."
  work=$(mktemp -d)
  alias_created=no
  agent_started=no
  trap cleanup EXIT
  flake="path:$(realpath /etc/installer-flake)"
  choose_disks
  case "$mode" in
    recover)
      mount_target
      echo "Mounted for repair. Run sudo nixos-enter --root /mnt. Unmount after repairs."
      return ;;
    resume) mount_target ;;
    install|check) check_unused ;;
  esac
  preflight
  case "$mode" in
    check) echo "Preflight passed. No disks changed."; return ;;
    install) format_disks; mount_target ;;
  esac
  install_target
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi
