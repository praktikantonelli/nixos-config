{ pkgs, ... }: {
  # Keep the checkout writable for plugin updates and local edits.
  home.packages = [
    (pkgs.writeShellApplication {
      name = "lazyvim-setup";
      runtimeInputs = [ pkgs.coreutils pkgs.git pkgs.openssh ];
      text = ''
        root="''${XDG_CONFIG_HOME:-$HOME/.config}"
        target="$root/nvim"
        if [[ -e "$target" || -L "$target" ]]; then
          echo "Leaving existing $target untouched."
          exit 0
        fi

        mkdir -p -- "$root"
        staging=$(mktemp -d "$root/.lazyvim.XXXXXXXX")
        trap 'rm -rf -- "$staging"' EXIT
        git clone git@github.com:praktikantonelli/lazyvim-config.git "$staging/nvim"
        mv -T --no-clobber -- "$staging/nvim" "$target"
        if [[ -d "$staging/nvim" ]]; then
          echo "Leaving existing $target untouched."
        else
          echo "Installed LazyVim in $target."
        fi
      '';
    })
  ];

  programs.neovim = {
    enable = true;
    extraPackages = with pkgs; [
      # LazyVim
      lua-language-server
      stylua
      # Telescope
      ripgrep
      # C compiler for treesitter
      gcc
      # prevents Mason from installing it in a non-working way
      tree-sitter
      # required for Mason
      unzip
      nodejs
      # required for nix
      statix
      nil

    ];
    # needed because of backwards compatibility
    withRuby = false;
    withPython3 = false;

    sideloadInitLua = true;

  };
}
