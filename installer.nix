{
  modulesPath,
  pkgs,
  lib,
  disko,
  ...
}:

let
  # Only include the public flake source, never resolved private inputs.
  source = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./flake.nix
      ./flake.lock
      ./installer.nix
      ./install.sh
      ./hosts
      ./modules
      ./wallpapers
    ];
  };
  desktop =
    (import ./hosts/desktop/disko.nix {
      inputs = { };
      inherit pkgs;
    }).disko.devices.disk;
  homelab = (import ./hosts/homelab/disko.nix { inputs = { }; }).disko.devices.disk;
  data = (import ./hosts/homelab/initialize-data.nix).disko.devices.disk.data;
  installer = pkgs.writeShellApplication {
    name = "install-system";
    runtimeEnv = {
      PRIMARY_DISK = desktop.primary.device;
      SECONDARY_DISK = desktop.secondary.device;
      SYSTEM_DISK = homelab.system.device;
      DATA_DISK = data.device;
    };
    text = builtins.readFile ./install.sh;
  };
in
{
  imports = [
    (modulesPath + "/installer/cd-dvd/installation-cd-minimal.nix")
    ./modules/core/xserver.nix
  ];

  isoImage = {
    edition = "luca-installer";
    volumeID = "NIXOS_LUCA";
    squashfsCompression = "zstd -Xcompression-level 6";
  };
  time.timeZone = "Europe/Zurich";
  i18n.defaultLocale = "en_US.UTF-8";
  hardware.enableRedistributableFirmware = true;
  boot.supportedFilesystems.zfs = true;
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  # The installation profile supplies NetworkManager, Git, OpenSSH,
  # smartmontools, nvme-cli, jq, pciutils and usbutils.
  environment.etc."installer-flake".source = source;
  environment.systemPackages = [
    installer
    (pkgs.writeShellScriptBin "recover-system" ''
      exec ${installer}/bin/install-system --recover "$@"
    '')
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
    Run install-system for the menu, or recover-system for existing installations.
    The bundled configuration is in /etc/installer-flake.
  '';
}
