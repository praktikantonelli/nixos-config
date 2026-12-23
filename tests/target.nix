{
  config,
  backupCommand,
  pkgs,
  inputs,
  ...
}:
let
  desktops = config.services.displayManager.sessionData.desktops;
  recovery = pkgs.writeShellScript "test-recovery" ''
    exec >"$HOME/recovery.log" 2>&1
    export LIBGL_ALWAYS_SOFTWARE=1 AQ_NO_MODIFIERS=1
    export PATH=/run/current-system/sw/bin:$PATH
    set -x
    exec $(sed -n 's/^Exec=//p' ${desktops}/share/wayland-sessions/hyprland-recovery.desktop)
  '';
in
{
  boot = {
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
      timeout = 1;
    };
    kernelParams = [ "console=ttyS0" ];
    initrd.availableKernelModules = [
      "virtio_pci"
      "virtio_blk"
    ];
  };
  systemd.services."serial-getty@ttyS0".enable = false;
  system.stateVersion = "24.05";
  users.users.luca.isNormalUser = true;
  nixpkgs.overlays = [
    (final: _: {
      hyprland = inputs.hyprland.packages.${final.stdenv.hostPlatform.system}.hyprland;
    })
  ];
  programs.hyprland.enable = true;
  hardware.graphics.enable = true;
  services.greetd = {
    enable = true;
    settings.default_session = {
      user = "luca";
      command = "${recovery}";
    };
  };
  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    inherit backupCommand;
    users.luca = { lib, ... }: {
      home = {
        stateVersion = "24.05";
        file.".config/example".text = "managed";
        activation.simulateFailure = lib.hm.dag.entryBefore [ "writeBoundary" ] ''
          if test -e /run/fail-activation; then exit 1; fi
        '';
      };
    };
  };
  systemd.services.check-desktop = {
    wantedBy = [ "multi-user.target" ];
    after = [
      "home-manager-luca.service"
      "greetd.service"
    ];
    path = [
      pkgs.bash
      pkgs.procps
      pkgs.systemd
      pkgs.coreutils
    ];
    serviceConfig = {
      Type = "oneshot";
      StandardOutput = "tty";
      StandardError = "tty";
      TTYPath = "/dev/ttyS0";
    };
    script = ''
      trap 'journalctl -u greetd -u home-manager-luca --no-pager -n 35; systemctl poweroff --no-block' EXIT
      set -ex
      systemctl is-active home-manager-luca
      test "$(cat /home/luca/.config/example)" = managed
      test "$(cat /home/luca/.config/example.hm-backup)" = original
      touch /run/fail-activation
      if systemctl restart home-manager-luca; then exit 1; fi
      systemctl is-failed home-manager-luca
      systemctl restart greetd
      if ! timeout 35 bash -c 'until pgrep -u luca -f "bash --noprofile --norc"; do sleep 1; done'; then
        ps -fu luca || true
        tail -80 /home/luca/recovery.log || true
        journalctl _UID=1000 -n 25 --no-pager || true
        exit 1
      fi
      rm /run/fail-activation
      systemctl restart home-manager-luca
      echo DESKTOP_PASSED
    '';
  };
}
