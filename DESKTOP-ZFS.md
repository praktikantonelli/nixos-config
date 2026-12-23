# Reinstall desktop on a two-SSD ZFS mirror

Use this guide **instead of the desktop installation section in README.md** for
the migration from the existing ext4 desktop. Start in the running system.
The main route boots a temporary NixOS installer in RAM with `kexec`. A UEFI
NixOS installer USB works as a fallback. Keep this guide open on another device
and have recovery media available in case power fails after partitioning.

**Step 5 erases both SSDs**, including NixOS, user files, swap and both old EFI
partitions. The new mirror provides about 2 TB usable. Disko removes the old
Windows Boot Manager entries matching the former EFI partition. This is a
reinstall, not a secure erase of every block.

Run each block in order. **Stop on any error.** Keep the same shell within each
boot. Do not run `nixos-rebuild switch` or `install.sh` on the old installation.

## 1. Back up and prepare on the current desktop

Make and verify a separate, secure backup **off both SSDs** of anything you
want to keep. Include `~/.ssh`, personal files, Syncthing's `cert.pem` and
`key.pem` under `/var/lib/syncthing/.config/syncthing/`, and
`/var/lib/sops-nix/key.txt` if present. Check for unpushed changes. The
temporary files below disappear during the wipe. Disconnect backup drives
after verification.

Use Bash for the commands below. If your terminal starts in Nushell, run
`bash` first. Run as `luca` so the private flake input can use your SSH agent.

```bash
cd ~/nixos-config
git status -sb
git log -1 --oneline
lsblk -o NAME,SIZE,SERIAL,FSTYPE,UUID,MOUNTPOINTS
findmnt -no UUID /
```

This guide expects the current root UUID to be
`0b6ce8fa-7498-4d02-a6fe-c3e7bbf8c72e`. If it differs, stop and identify
the source disk before continuing. Confirm the checkout includes this guide
and `hosts/desktop/disko.nix`.

Build both outputs and save a local Nix binary cache on the old root. This
allows the installer to work offline. Use a fresh staging directory outside
the repository. Allow several tens of GiB of free disk space.

```bash
stage="$HOME/desktop-reinstall"
mkdir -m 700 "$stage"
nix build .#nixosConfigurations.desktop.config.system.build.destroyFormatMount -o "$stage/disko"
nix build .#nixosConfigurations.desktop.config.system.build.toplevel -o "$stage/system"
readlink -f "$stage/disko" > "$stage/disko.path"
readlink -f "$stage/system" > "$stage/system.path"
nix path-info -Sh "$stage/disko" "$stage/system"
nix copy --to "file://$stage/cache" "$(cat "$stage/disko.path")" "$(cat "$stage/system.path")"
```

## 2. Boot the RAM installer

**USB fallback** — If you prefer USB or `kexec` fails, boot a ZFS-capable
NixOS installer in UEFI mode, open a terminal and go to step 3. Use the
prepared cache from step 1. Skip the graphical installation wizard.

For `kexec`, stay in `~/nixos-config`. Build the netboot image from the
same nixpkgs revision as this flake. No changes to the installed bootloader
are needed.

```bash
nix build --impure -o "$stage/live" --expr '
let
  pkgs = (builtins.getFlake (toString ./.)).inputs.nixpkgs;
  live = (pkgs.lib.nixosSystem {
    system = "x86_64-linux";
    modules = [
      (pkgs + "/nixos/modules/installer/netboot/netboot-base.nix")
      { boot.supportedFilesystems.zfs = true; }
    ];
  }).config;
in live.system.build.kexecTree
'
cat "$stage/live/kexec-boot"
cat /proc/sys/kernel/kexec_load_disabled
cat /sys/kernel/kexec_loaded
```

Both flags should be `0`. The generated script contains the kernel command
line. Extract it and load the image without executing the script's immediate
reboot. Check that the printed line starts with `init=/nix/store/` and
contains `/init`.

```bash
cmdline=$(sed -n 's/^ *--command-line "\(.*\)"$/\1/p' "$stage/live/kexec-boot")
printf '%s\n' "$cmdline"
```

```bash
[[ "$cmdline" == init=/nix/store/*/init* ]] && sudo kexec --load "$stage/live/bzImage" \
  --initrd="$stage/live/initrd.gz" --command-line="$cmdline"
cat /sys/kernel/kexec_loaded
```

Continue only if the load succeeded and the last command prints `1`.
Save your work. The next command closes this session and boots the installer
through a clean systemd shutdown.

```bash
sudo systemctl kexec
```

## 3. In the live installer, bring the prepared system into RAM

Use the local console. The netboot image logs in as `nixos`. Switch to a
root Bash shell and stay in it through step 6.

```bash
sudo -i
```

```bash
export NIX_CONFIG='experimental-features = nix-command flakes'
findmnt /
df -h /nix/store
free -h
mountpoint /sys/firmware/efi/efivars
modprobe zfs
zpool status
lsblk -o NAME,SIZE,SERIAL,FSTYPE,UUID,MOUNTPOINTS
```

Stop if the root is on either SSD, EFI variables are unavailable, ZFS cannot
load, or a pool named `zroot` is already imported. The RAM installer uses
tmpfs for root. Ensure the writable store has room for both closures from
step 1 with several GiB to spare.

Mount the old root read-only. You can now read this guide from another
console with `sudo less /run/old/home/luca/nixos-config/DESKTOP-ZFS.md`.
Close that copy before unmounting. Use only the local cache you just created.
The signature exception applies to this one copy from your own unsigned cache.

```bash
mkdir -p /run/old
mount -o ro /dev/disk/by-uuid/0b6ce8fa-7498-4d02-a6fe-c3e7bbf8c72e /run/old
stage=/run/old/home/luca/desktop-reinstall
disko=$(cat "$stage/disko.path")
system=$(cat "$stage/system.path")
printf '%s\n' "$disko" "$system"
nix copy --no-check-sigs --from "file://$stage/cache" "$disko" "$system"
nix-store --realise "$disko" --add-root /root/desktop-disko
nix-store --realise "$system" --add-root /root/desktop-system
nix path-info -Sh "$disko" "$system"
test -x "$disko/bin/disko-destroy-format-mount" && test -x "$system/init" && echo "Installer and system ready"
```

Require the success message. Keep a temporary copy of the guide, repository,
SSH keys and Syncthing identity in RAM. The Syncthing database is deliberately
omitted so it can scan the restored files afresh.

```bash
umask 077
mkdir /root/restore
cp -a /run/old/home/luca/nixos-config /root/restore/
tar -C /run/old/home/luca --exclude=.ssh/agent -cf - .ssh | tar -C /root/restore -xf -
cp /run/old/var/lib/syncthing/.config/syncthing/{cert,key}.pem /root/restore/
if test -f /run/old/var/lib/sops-nix/key.txt; then
  cp /run/old/var/lib/sops-nix/key.txt /root/restore/
fi
ls -la /root/restore
ls /root/restore/nixos-config/DESKTOP-ZFS.md /root/restore/.ssh/id_ed25519
umount /run/old
```

The copy at `/root/restore/nixos-config/DESKTOP-ZFS.md` stays in RAM until
the next reboot. Open it with `sudo less` on another console if needed.

## 4. Final disk check

```bash
lsblk -o NAME,SIZE,SERIAL,FSTYPE,MOUNTPOINTS
ls -l /dev/disk/by-id/nvme-eui.002538a65140cc{8b,81}
swapon --show
findmnt -R /mnt
```

| Disk in wipe order | Samsung 9100 PRO serial | NVMe EUI | New EFI mount |
|---|---|---|---|
| Former Windows SSD | `S7ZNNJ0Y602719X` | `002538a65140cc8b` | `/boot` |
| Current NixOS SSD | `S7ZNNJ0Y602709A` | `002538a65140cc81` | `/boot2` |

Verify the IDs against the serials. Device numbers such as `nvme0n1` can
change. Neither SSD may have mounted partitions or active swap. Expect no
mounts under `/mnt` (the last command can return 1). If anything differs,
stop. Until step 5 you can still reboot into the old installation.

## 5. Erase both disks and install

**Point of no return.** Confirm the external backup is safe and disconnected.
The following command destroys both SSD layouts. Check the two IDs in the
prompt against the table before typing `yes`.

```bash
/root/desktop-disko/bin/disko-destroy-format-mount
```

```bash
zpool status zroot
zfs list
findmnt -R /mnt
```

Require a mirror with two `ONLINE` members, `zroot/root` on `/mnt`,
`zroot/nix` on `/mnt/nix`, `zroot/home` on `/mnt/home`, and separate
FAT filesystems at `/mnt/boot` and `/mnt/boot2`. Stop if any are missing.
If installation fails from here on, keep the live session running and fix
the error without rerunning the destructive command.

```bash
if test -f /root/restore/key.txt; then
  install -Dm600 /root/restore/key.txt /mnt/var/lib/sops-nix/key.txt
fi
nixos-install --no-channel-copy --system "$(readlink -f /root/desktop-system)"
```

Set the root password when prompted. After a successful installation, set
the password for `luca` and restore the files before the services start.

```bash
nixos-enter --root /mnt -c 'passwd luca'
mkdir -p /mnt/home/luca
cp -a /root/restore/{.ssh,nixos-config} /mnt/home/luca/
chmod 700 /mnt/home/luca/.ssh
identity=/mnt/var/lib/syncthing/.config/syncthing
install -d -m 700 "$identity"
install -m 600 /root/restore/{cert,key}.pem "$identity/"
nixos-enter --root /mnt -c 'chown -R luca:users /home/luca /var/lib/syncthing'
```

## 6. Check boot files and export the pool

```bash
find /mnt/boot/EFI /mnt/boot2/EFI -iname '*.efi'
efibootmgr
```

Expect GRUB on both EFI partitions. Verify that the old Windows Boot Manager
entries are gone. If `efibootmgr` is missing from the live shell, use
`nixos-enter --root /mnt -c 'efibootmgr'` if available. Never delete entries
based on a remembered boot number.

```bash
cd /
sync
umount -R /mnt
zpool export zroot
```

**Reboot only after the export succeeds.** The installed system disables
forced root imports. If a mount is busy, exit any shell using it and retry
the unmount and export. Remove the USB installer if used.

```bash
systemctl reboot
```

## 7. First boot

Log in as `luca`. If the graphical session needs Home Manager first, use
Ctrl+Alt+F3 for a text console. Start `bash` if using Nushell.

```bash
findmnt -no SOURCE /
sudo zpool status zroot
sudo zpool get autotrim zroot
zfs list
findmnt /boot
findmnt /boot2
```

Expect `zroot/root`, two online mirror members, autotrim enabled, and both
EFI mounts. Restore remaining personal files from the external backup.
Check that the SSH key can access the private flake input, then apply Home
Manager from the restored checkout.

```bash
cd ~/nixos-config
git ls-remote git@github.com:praktikantonelli/nix-secrets.git HEAD
nix build '.#homeConfigurations."luca@desktop".activationPackage' -o /tmp/desktop-home
/tmp/desktop-home/activate
```

Log out and back in. Keep the external backup until you have checked your
files, Syncthing identity and normal desktop login.
