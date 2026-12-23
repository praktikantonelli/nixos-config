#!/usr/bin/env bash
set -eu
export PATH=/run/wrappers/bin:/run/current-system/sw/bin:$PATH
[[ $(systemd-detect-virt) == kvm && $(lsblk -ndo SERIAL /dev/vda) == TEST-SSD ]] || exit 1
[[ ${TEST_OFFLINE:-} == yes || ( -n ${TARGET_SYSTEM:-} && -n ${LAYOUT:-} ) ]] || exit 1
trap 'echo "Live phase ended at line $LINENO"; systemctl poweroff --no-block' EXIT
set -x
test -d /sys/firmware/efi/efivars
grep -q KEYMAP=sg /etc/vconsole.conf
systemctl is-active NetworkManager
modprobe zfs
cd /home/nixos
mkdir bin
if [[ ${TEST_OFFLINE:-} == yes ]]; then
  # No network interface and no stand-in for nix on the offline path.
  test "$(ls /sys/class/net)" = lo
else
  # Replace only the remote flake lookup and builds with prebuilt test outputs.
  cat >bin/nix <<'SCRIPT'
#!/run/current-system/sw/bin/bash
set -eu
case "$*" in
  eval*defaultSopsFile) echo /home/nixos/secrets.yaml ;;
  build*toplevel*) ln -s "$TARGET_SYSTEM" "${!#}" ;;
  build*destroyFormatMount*) ln -s "$LAYOUT" "${!#}" ;;
  *) exit 2 ;;
esac
SCRIPT
  chmod +x bin/nix
fi
age-keygen -o identity
echo 'example: test' > plain.yaml
sops encrypt --age "$(age-keygen -y identity)" plain.yaml > secrets.yaml
run() {
  runuser -u nixos -- env PATH="$PWD/bin:$PATH" XDG_RUNTIME_DIR=/home/nixos "$@"
}
if [[ ${TEST_OFFLINE:-} == yes ]]; then
  run install-system --check --key "$PWD/identity" <<<'/dev/vda'
  if run install-system --host desktop --check >wrong-host.log 2>&1; then exit 1; fi
  grep -q 'only supports laptop' wrong-host.log
fi
run install-system --host laptop --key "$PWD/identity" --check <<<'/dev/vda'
if run install-system --host laptop --key "$PWD/identity" <<< $'/dev/vda\nwrong'; then exit 1; fi
test ! -e /dev/vda1
run install-system --host laptop --key "$PWD/identity" <<< $'/dev/vda\nTEST-SSD\nPassw0rd-test\nPassw0rd-test\nn'
# Emulate a retry after the profile was written. A new filesystem would lose this file.
run recover-system --host laptop <<<'/dev/vda'
test ! -e /mnt/.nixos-install-pending
echo "laptop TEST-SSD" >/mnt/.nixos-install-pending
touch /mnt/preserve-across-resume
umount -R /mnt
run install-system --host laptop --resume --key "$PWD/identity" <<< $'/dev/vda\nPassw0rd-test\nPassw0rd-test\nn'
run recover-system --host laptop <<<'/dev/vda'
test -e /mnt/preserve-across-resume
test ! -e /mnt/.nixos-install-pending
cmp identity /mnt/var/lib/sops-nix/key.txt
test "$(stat -c %a /mnt/var/lib/sops-nix/key.txt)" = 600
mkdir -p /mnt/home/luca/.config
echo original > /mnt/home/luca/.config/example
chown -R 1000:users /mnt/home/luca
umount -R /mnt
echo INSTALLATION_PASSED
