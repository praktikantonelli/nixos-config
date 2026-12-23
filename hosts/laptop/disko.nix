{ inputs, lib, ... }:

let
  rootUUID = "d763b0db-e264-4bdf-940b-14defa55c380";
  espUUID = "AEE5-AF3D";
in
{
  imports = [ inputs.disko.nixosModules.disko ];

  # Existing partitions predate Disko's GPT labels. Keep booting by UUID.
  fileSystems."/".device = lib.mkForce "/dev/disk/by-uuid/${rootUUID}";
  fileSystems."/boot".device = lib.mkForce "/dev/disk/by-uuid/${espUUID}";

  disko.devices.disk.laptop = {
    # Only the live installer maps this alias to a verified whole disk.
    device = "/dev/laptop-install-target";
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            extraArgs = [ "-i" (builtins.replaceStrings [ "-" ] [ "" ] espUUID) ];
            mountpoint = "/boot";
            mountOptions = [ "fmask=0022" "dmask=0022" ];
          };
        };
        root = {
          size = "100%";
          content = {
            type = "filesystem";
            format = "ext4";
            extraArgs = [ "-U" rootUUID ];
            mountpoint = "/";
          };
        };
      };
    };
  };
}
