{ ... }: {
  imports = [
    ./hardware-configuration.nix
    ./../../modules/core/homelab.nix
    ./disko.nix
    ./sops.nix
    ./syncthing.nix
  ];

}
