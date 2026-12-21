{
  config,
  inputs,
  pkgs,
  ...
}:
let
  mkScript =
    name: runtimeInputs: file:
    pkgs.writeShellApplication {
      inherit name runtimeInputs;
      text = builtins.readFile file;
    };

  hyprland = inputs.hyprland.packages.${pkgs.stdenv.hostPlatform.system}.hyprland;

  maxfetch = mkScript "maxfetch" (with pkgs; [
    coreutils
    gawk
    gnused
    ncurses
    nix
    procps
  ]) ./scripts/maxfetch.sh;

  archiveInputs = with pkgs; [
    coreutils
    gnutar
    gzip
  ];
  compress = mkScript "compress" archiveInputs ./scripts/compress.sh;
  extract = mkScript "extract" archiveInputs ./scripts/extract.sh;

  shutdown-script = mkScript "shutdown-script" (with pkgs; [
    coreutils
    fuzzel
    libnotify
    systemd
  ]) ./scripts/shutdown-script.sh;

  connect-vpn = mkScript "connect-vpn" (with pkgs; [
    coreutils
    freerdp
    gawk
    glibc.bin
    hyprland
    iproute2
    openfortivpn
    openfortivpn-webview
    xdg-utils
    zenity
  ]) ./scripts/connect_vpn.sh;

  fzfdiff = mkScript "fzfdiff" (with pkgs; [
    fzf
    git
  ]) ./scripts/fzfdiff.sh;

  record = pkgs.writeShellApplication {
    name = "record";
    runtimeInputs = with pkgs; [
      coreutils
      ffmpeg
      gifsicle
      hyprland
      jq
      libnotify
      procps
      slurp
      systemd
      wf-recorder
      wl-clipboard
      zenity
    ];
    text = builtins.readFile ./scripts/record.sh;
  };

in
{
  home.file.".local/bin/work-rdp".source = ./scripts/connect_vpn.sh;
  home.file.".local/lib/work-rdp/secret-tool".source = "${pkgs.libsecret}/bin/secret-tool";
  # FreeRDP otherwise consumes Right Shift plus ordinary letters, including R.
  xdg.configFile."freerdp/sdl-freerdp.json".text = builtins.toJSON {
    SDL_KeyModMask = [
      "KMOD_LCTRL"
      "KMOD_LSHIFT"
    ];
    SDL_Disconnect = "SDL_SCANCODE_F12";
    SDL_Minimize = "SDL_SCANCODE_F11";
    SDL_Fullscreen = "SDL_SCANCODE_F10";
    SDL_Grab = "SDL_SCANCODE_F9";
    SDL_Info = "SDL_SCANCODE_F8";
    SDL_Resizeable = "SDL_SCANCODE_F7";
  };
  xdg.dataFile."applications/work-rdp.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Work Desktop
    Comment=Connect to Windows via FortiVPN and Microsoft sign-in
    Exec=kitty --hold ${config.home.homeDirectory}/.local/bin/work-rdp
    Icon=org.remmina.Remmina
    Categories=Network;RemoteAccess;
    Keywords=Windows;RDP;FortiVPN;
  '';

  home.packages = [
    maxfetch

    compress
    extract

    shutdown-script

    connect-vpn

    fzfdiff

    record
  ];
}
