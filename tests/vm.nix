{
  pkgs,
  inputs,
  system,
  backupCommand,
}:
let
  inherit (inputs) nixpkgs;
  target =
    (nixpkgs.lib.nixosSystem {
      inherit system;
      specialArgs = {
        inherit inputs backupCommand;
        username = "luca";
      };
      modules = [
        ../hosts/laptop/disko.nix
        ../modules/core/recovery-session.nix
        inputs.home-manager.nixosModules.home-manager
        ./target.nix
      ];
    }).config.system.build;

  # Keep the public ISO free of test services, test accounts and VM fixtures.
  image =
    (nixpkgs.lib.nixosSystem {
      inherit system;
      specialArgs.disko = inputs.disko.packages.${system}.disko;
      modules = [
        ../installer.nix
        ({ lib, ... }: {
          boot.loader.timeout = lib.mkForce 1;
          boot.kernelParams = [ "console=ttyS0" ];
          systemd.services."serial-getty@ttyS0".enable = false;
          nix.settings.substituters = lib.mkForce [ ];
          systemd.services.exercise-installer = {
            wantedBy = [ "multi-user.target" ];
            after = [
              "NetworkManager.service"
              "systemd-user-sessions.service"
            ];

            environment = {
              TARGET_SYSTEM = "${target.toplevel}";
              LAYOUT = "${target.destroyFormatMount}";
            };
            serviceConfig = {
              StandardOutput = "tty";
              StandardError = "tty";
              TTYPath = "/dev/ttyS0";
              Type = "oneshot";
              TimeoutStartSec = "9min";
            };
            script = builtins.readFile ./live.sh;
          };
        })
      ];
    }).config.system.build.isoImage;
in
pkgs.runCommand "installer-uefi-test"
  {
    requiredSystemFeatures = [ "kvm" ];
    nativeBuildInputs = [ pkgs.qemu_kvm ];
  }
  ''
    cp ${pkgs.OVMF.fd}/FV/OVMF_VARS.fd vars.fd
    chmod u+w vars.fd
    truncate -s 16G disk.raw
    boot() {
      timeout 600 qemu-system-x86_64 -enable-kvm -machine q35 -cpu host -smp 4 -m 6144 \
        -vga virtio -display none -no-reboot -serial stdio -nic user,restrict=on \
        -drive if=pflash,format=raw,readonly=on,file=${pkgs.OVMF.fd}/FV/OVMF_CODE.fd \
        -drive if=pflash,format=raw,file=vars.fd \
        -drive if=none,id=ssd,cache=unsafe,format=raw,file=disk.raw \
        -device virtio-blk-pci,drive=ssd,serial=TEST-SSD "$@"
    }
    boot -cdrom ${image}/iso/*.iso -boot d | tee live.log
    grep -q "^INSTALLATION_PASSED" live.log
    boot | tee installed.log
    grep -q "^DESKTOP_PASSED" installed.log
    touch "$out"
  ''
