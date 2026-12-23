{
  description = "Luca Antonelli's nixos configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    hypr-contrib = {
      url = "github:hyprwm/contrib";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nordzy-cursors = {
      url = "github:guillaumeboehm/Nordzy-cursors";
      flake = false;
    };

    hyprland = {
      type = "git";
      url = "https://github.com/hyprwm/Hyprland";
      submodules = true;
    };

    firefox-addons = {
      url = "git+https://gitlab.com/rycee/nur-expressions.git?dir=pkgs/firefox-addons";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    spicetify-nix = {
      url = "github:gerg-l/spicetify-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Evaluate the flake as the normal user so this private input can use the
    # user's SSH credentials. Elevate only the NixOS activation step.
    secrets = {
      url = "git+ssh://git@github.com/praktikantonelli/nix-secrets.git?ref=main";
      inputs = { };
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };

    nix-hyprlogin = {
      url = "github:sashisashi569/nix-hyprlogin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko/latest";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    comin = {
      url = "github:nlewo/comin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      self,
      home-manager,
      ...
    }@inputs:
    let
      username = "luca";
      system = "x86_64-linux";
      mkInstaller = host:
        let
          target = self.nixosConfigurations.${host}.config;
        in
        (nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = {
            disko = inputs.disko.packages.${system}.disko;
            offline = if host == null then null else {
              inherit host;
              system = target.system.build.toplevel;
              layout = target.system.build.destroyFormatMount;
              # Copy the encrypted file alone for preflight, never the age identity.
              secrets = nixpkgs.legacyPackages.${system}.runCommand "secrets.yaml" { } ''
                cp ${target.sops.defaultSopsFile} "$out"
              '';
            };
          };
          modules = [ ./installer.nix ];
        }).config.system.build.isoImage;
      mkHost = host: homeModule:
        let
          specialArgs = { inherit self inputs username host; };
        in
        nixpkgs.lib.nixosSystem {
          inherit system specialArgs;
          modules = [
            ./hosts/${host}
            home-manager.nixosModules.home-manager
            ({ pkgs, ... }: {
              home-manager = {
                useGlobalPkgs = true;
                useUserPackages = true;
                extraSpecialArgs = specialArgs;
                users.${username} = import homeModule;

                # Preserve earlier backups when an application recreates a file.
                backupCommand = toString (pkgs.writeShellScript "hm-backup" ''
                  exec ${pkgs.coreutils}/bin/mv -T --backup=numbered -- "$1" "$1.hm-backup"
                '');
              };
            })
          ];
        };
    in
    {
      checks.${system} = import ./tests { inherit inputs system self; };

      packages.${system} = {
        installer = mkInstaller null;
        installer-desktop = mkInstaller "desktop";
        installer-laptop = mkInstaller "laptop";
        installer-homelab = mkInstaller "homelab";

        # Explicit, independent initialization for a new, empty data disk only.
        homelab-initialize-data = (nixpkgs.lib.nixosSystem {
          inherit system;
          modules = [
            inputs.disko.nixosModules.disko
            ./hosts/homelab/initialize-data.nix
          ];
        }).config.system.build.destroyFormatMount;
      };

      nixosConfigurations = {
        desktop = mkHost "desktop" ./hosts/desktop/home.nix;
        laptop = mkHost "laptop" ./hosts/laptop/home.nix;
        homelab = mkHost "homelab" ./modules/home/homelab.nix;
      };
    };
}
