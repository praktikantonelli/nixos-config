{ lib, pkgs, ... }: {
  # Use the default LTS kernel for OpenZFS compatibility.
  boot.kernelPackages = lib.mkForce pkgs.linuxPackages;
  boot.zfs.forceImportRoot = false;

  boot.loader.grub = {
    # The shared EFI configuration already installs GRUB on /boot.
    mirroredBoots = [
      {
        path = "/boot2";
        devices = [ "nodev" ];
      }
    ];

    # TEMP: enable text boot for debugging hanging boot attempts
    splashImage = null;
    gfxmodeEfi = "text";
    gfxpayloadEfi = "text";
  };
}
