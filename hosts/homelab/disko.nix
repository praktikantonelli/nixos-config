{ inputs, ... }:

{
  imports = [
    inputs.disko.nixosModules.disko
  ];
  # Never include the data HDD in the system disk's provisioning scripts.
  fileSystems."/srv" = {
    device = "/dev/disk/by-partlabel/disk-data-srv";
    fsType = "ext4";
    options = [ "noatime" ];
  };

  disko.devices = {
    disk = {
      # 128 GB Samsung SSD:
      # EFI system partition + NixOS root filesystem.
      system = {
        type = "disk";
        device = "/dev/disk/by-id/ata-SAMSUNG_MZNLF128HCHP-00000_S28TNXAGB29091";

        content = {
          type = "gpt";

          partitions = {
            ESP = {
              type = "EF00";
              size = "1G";

              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot";
                mountOptions = [
                  "umask=0077"
                ];
              };
            };

            root = {
              size = "100%";

              content = {
                type = "filesystem";
                format = "ext4";
                mountpoint = "/";

                # Reserve only 1% for root instead of ext4's
                # normal 5%, which is excessive on this disk.
                extraArgs = [
                  "-m"
                  "1"
                ];

                mountOptions = [
                  "noatime"
                ];
              };
            };
          };
        };
      };
    };
  };
}
