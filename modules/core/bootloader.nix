{ pkgs, ... }: {
  boot = {
    kernelPackages = pkgs.linuxPackages_latest;

    loader = {
      systemd-boot.enable = false;
      grub = {
        enable = true;
        device = "nodev";
        efiSupport = true;
        efiInstallAsRemovable = false;
      };
      efi.canTouchEfiVariables = true;
      efi.efiSysMountPoint = "/boot";
    };

    # temporarily disable
    plymouth.enable = false;
    consoleLogLevel = 3;

    kernelParams = [
      # "quiet"
      "rd.udev.log_level=3"
    ];

  };
}
