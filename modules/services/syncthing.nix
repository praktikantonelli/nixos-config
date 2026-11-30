{
  inputs,
  host,
  lib,
  ...
}:

let
  allDevices = {
    "Desktop-Windows".id = inputs.secrets.syncthing-ids.windows;
    phone.id = inputs.secrets.syncthing-ids.phone;
    laptop.id = inputs.secrets.syncthing-ids.laptop;
    homelab.id = inputs.secrets.syncthing-ids.homelab;
    desktop.id = inputs.secrets.syncthing-ids.desktop-nixos;
  };

  peers = lib.removeAttrs allDevices [ host ];
  peerNames = builtins.attrNames peers;
in
{
  services.syncthing = {
    enable = true;
    openDefaultPorts = true;
    overrideDevices = true;
    overrideFolders = true;

    settings = {
      devices = peers;

      folders = {
        Books = {
          devices = peerNames;
          ignorePerms = true;
        };

        Audiobooks = {
          devices = peerNames;
          ignorePerms = true;
        };

        Music = {
          devices = peerNames;
          ignorePerms = true;
        };
      };
    };
  };
}
