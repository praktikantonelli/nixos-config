{ pkgs, username, ... }:

let
  # Ignore user configuration for all three programs in the recovery path.
  terminal = "${pkgs.kitty}/bin/kitty --config NONE ${pkgs.bashInteractive}/bin/bash --noprofile --norc";
  diagnostics = pkgs.writeShellScript "recovery-shell" ''
    unit=home-manager-${username}.service
    if ! ${pkgs.systemd}/bin/systemctl is-active --quiet "$unit"; then
      echo "Home Manager is inactive. Recent activation logs follow."
      ${pkgs.systemd}/bin/journalctl --no-pager -b -u "$unit" -n 25
      echo "After resolving conflicts, run sudo systemctl restart $unit"
    fi
    exec ${pkgs.bashInteractive}/bin/bash --noprofile --norc
  '';
  launcher = "${pkgs.fuzzel}/bin/fuzzel --config=/dev/null";

  recoveryConfig = pkgs.writeText "hyprland-recovery.lua" ''
    hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
    hl.config({ input = { kb_layout = "ch" } })

    hl.on("hyprland.start", function()
      hl.exec_cmd("${pkgs.kitty}/bin/kitty --config NONE ${diagnostics}")
    end)
    hl.bind("SUPER + Return", hl.dsp.exec_cmd("${terminal}"))
    hl.bind("SUPER + Space", hl.dsp.exec_cmd("${launcher}"))
    hl.bind("SUPER + Q", hl.dsp.window.close({}))
    hl.bind("SUPER + SHIFT + E", hl.dsp.exec_cmd("${pkgs.hyprland}/bin/hyprctl dispatch exit"))
  '';

  recoverySession = pkgs.writeTextFile {
    name = "hyprland-recovery";
    destination = "/share/wayland-sessions/hyprland-recovery.desktop";
    passthru.providedSessions = [ "hyprland-recovery" ];
    text = ''
      [Desktop Entry]
      Name=Hyprland (Recovery)
      Comment=Start a clean Bash terminal with system-wide tools
      Exec=${pkgs.hyprland}/bin/start-hyprland -- --config ${recoveryConfig}
      Type=Application
      DesktopNames=Hyprland
    '';
  };
in
{
  services.displayManager.sessionPackages = [ recoverySession ];
}
