{ inputs, pkgs, ... }:

let
  mkDisk = device: mountpoint: {
    type = "disk";
    inherit device;
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          type = "EF00";
          size = "2G";
          content = {
            type = "filesystem";
            format = "vfat";
            inherit mountpoint;
            mountOptions = [
              "umask=0077"
              "nofail"
            ];
          };
        };
        zfs = {
          size = "100%";
          content = {
            type = "zfs";
            pool = "zroot";
          };
        };
      };
    };
  };

  mkDataset = mountpoint: {
    type = "zfs_fs";
    options.mountpoint = "legacy";
    inherit mountpoint;
  };
in
{
  imports = [ inputs.disko.nixosModules.disko ];

  networking.hostId = "ea70bda9";
  services.zfs.autoScrub.enable = true;

  disko.devices = {
    disk = {
      # Disko processes disks in name order. Repartition the former Windows SSD first.
      primary = mkDisk "/dev/disk/by-id/nvme-eui.002538a65140cc8b" "/boot";
      secondary = mkDisk "/dev/disk/by-id/nvme-eui.002538a65140cc81" "/boot2";
    };

    zpool.zroot = {
      type = "zpool";
      mode = "mirror";
      # Reformatting the ESP leaves its old boot entries in firmware.
      # Match the former Windows ESP by PARTUUID, since boot numbers can change.
      postCreateHook = ''
        if [[ -d /sys/firmware/efi/efivars ]]; then
          efi=${pkgs.efibootmgr}/bin/efibootmgr
          "$efi" | ${pkgs.gawk}/bin/awk '
            /^Boot[0-9A-Fa-f]+\*? Windows Boot Manager[[:space:]]+HD\(1,GPT,01de6e12-1a03-4891-ade4-ad7d459bb89d,/ {
              print substr($1, 5, 4)
            }
          ' | while read -r entry; do
            "$efi" --bootnum "$entry" --delete-bootnum
          done
        fi
      '';
      options = {
        ashift = "12";
        autotrim = "on";
      };
      rootFsOptions = {
        mountpoint = "none";
        compression = "zstd";
        atime = "off";
        acltype = "posixacl";
        xattr = "sa";
      };
      datasets = {
        root = mkDataset "/";
        nix = mkDataset "/nix";
        home = mkDataset "/home";
      };
    };
  };
}
