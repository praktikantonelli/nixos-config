{ config, host, username, ... }: {
  imports = [
    ./bat.nix # better cat command
    ./discord.nix # discord with catppuccin theme
    ./fuzzel.nix # launcher
    ./git.nix # version control
    ./gtk.nix # gtk theme
    ./hyprland # window manager
    ./kitty.nix # terminal
    ./swaync/swaync.nix # notification deamon
    ./nvim.nix # lazyvim config
    ./packages.nix # other packages
    ./scripts/scripts.nix # personal scripts
    ./spicetify.nix # spotify client
    ./starship.nix # shell prompt
    ./swaylock.nix # lock screen
    ./vscodium.nix # vscode forck
    ./tmux.nix
    ./waybar # status bar
    ./nu.nix # nushell
    ./zen.nix # zen browser
    ./direnv.nix
  ];
  xdg.userDirs = {
    enable = true;
    createDirectories = true;
    setSessionVariables = false;
    extraConfig.SCREENSHOTS = "${config.home.homeDirectory}/Pictures/Screenshots";
  };

  home = {
    inherit username;
    homeDirectory = "/home/${username}";
    file."Pictures/wallpapers/wallpaper.png".source = ../../wallpapers/wallpaper.png;
    stateVersion = "24.05";
  };

  services = {
    network-manager-applet.enable = true;
    poweralertd.enable = host == "laptop";
  };
}
