{ config, username, ... }:

let
  homePath = config.users.users.${username}.home;
  userGroup = config.users.users.${username}.group;
in
{
  services.syncthing = {
    user = username;
    group = userGroup;

    settings.folders = {
      Books.path = "${homePath}/Books";
      Audiobooks.path = "${homePath}/Audiobooks";
      Music.path = "${homePath}/Music";
    };
  };

  systemd.services.syncthing.serviceConfig = {
    UMask = "0022";
    StateDirectory = "syncthing";
    StateDirectoryMode = "0700";
  };

  systemd.tmpfiles.rules = [
    "d ${homePath}/Books 0755 ${username} ${userGroup} - -"
    "d ${homePath}/Audiobooks 0755 ${username} ${userGroup} - -"
    "d ${homePath}/Music 0755 ${username} ${userGroup} - -"
  ];
}
