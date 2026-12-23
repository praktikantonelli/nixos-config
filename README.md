<h1 align="center">
    <img src="./.github/assets/logo/nixos-logo.png" width="100px" /> 
    <br>
        praktikantonelli's Flakes 
    <br>
        <img src="./.github/assets/palette/gruvbox-pallet.png" width="600px" /> <br>
    <div align="center">
        <p></p>
      <div align="center">
         <a href="https://github.com/praktikantonelli/nixos-config/stargazers">
            <img src="https://img.shields.io/github/stars/praktikantonelli/nixos-config?color=FABD2F&labelColor=282828&style=for-the-badge&logo=starship&logoColor=FABD2F">
         </a>
         <a href="https://github.com/praktikantonelli/nixos-config/">
            <img src="https://img.shields.io/github/repo-size/praktikantonelli/nixos-config?color=B16286&labelColor=282828&style=for-the-badge&logo=github&logoColor=B16286">
         </a>
         <a = href="https://nixos.org">
            <img src="https://img.shields.io/badge/NixOS-unstable-blue.svg?style=for-the-badge&labelColor=282828&logo=NixOS&logoColor=458588&color=458588">
         </a>
         <a href="https://github.com/praktikantonelli/nixos-config/blob/main/LICENSE">
            <img src="https://img.shields.io/static/v1.svg?style=for-the-badge&label=License&message=MIT&colorA=282828&colorB=98971A&logo=unlicense&logoColor=98971A&"/>
         </a>
      </div>
      <br>
    </div>
</h1>

### 🖼️ Gallery
<p align="center">
   <img src="./.github/assets/screenshots/1.png" /> <br>
   <img src="./.github/assets/screenshots/2.png" /> <br>
   <img src="./.github/assets/screenshots/3.png" /> <br>
   <img src="./.github/assets/screenshots/4.png" /> <br>
    Screenshots last updated <b>September 3rd, 2024</b>
</p>


# 🗃️ Overview

This is my NixOS configuration, based on [FrostPhoenix's amazing config](https://github.com/Frost-Phoenix/nixos-config)

### :asterisk: Main Differences
- Home Manager is integrated into all three NixOS configurations
- NeoVim is my editor of choice, the configuration is in its own [repository](https://github.com/praktikantonelli/lazyvim-config). Run `lazyvim-setup` after login to create an editable checkout.
- The color scheme is Gruvbox-Dark
There are other minor differences, mainly small changes like installed packages and extensions.

### 📚 Layout

-   [flake.nix](flake.nix) base of the configuration
-   [hosts](hosts) 🌳 per-host configurations that contain machine specific configurations
    - [desktop](hosts/desktop/) 🖥️ Desktop specific configuration
    - [laptop](hosts/laptop/) 💻 Laptop specific configuration
    - [homelab](hosts/homelab/) 🖥️ Homelab specific configuration
-   [modules](modules) 🍱 modularized NixOS configurations
    -   [core](modules/core/) ⚙️ Core NixOS configuration
    -   [home](modules/home/) 🏠 my [Home-Manager](https://github.com/nix-community/home-manager) config
    -   [services](modules/services/) 📥 Self-hosted services mainly running on homelab
-   [wallpapers](wallpapers/) 🌄 wallpaper and lock screen images

### Applying the configuration

**Desktop requires the [ZFS installation](#desktop-zfs-installation) first.**
Switching from the old ext4 system would install a boot configuration that
expects a pool that doesn't exist yet.

The private `secrets` flake input uses the current user's SSH credentials. Run
evaluation and builds as the normal user, and elevate only system activation:

```bash
nh os switch
```

Alternatively, without `nh`:

```bash
nixos-rebuild switch --flake .#desktop --sudo
```

Do not copy personal SSH keys into `/root`.

### Home Manager activation

Run `nh os switch` once for both system and home changes. Use `nix-list` to
see system generations. After migrating from standalone Home Manager, log
out and back in to pick up the new user package path. Avoid running a
standalone activation against the same home directory.

When a regular file conflicts with a managed path, Home Manager moves it
to a sibling with the suffix `.hm-backup`. Older backups get numbered
suffixes such as `.hm-backup.~1~`. Review these before removing them.
Unmanaged symlinks can still block activation. Check the log and move
conflicting links aside only after inspecting their targets.

```bash
systemctl status home-manager-luca.service
journalctl -b -u home-manager-luca.service
# Retry after resolving a filesystem conflict
sudo systemctl restart home-manager-luca.service
```

### Desktop recovery

At greeter startup Hyprlogin defaults to recovery if the Home Manager
service is inactive or failed. The first terminal shows recent activation
logs in that case. The session can also be selected manually.

On desktop and laptop, choose **Hyprland (Recovery)** in Hyprlogin if the
normal session is unusable. It opens Kitty with Bash and a Swiss German
keyboard layout, bypassing your Hyprland, Kitty and shell startup files.

| Shortcut | Action |
| --- | --- |
| Super + Return | Open another clean terminal |
| Super + Space | Launch an application with Fuzzel |
| Super + Q | Close the focused window |
| Super + Shift + E | Return to the greeter |

After repairing your configuration, exit recovery and select the usual
Hyprland UWSM session.

### 📓 Components
|                             | NixOS + Hyprland                                                                              |
| --------------------------- | :---------------------------------------------------------------------------------------------:
| **Window Manager**          | [Hyprland][Hyprland] |
| **Bar**                     | [Waybar][Waybar] |
| **Application Launcher**    | [fuzzel][fuzzel] |
| **Notification Daemon**     | [swaync][swaync] |
| **Terminal Emulator**       | [Kitty][Kitty] |
| **Shell**                   | [nushell][nushell] + [Starship][Starship] |
| **Text Editor**             | [VSCodium][VSCodium] + [Neovim][Neovim] |
| **network management tool** | [NetworkManager][NetworkManager] + [network-manager-applet][network-manager-applet] |
| **System resource monitor** | [Btop][Btop] |
| **File Manager**            | [nemo][nemo] + [yazi][yazi] |
| **Fonts**                   | [Nerd fonts][Nerd fonts] + [SN Pro][SN Pro] |
| **Color Scheme**            | [Gruvbox-Dark][Gruvbox-Dark] |
| **Cursor**                  | [Nordzy-cursors][Nordzy-cursors] |
| **Icons**                   | [Gruvbox-Icons][Gruvbox-Icons] + [Gruvbox-Icons-Plus][Gruvbox-Icons-Plus] |
| Login Manager           | [Hyprlogin][Hyprlogin]
| **Image Viewer**            | [imv][imv] |
| **Media Player**            | [mpv][mpv] |
| **Music Player**            | [audacious][audacious] |
| **Screenshot Software**     | [grimblast][grimblast] |
| **Screen Recording**        | [wf-recorder][wf-recorder] |
| **Clipboard**               | [wl-clip-persist][wl-clip-persist] |
| **Color Picker**            | [hyprpicker][hyprpicker] |
| **Notes**                   | [Obsidian][obsidian] |

### 📝 Shell aliases

<details>
<summary>
Utils (EXPAND)
</summary>

- ```c```     $\rightarrow$ ```clear```
- ```cd```    $\rightarrow$ ```z```
- ```vim```   $\rightarrow$ ```nvim```
- ```cat```   $\rightarrow$ ```bat```
- ```tree```  $\rightarrow$ ```eza --icons --tree --group-directories-first```
- ```inv```   $\rightarrow$ ```fzf -m --preview="bat --color=always {}" --bind "enter:become(nvim {+})"```
- ```clip```  $\rightarrow$ ```wl-copy < ```
</details>

<details>
<summary>
Nixos (EXPAND)
</summary>

> ${host} is one of `desktop`, `laptop` or `homelab`

- ```nix-switch```       $\rightarrow$ ```nh os switch```
- ```nix-flake-update``` $\rightarrow$ ```nh os switch --update```
- ```nix-clean```        $\rightarrow$ ```nh clean all --keep 5 --no-gcroots```
- ```nix-list```         $\rightarrow$ ```sudo nix-env --list-generations --profile /nix/var/nix/profiles/system```
- ```nix-switch-all```   $\rightarrow$ ```nh os switch```
</details>

<details>
<summary>
Git (EXPAND)
</summary>

- ```ga```   $\rightarrow$ ```git add```
- ```gaa```  $\rightarrow$ ```git add --all```
- ```gs```   $\rightarrow$ ```git status```
- ```gb```   $\rightarrow$ ```git branch```
- ```gm```   $\rightarrow$ ```git merge```
- ```gpl```  $\rightarrow$ ```git pull```
- ```gplo``` $\rightarrow$ ```git pull origin```
- ```gps```  $\rightarrow$ ```git push```
- ```gpso``` $\rightarrow$ ```git push origin```
- ```gc```   $\rightarrow$ ```git commit```
- ```gcm```  $\rightarrow$ ```git commit -m```
- ```gch```  $\rightarrow$ ```git checkout```
- ```gchb``` $\rightarrow$ ```git checkout -b```
</details>

### 🛠️ Scripts

All the scripts are in ```modules/home/scripts/scripts/``` and are exported as packages in ```modules/home/scripts/default.nix```

<details>
<summary>
extract.sh 
</summary>

**Description:** This script extracts ```tar.gz``` archives in the current directory.

**Usage:** ```extract <archive_file>```
</details>

<details>
<summary>
compress.sh 
</summary>

**Description:** This script compresses a file or a folder into a ```tar.gz``` archives which is created in the current directory with the name of the chosen file or folder. 

**Usage:** ```compress <file>``` or ```compress <folder>```
</details>

<details>
<summary>
maxfetch.sh 
</summary>

**Description:** This script is a modified version of the [jobcmax/maxfetch][maxfetch] script.

**Usage:** ```maxfetch```
</details>

### ⌨️ Keybinds

By default ```$mainMod``` is the ```ALT``` key. 

<details>
<summary>
Keybindings 
</summary>

- ```bind = $mainMod, Return, exec, kitty```
- ```bind = $mainMod, Q, killactive,```
- ```bind = $mainMod, F, fullscreen, 0```
- ```bind = $mainMod SHIFT, F, fullscreen, 1```
- ```bind = $mainMod, D, exec, fuzzel```
- ```bind = $mainMod, Escape, exec, swaylock```
- ```bind = $mainMod SHIFT, Escape, exec, shutdown-script```
- ```bind = $mainMod, E, exec, nemo```
</details>


<details>
<summary>
Switch workspace 
</summary>

- ```bind = $mainMod, 1, workspace, 1```
- ```bind = $mainMod, 2, workspace, 2```
- ```bind = $mainMod, 3, workspace, 3```
- ```bind = $mainMod, 4, workspace, 4```
- ```bind = $mainMod, 5, workspace, 5```
- ```bind = $mainMod, 6, workspace, 6```
- ```bind = $mainMod, 7, workspace, 7```
- ```bind = $mainMod, 8, workspace, 8```
- ```bind = $mainMod, 9, workspace, 9```
- ```bind = $mainMod, 0, workspace, 10```
</details>

<details>
<summary>
Switch window to workspace 
</summary>

- ```bind = $mainMod SHIFT, 1, movetoworkspace, 1```
- ```bind = $mainMod SHIFT, 2, movetoworkspace, 2```
- ```bind = $mainMod SHIFT, 3, movetoworkspace, 3```
- ```bind = $mainMod SHIFT, 4, movetoworkspace, 4```
- ```bind = $mainMod SHIFT, 5, movetoworkspace, 5```
- ```bind = $mainMod SHIFT, 6, movetoworkspace, 6```
- ```bind = $mainMod SHIFT, 7, movetoworkspace, 7```
- ```bind = $mainMod SHIFT, 8, movetoworkspace, 8```
- ```bind = $mainMod SHIFT, 9, movetoworkspace, 9```
- ```bind = $mainMod SHIFT, 0, movetoworkspace, 10```
- ```bind = $mainMod CTRL, c, movetoworkspace, empty```
</details>

<details>
<summary>
Media and volume controls 
</summary>
   
- ```bind = ,XF86AudioRaiseVolume,exec, pamixer -i 2```
- ```bind = ,XF86AudioLowerVolume,exec, pamixer -d 2```
- ```bind = ,XF86AudioMute,exec, pamixer -t```
- ```bind = ,XF86AudioPlay,exec, playerctl play-pause```
- ```bind = ,XF86AudioNext,exec, playerctl next```
- ```bind = ,XF86AudioPrev,exec, playerctl previous```
- ```bind = , XF86AudioStop, exec, playerctl stop```
</details>

# 🚀 Installation 

> **⚠️ Use this configuration at your own risk! ⚠️** <br>
> Applying custom configurations, especially those related to your operating system, can have unexpected consequences and may interfere with your system's normal behavior. While I have tested these configurations on my own setup, there is no guarantee that they will work flawlessly on all systems. <br>
> **I am not responsible for any issues that may arise from using this configuration.**

> It is highly recommended to review the configuration contents and make necessary modifications to customize it to your needs before attempting the installation.

### Universal installer USB

Download the [installer ISO](https://github.com/praktikantonelli/nixos-config/releases/latest/download/nixos-installer.iso)
and [SHA-256 checksum](https://github.com/praktikantonelli/nixos-config/releases/latest/download/nixos-installer.iso.sha256)
into the same directory. Run `sha256sum -c nixos-installer.iso.sha256`
and check for `OK` before flashing.

To publish a new build, push a unique `installer-*` tag on the intended
commit. GitHub Actions builds the live image and publishes both files.

Build the minimal x86_64 live image from [installer.nix](installer.nix).

```bash
nix build .#installer
ls -lh result/iso/
```

Write the ISO in `result/iso/` to a USB stick as a disk image. Verify the
USB device first because writing the image overwrites it. Boot the stick
in UEFI mode. The console uses Swiss German QWERTZ and English messages.

Use `nmtui` for Wi-Fi and `nmcli device status` to check connectivity.
Run `lsblk -o NAME,MODEL,SERIAL,SIZE,FSTYPE,MOUNTPOINTS` to identify disks.
Use `sudo zpool import` without a pool name to list available ZFS pools.

### Private offline installer USBs

Build on a trusted machine with GitHub SSH access to the locked private
input. Choose one command for the intended machine. These are separate
from the universal installer and are never uploaded by the release workflow.

```bash
nix build .#installer-desktop  -o result-offline-desktop
nix build .#installer-laptop   -o result-offline-laptop
nix build .#installer-homelab  -o result-offline-homelab
```

Flash the ISO in the corresponding `result-offline-<host>/iso/` directory
as a disk image. Check the image size before choosing a USB stick.
**Keep these images private.** They contain a complete host system, personal
configuration and encrypted SOPS material. Store the age identity separately.

Boot in UEFI mode and mount the credential storage outside `/mnt`. Run
`install-system --check --key /media/keys/laptop.age` with the correct
identity path. The image preselects the host, checks the bundled store paths
and tests decryption. No network, GitHub key or Nix build is needed on the
target. Run `install-system` and choose `install` for a fresh installation.
The same serial confirmations, `--resume` and `recover-system` apply.
The homelab image still requires an existing data drive.

Each image installs the generation built into it. Rebuild it after changes
to the configuration or secret recipients. Keep the USB secure until
erased, even after removing the local build link.

### Install or repair a host

Use a USB image built with [install.sh](install.sh) packaged as
`install-system`. Older images without this command need rebuilding.
The live session includes the public configuration from the build at
`/etc/installer-flake`. It boots to a shell and waits for you to choose an
action. Run the commands as the live `nixos` user.

1. Back up all target disks and verify that you can restore your credentials.
   Keep the host's age identity and a GitHub SSH key with access to
   `nix-secrets` on separate, protected storage. Mount that storage away
   from `/mnt`, which is reserved for the new system.
2. Connect to the network. Run `install-system` and choose a host and mode.
   Use `--ssh-key` to load a key into a temporary agent, or use an existing
   SSH agent. Use `--key` for the age identity or enter its path when prompted.
   For example, check the laptop without changing its disks.

   ```bash
   install-system --host laptop --check --ssh-key /media/keys/github --key /media/keys/laptop.age
   ```

3. To install, choose `install` in the menu or repeat the command without
   `--check`. For laptop, enter the whole SSD path when prompted. The
   installer verifies the age identity by decrypting the locked secrets
   file without printing it, then builds the system in the live Nix store.
   Provide enough live storage for the full closure and build dependencies.
   If space runs out, the build stops before erasing the target.
4. **Fresh installation erases every partition on each confirmed disk.**
   Check model, size and serial. Desktop requires two serials and also
   removes the old Windows boot entry. Homelab requires an existing data
   HDD and only repartitions its system SSD. Set the password for `luca`
   when prompted. The installer checks the system profile and EFI loaders,
   unmounts the filesystems and offers to reboot.

### Interrupted installs and recovery

If an install fails after the filesystems were mounted and the pending
marker was written, use the same ISO and credentials with `--resume`.
For example, `install-system --host desktop --resume` checks the disk
serials against the marker, repeats the build and installation, and prompts
for the account password again. It never runs Disko's formatting script.
If the partitioning stage itself failed, inspect the disks before deciding
whether to start over. Do not retry a fresh install to fix a later failure.

Use `recover-system --host desktop` (or `laptop` or `homelab`) to mount
the expected filesystems read-write at `/mnt` without a build, credentials
or formatting. Homelab recovery also mounts the data partition. This mode
requires an intact layout and, on desktop, an online mirror. Inspect
`findmnt -R /mnt` before running `sudo nixos-enter --root /mnt`.
After repairs, exit the shell, run `sudo umount -R /mnt` and, on desktop,
`sudo zpool export zroot`.

### Testing the installer

Run `nix flake check -L` on an x86_64 Linux builder with KVM and access to
the private flake inputs. This builds the three host systems and the public
ISO, then checks the storage definitions, installer safeguards and VM.
For a narrower check, use one of these commands.

```bash
nix build --no-link -L .#checks.x86_64-linux.guards
nix build --no-link -L .#checks.x86_64-linux.storage
nix build --no-link -L .#checks.x86_64-linux.vm
nix build --no-link -L .#checks.x86_64-linux.offline-vm
```

The release workflow runs the shell safeguards before publishing. The
[VM test](tests/vm.nix) runs locally with 6 GiB of guest RAM and a sparse
16 GiB disk in the Nix build directory. It boots a test variant of the
ISO with UEFI, uses a temporary age identity, exercises the laptop layout,
checks that a retry preserves data and boots the installed disk. The test
uses prebuilt fixtures for the network-dependent Nix commands and a small
desktop configuration with systemd-boot. The `offline-vm` check repeats
the installation and recovery with no network adapter and no simulated Nix
commands. It exercises the real recovery
session directly through greetd. Physical GPU drivers, laptop GRUB,
Hyprlogin selection and private GitHub authentication still need separate
verification. Never flash the automated test image.

### Desktop ZFS installation

The [desktop layout](hosts/desktop/disko.nix) mirrors two 2 TB Samsung SSDs
for about 2 TB usable. **The partitioning step erases both disks.** Back up
both drives externally, including the repository and `/var/lib/sops-nix/key.txt`,
and verify the backups before proceeding.

Choose `desktop` in the installer. Both by-id paths in the layout must
match the SSDs. The live ISO includes the ZFS kernel module.

### Laptop storage

The `laptop` configuration uses a [Disko layout](hosts/laptop/disko.nix)
with a 1 GiB FAT EFI partition and an ext4 root partition spanning the
remaining space. Ordinary rebuilds keep the existing filesystem UUIDs.

Fresh provisioning erases the target and reuses those UUIDs. Back up the
disk and disconnect any old drive with the same IDs before installing.
The live installer must map `/dev/laptop-install-target` to the verified
whole disk. The alias is intentionally unset by default.


### Homelab storage

The default `homelab` Disko script repartitions **only the Samsung system
SSD**. Back up system state, secrets and databases as well as the data HDD.
Verify the Seagate partition is ext4 with PARTLABEL `disk-data-srv`.
The installed system requires it at `/srv`. The system disk script leaves
it unmounted, so mount it separately under `/mnt/srv` if restoring data
from the live environment.

**Only for an empty replacement data disk**, review the by-id path in
[initialize-data.nix](hosts/homelab/initialize-data.nix). Building
`nix build .#homelab-initialize-data` produces a separate script.
Running that script erases the Seagate HDD. Never run it during a reinstall.

### Hardware and existing installations

Keep hardware scans in Git. For new hardware, review the output of
`nixos-generate-config --no-filesystems --show-hardware-config` before
updating the host scan. Keep filesystem definitions in the storage modules.

For subsequent updates, clone the repository into `~/nixos-config` and
use `nh os switch` as described above. Restore your personal SSH credentials
separately. The installer copies only the age identity to the target.

### After first login

- Enable the Discord theme in Vencord settings and configure the browser.
- In Obsidian, set the interface and text fonts to **SN Pro** and the
  monospace font to **JetBrainsMonoNL Nerd Fonts**.
- On a dual-boot system using OS prober, verify the other boot entries
  first. To avoid rescanning on every rebuild, copy the non-NixOS menu
  entries from `/boot/grub/grub.cfg` into `boot.loader.grub.extraEntries`
  and set `boot.loader.grub.useOSProber = false;`.

### Home directory setup

On desktop and laptop, Home Manager creates the XDG user directories
including `Documents` and `Pictures/Screenshots`. It links
`~/Pictures/wallpapers/wallpaper.png` to the repository wallpaper in the
Nix store. To change it, edit `wallpapers/wallpaper.png` in this repository
and rebuild. Check for a sibling `.hm-backup` if you had a custom wallpaper.

On any host, restore your Neovim checkout or run `lazyvim-setup` after
login with GitHub SSH access. The command clones into a temporary directory
and installs an editable checkout at `$XDG_CONFIG_HOME/nvim` (normally
`~/.config/nvim`). Existing files, directories and symlinks are left alone.
If cloning fails, fix connectivity or SSH access and rerun the command.
Neither installation nor Home Manager activation contacts the LazyVim repository.

# 👥 Credits

Other dotfiles that I learned/copied from:

- Nix Flakes
  - [nomadics9/NixOS-Flake](https://github.com/nomadics9/NixOS-Flake): This is where I started my NixOS / hyprland journey.
  - [samiulbasirfahim/Flakes](https://github.com/samiulbasirfahim/Flakes): General flake / files structure
  - [justinlime/dotfiles](https://github.com/justinlime/dotfiles): Mainly waybar (old design)
  - [skiletro/nixfiles](https://github.com/skiletro/nixfiles): Vscodium config (that prevents crash)
  - [fufexan/dotfiles](https://github.com/fufexan/dotfiles)

- README
  - [ryan4yin/nix-config](https://github.com/ryan4yin/nix-config)
  - [NotAShelf/nyx](https://github.com/NotAShelf/nyx)
  - [sioodmy/dotfiles](https://github.com/sioodmy/dotfiles)
  - [Ruixi-rebirth/flakes](https://github.com/Ruixi-rebirth/flakes)





<!-- end of page, send back to the top -->

<div align="right">
  <a href="#readme">Back to the Top</a>
</div>

<!-- Links -->
[Gruvbox-Dark]: https://github.com/morhetz/gruvbox
[Gruvbox-Icons-Plus]:https://github.com/SylEleuth/gruvbox-plus-icon-pack
[Gruvbox-Icons]:https://www.opencode.net/adhe/gruvboxplasma
[obsidian]: https://obsidian.md
[Hyprland]: https://github.com/hyprwm/Hyprland
[Kitty]: https://github.com/kovidgoyal/kitty
[Starship]: https://github.com/starship/starship
[nushell]: https://github.com/nushell/nushell
[Waybar]: https://github.com/Alexays/Waybar
[fuzzel]: https://codeberg.org/dnkl/fuzzel>
[Btop]: https://github.com/aristocratos/btop
[nemo]: https://github.com/linuxmint/nemo
[yazi]: https://github.com/sxyazi/yazi
[Hyprlogin]: https://github.com/sashisashi569/nix-hyprlogin
[audacious]: https://audacious-media-player.org/
[mpv]: https://github.com/mpv-player/mpv
[VSCodium]:https://vscodium.com/
[Neovim]: https://github.com/neovim/neovim
[grimblast]: https://github.com/hyprwm/contrib
[imv]: https://sr.ht/~exec64/imv/
[swaync]: https://github.com/ErikReider/SwayNotificationCenter
[Nerd fonts]: https://github.com/ryanoasis/nerd-fonts
[SN Pro]: https://supernotes.app/open-source/sn-pro/
[NetworkManager]: https://wiki.gnome.org/Projects/NetworkManager
[network-manager-applet]: https://gitlab.gnome.org/GNOME/network-manager-applet/
[wl-clip-persist]: https://github.com/Linus789/wl-clip-persist
[wf-recorder]: https://github.com/ammen99/wf-recorder
[hyprpicker]: https://github.com/hyprwm/hyprpicker
[Nordzy-cursors]: https://github.com/alvatip/Nordzy-cursors
[maxfetch]: https://github.com/jobcmax/maxfetch
