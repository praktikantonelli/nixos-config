#!/usr/bin/env bash
set -euo pipefail
source ./install.sh
log=$(mktemp)
trap 'rm -f "$log"' EXIT
sudo() {
  echo "$*" >> "$log"
  case "$1" in
    modprobe|zpool|ln|*/disko-destroy-format-mount) return 0 ;;
    cat) echo "wrong marker" ;;
    *) exit 91 ;;
  esac
}
findmnt() { echo /iso; }
lsblk() {
  case "$*" in
    *PARTLABEL*) echo "${partitions:-}" ;;
    *SERIAL*MODEL*|-d*) echo disks ;;
    *SERIAL*) echo "A1" ;;
    *' RO '*) echo 0 ;;
    *MOUNTPOINTS*) echo "${busy:-}" ;;
    *TYPE*) printf 'disk\npart\n' ;;
    *) exit 92 ;;
  esac
}
reject() {
  if ( "$@" ); then echo "Expected rejection: $*"; exit 1; fi
  ! grep -Eq 'disko-destroy-format-mount|^nixos-install' "$log" || exit 1
}
disks=(/dev/test); serials=(A1); work=$PWD
OFFLINE_HOST=laptop reject parse_options --host desktop --check
OFFLINE_HOST=laptop reject parse_options --host laptop --ssh-key unused
OFFLINE_HOST=laptop parse_options --check
[[ $host == laptop && $mode == check ]]
reject parse_options --host unknown
reject parse_options --host laptop --recover --resume
for m in check resume recover; do
  parse_options --host laptop --"$m"
  reject format_disks
done
identity="laptop A1"
mode=resume
reject install_target
mode=install
reject format_disks <<<no
busy=/iso reject format_disks <<<A1
partitions='/dev/x1 /dev/x disk-laptop-root abcd' reject format_disks <<<A1
partitions='/dev/x1 /dev/x  AEE5-AF3D' reject format_disks <<<A1
host=desktop
serials=(A1 A2)
disks=(/dev/test /dev/test2)
reject format_disks <<< $'A1\nwrong'
host=laptop
disks=(/dev/test); serials=(A1)
format_disks <<<A1
grep -q 'disko-destroy-format-mount --yes-wipe-all-disks' "$log"
echo "Guards passed"
