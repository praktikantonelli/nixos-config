{
  inputs,
  host,
  username,
  lib,
  ...
}:
let
  allDevices = {
    "Desktop-Windows" = {
      id = inputs.secrets.syncthing-ids.windows;
    };
    "phone" = {
      id = inputs.secrets.syncthing-ids.phone;
    };
    "laptop" = {
      id = inputs.secrets.syncthing-ids.laptop;
    };
    "homelab" = {
      id = inputs.secrets.syncthing-ids.homelab;
    };
    "desktop" = {
      id = inputs.secrets.syncthing-ids.desktop-nixos;
    };
  };
  peers = lib.removeAttrs allDevices [ host ]; # avoids referencing only other devices for folders
  peerNames = builtins.attrNames peers;

  isHomelab = host == "homelab";
  musicPath = if isHomelab then "/srv/music" else "/home/${username}/Music";
  bookPath = if isHomelab then "/srv/bookorbit/books" else "/home/${username}/Books";
  audiobookPath = if isHomelab then "/srv/bookorbit/audiobooks/" else "/home/${username}/Audiobooks";
in
{
  services.syncthing = {
    enable = true;
    openDefaultPorts = true;
    user = if isHomelab then "syncthing" else username;
    group = if isHomelab then "syncthing" else "users";

    settings = {
      devices = peers;
      folders = {
        "Books" = {
          path = bookPath;
          devices = peerNames;
          ignorePerms = true;
        };
        "Audiobooks" = {
          path = audiobookPath;
          devices = peerNames;
          ignorePerms = true;
        };
        "Music" = {
          path = musicPath;
          devices = peerNames;
          ignorePerms = true;
        };
      };
    };
  };

  # add syncthing user to media group for accessing media directories in /srv
  users.users.syncthing.extraGroups = [ "media" ];

  # make syncthing-created files group-readable/writable
  systemd.services.syncthing.serviceConfig = {
    UMask = "0002";
    SupplementaryGroups = [ "media" ];
  };

  systemd.tmpfiles.rules =
    if isHomelab then
      [
        "d /srv/music 2775 syncthing media - -"
        "a+ /srv/music - - - - group:media:rwx,d:group:media:rwx,d:mask::rwx"

        "d /srv/bookorbit 2775 syncthing media - -"
        "a+ /srv/bookorbit - - - - group:media:rwx,d:group:media:rwx,d:mask::rwx"

        "d /srv/bookorbit/books 2775 syncthing media - -"
        "d /srv/bookorbit/audiobooks 2775 syncthing media - -"
      ]
    else
      [
        "d ${musicPath} 0755 ${username} users - -"
        "d ${bookPath} 0755 ${username} users - -"
        "d ${audiobookPath} 0755 ${username} users - -"
      ];
}
