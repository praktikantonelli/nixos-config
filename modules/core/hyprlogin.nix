{
  config,
  pkgs,
  lib,
  host,
  username,
  inputs,
  ...
}:

let
  desktops = config.services.displayManager.sessionData.desktops;

  mainMonitor = {
    desktop = {
      output = "DP-1";
      mode = "3840x1600@144";
    };
    laptop = {
      output = "eDP-1";
      mode = "1920x1080@60";
    };
  }.${host};

  runtimePath =
    lib.makeBinPath [
      pkgs.bash
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.gnused
      pkgs.hyprland
      pkgs.uwsm
      pkgs.hyprlogin
    ]
    + ":/run/current-system/sw/bin";

  hyprloginConfig = session: pkgs.writeText "hyprlogin.conf" ''

        general {
          exit_command = ${pkgs.hyprland}/bin/hyprctl dispatch exit
          disable_loading_bar = true
          hide_cursor = true
        }

        sessions {
          wayland_path = ${desktops}/share/wayland-sessions
          x11_path = ${desktops}/share/xsessions

          default_user = ${username}
          default_session = ${session}
        }

        $red = rgb(cc241d)
        $yellow = rgb(d79921)
        $lavender = rgb(458588)

        $mauve = rgb(b16286)
        $mauveAlpha = b16286

        $base = rgb(1e1e2e)
        $surface0 = rgb(313244)
        $text = rgb(fbf1c7)
        $textAlpha = fbf1c7

        $accent = $lavender
        $accentAlpha = $mauveAlpha
        $font = JetBrainsMono Nerd Font

        # BACKGROUND
        background {
          monitor =
          path = ${./../../wallpapers/lock-screen.png}
          color = $base
          blur_passes = 0
        }

        # TIME
        label {
          monitor =
          color = $text
          text = <b><big> $TIME </big></b>
          font_size = 110
          font_family = $font
          shadow_passes = 3
          shadow_size = 3

          position = 0, -100
          halign = center
          valign = top
        }

        # DATE 
        label {
          monitor = 
          text = cmd[update:43200000] echo "$(date +"%A, %d %B %Y")"
          color = $text
          font_size = 18
          font_family = $font
          position = 0, -300
          halign = center
          valign = top
        }

        # USER AVATAR

        image {
          monitor = 
          size = 125
          border_color = $accent

          position = 0, -450
          halign = center
          valign = center
        }

        # INPUT FIELD
        input-field {
          monitor =
          size = 300, 60
          outline_thickness = 4
          dots_size = 0.2
          dots_spacing = 0.4
          dots_center = true
          outer_color = $accent
          inner_color = $surface0
          font_color = $text
          fade_on_empty = false
          placeholder_text = <span foreground="##$textAlpha"><i>󰌾</i></span>
          hide_input = false
          check_color = $accent
          fail_color = $red
          fail_text = <i>$FAIL <b>($ATTEMPTS)</b></i>
          capslock_color = $yellow
          position = 0, -100
          halign = center
          valign = center
        }
    }

  '';

  hyprlandGreeterConfig = session: pkgs.writeText "hyprland-greeter.lua" ''
    -- Keep all other outputs off until the user's Hyprland session starts.
    hl.monitor({ output = "", disabled = true })
    hl.monitor({
      output = "${mainMonitor.output}",
      mode = "${mainMonitor.mode}",
      position = "0x0",
      scale = 1,
    })

    hl.config({
      input={
        kb_layout="ch",
      },
      misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
      },
    })

    hl.on("hyprland.start", function()
      hl.exec_cmd("${pkgs.hyprlogin}/bin/hyprlogin -c ${hyprloginConfig session}")
    end)
  '';

  startHyprloginGreeter = pkgs.writeShellScript "start-hyprlogin-greeter" ''
    export PATH="${runtimePath}"
    export XDG_DATA_DIRS="${desktops}/share:/run/current-system/sw/share:/usr/share''${XDG_DATA_DIRS:+:$XDG_DATA_DIRS}"
    export TZDIR="/etc/zoneinfo"
    export TZ="Europe/Zurich"

    if ${pkgs.systemd}/bin/systemctl is-active --quiet home-manager-${username}.service; then
      config=${hyprlandGreeterConfig "hyprland-uwsm.desktop"}
    else
      config=${hyprlandGreeterConfig "hyprland-recovery.desktop"}
    fi
    exec ${pkgs.hyprland}/bin/start-hyprland -- --config "$config"
  '';
in
{

  nixpkgs.overlays = [
    inputs.nix-hyprlogin.overlays.default

    (_final: prev: {
      hyprlogin =
        (prev.hyprlogin.override {
          gcc15Stdenv = _final.gcc16Stdenv;
        }).overrideAttrs
          (old: {
            postPatch = (old.postPatch or "") + ''
              substituteInPlace src/core/Seat.cpp --replace-fail "return m_pSeat;" "return !!m_pSeat;"

              substituteInPlace src/defines.hpp --replace-fail "using namespace Hyprgraphics;" ""

              substituteInPlace src/renderer/AsyncResourceManager.hpp --replace-fail "const CTextResource::" "const Hyprgraphics::CTextResource::" --replace-fail "ASP<IAsyncResource>" "ASP<Hyprgraphics::IAsyncResource>"
            '';
          });
    })
  ];
  imports = [ inputs.nix-hyprlogin.nixosModules.default ];

  programs.uwsm.enable = true;

  environment.systemPackages = [
    desktops
    pkgs.hyprlogin
  ];

  services.greetd = {
    enable = true;

    settings = {
      terminal.vt = 1;

      default_session = {
        command = "${startHyprloginGreeter}";
        user = "greeter";
      };
    };
  };

  # Wait for activation, but keep the greeter available on failure.
  systemd.services.greetd.after = [ "home-manager-${username}.service" ];
  systemd.services.greetd.serviceConfig = {
    StandardOutput = "journal";
    StandardError = "journal";
  };

  users.users.greeter.extraGroups = [
    "video"
    "render"
    "input"
  ];

  users.groups.greeter = { };
}
