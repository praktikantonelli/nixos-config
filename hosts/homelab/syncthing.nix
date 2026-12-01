{ ... }:

{
  services.syncthing = {
    user = "syncthing";
    group = "syncthing";

    settings.folders = {
      Books.path = "/srv/bookorbit/books";
      Audiobooks.path = "/srv/bookorbit/audiobooks";
      Music.path = "/srv/music";
    };
  };

  users.users.syncthing.extraGroups = [ "media" ];

  systemd.services.syncthing.serviceConfig = {
    UMask = "0002";
    SupplementaryGroups = [ "media" ];
  };
  systemd.tmpfiles.rules = [
    "d /srv/music 2775 syncthing media - -"
    "a+ /srv/music - - - - group:media:rwx,d:group:media:rwx,d:mask::rwx"
  ];
}
