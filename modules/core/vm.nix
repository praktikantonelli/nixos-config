{ username, pkgs, ... }: {
  virtualisation.libvirtd = {
    enable = true;
    qemu.swtpm.enable = true;
  };

  virtualisation.spiceUSBRedirection.enable = true;

  programs.virt-manager.enable = true;

  users.users.${username}.extraGroups = [
    "libvirtd"
  ];

  environment.systemPackages = with pkgs; [
    virt-viewer
    virtio-win
  ];
}
