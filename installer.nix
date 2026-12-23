{ modulesPath, pkgs, lib, disko, ... }:

{
  imports = [
    (modulesPath + "/installer/cd-dvd/installation-cd-minimal.nix")
    ./modules/core/xserver.nix
  ];

  isoImage.edition = "luca-installer";
  isoImage.volumeID = "NIXOS_LUCA";
  isoImage.squashfsCompression = "zstd -Xcompression-level 6";
  time.timeZone = "Europe/Zurich";
  i18n.defaultLocale = "en_US.UTF-8";
  hardware.enableRedistributableFirmware = true;
  boot.supportedFilesystems.zfs = true;
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # The installation profile supplies NetworkManager, Git, OpenSSH,
  # smartmontools, nvme-cli, jq, pciutils and usbutils.
  environment.systemPackages = [
    disko
    pkgs.age
    pkgs.sops
    pkgs.neovim
    pkgs.efibootmgr
  ];

  services.getty.helpLine = lib.mkAfter ''
    Luca's NixOS installer | Swiss German keyboard | Europe/Zurich
    Inspect disks: lsblk -o NAME,MODEL,SERIAL,SIZE,FSTYPE,MOUNTPOINTS
    Inspect ZFS pools without importing: sudo zpool import
    Get the configuration: git clone https://github.com/praktikantonelli/nixos-config
  '';
}
