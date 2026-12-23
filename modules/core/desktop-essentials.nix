{ pkgs, ... }:

{
  # Keep a usable desktop even when the user's profile hasn't activated.
  environment.systemPackages = with pkgs; [
    kitty
    fuzzel
    nano
    curl
    wl-clipboard
    firefox
  ];
}
