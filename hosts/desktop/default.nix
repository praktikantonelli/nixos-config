{ pkgs, username, ... }: {
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    ../../modules/core
    ../../modules/core/steam.nix
    ../../modules/core/tailscale-client.nix
    ../../modules/core/sops.nix
    ../../modules/services
    ./boot.nix
    ./syncthing.nix
  ];

  services.power-profiles-daemon.enable = true;

  hardware.graphics.enable32Bit = true;

  # allow desktop to start while network is still connecting
  systemd.services.NetworkManager-wait-online.enable = false;

  boot.initrd.kernelModules = [ "amdgpu" ];

  environment.systemPackages = with pkgs; [
    vulkan-tools
    libva-utils
    wayland-utils
  ];

  users.users.${username}.extraGroups = [
    "video"
    "render"
  ];

}
