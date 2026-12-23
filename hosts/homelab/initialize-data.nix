# Destructive. Only used by the separate homelab-initialize-data package.
{
  disko.devices.disk.data = {
    device = "/dev/disk/by-id/ata-ST1000DM003-1ER162_W4Y6LJSV";
    content = {
      type = "gpt";
      partitions.srv = {
        label = "disk-data-srv";
        size = "100%";
        content = {
          type = "filesystem";
          format = "ext4";
          mountpoint = "/srv";
          extraArgs = [ "-m" "0" ];
          mountOptions = [ "noatime" ];
        };
      };
    };
  };
}
