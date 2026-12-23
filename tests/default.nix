{
  inputs,
  system,
  self,
}:
let
  pkgs = inputs.nixpkgs.legacyPackages.${system};
  hosts = self.nixosConfigurations;
  mkVM =
    offline:
    import ./vm.nix {
      inherit
        pkgs
        inputs
        system
        offline
        ;
      inherit (hosts.laptop.config.home-manager) backupCommand;
    };
  hostChecks = builtins.mapAttrs (_: machine: machine.config.system.build.toplevel) hosts;
in
hostChecks
// {
  installer = self.packages.${system}.installer;
  storage =
    let
      lab = hosts.homelab.config;
      laptop = hosts.laptop.config;
      desktop = hosts.desktop.config;
      script = cfg: "${cfg.system.build.destroyFormatMount}/bin/disko-destroy-format-mount";
    in
    assert builtins.attrNames lab.disko.devices.disk == [ "system" ];
    assert lab.fileSystems."/srv".device == "/dev/disk/by-partlabel/disk-data-srv";
    assert laptop.boot.initrd.luks.devices == { };
    assert laptop.fileSystems."/".fsType == "ext4";
    assert desktop.disko.devices.zpool.zroot.mode == "mirror";
    pkgs.runCommand "installer-storage" { } ''
      grep -Fq '${lab.disko.devices.disk.system.device}' ${script lab}
      if grep -Eq 'ST1000DM003|disk-data-srv|/mnt/srv' ${script lab}; then exit 1; fi
      for device in ${desktop.disko.devices.disk.primary.device} ${desktop.disko.devices.disk.secondary.device}; do
        grep -Fq "$device" ${script desktop}
      done
      grep -Fq '/dev/laptop-install-target' ${script laptop}
      touch "$out"
    '';
  guards = pkgs.runCommand "installer-guards" { nativeBuildInputs = [ pkgs.shellcheck ]; } ''
    cp ${../install.sh} install.sh
    shellcheck install.sh
    shellcheck -x ${./guards.sh} ${./live.sh}
    bash ${./guards.sh}
    touch "$out"
  '';
  vm = mkVM false;
  offline-vm = mkVM true;
}
