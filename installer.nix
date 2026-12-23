{
  modulesPath,
  pkgs,
  lib,
  disko,
  specialArgs,
  ...
}:

let
  offline = specialArgs.offline or null;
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
      OFFLINE_HOST = if offline == null then "" else offline.host;
    }
    // lib.optionalAttrs (offline != null) {
      # Store references in the wrapper include both closures in the ISO.
      OFFLINE_SYSTEM = toString offline.system;
      OFFLINE_LAYOUT = toString offline.layout;
      OFFLINE_SECRETS = toString offline.secrets;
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
    edition = if offline == null then "luca-installer" else "luca-offline-${offline.host}";
    volumeID = if offline == null then "NIXOS_LUCA" else "NIXOS_${lib.toUpper offline.host}";
    squashfsCompression = "zstd -Xcompression-level 6";
  };
  # nixos-install copies from the live store. Do not consult binary caches offline.
  nix.settings.substituters = lib.mkIf (offline != null) (lib.mkForce [ ]);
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
    ${lib.optionalString (
      offline != null
    ) "Private offline image for ${offline.host}. Bring its age identity separately."}
  '';
}
