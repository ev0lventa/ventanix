{ config, inputs, lib, osConfig, pkgs, ... }:
let
  repo = "${config.home.homeDirectory}/nixos-config";
  flake = "(builtins.getFlake ${builtins.toJSON repo})";
  hostOptions = "${flake}.nixosConfigurations.${osConfig.networking.hostName}.options";
in {
  imports = [ inputs.nvf.homeModules.default ];

  programs.nvf = {
    enable = true;

    settings.vim = {
      options = {
        number = true;
        cursorline = true;
        signcolumn = "yes";
        ignorecase = true;
        smartcase = true;
        scrolloff = 4;
        termguicolors = false;
      };
      undoFile.enable = true;

      clipboard = {
        enable = true;
        registers = "unnamedplus";
        providers.wl-copy.enable = true;
      };

      lsp.enable = true;
      lsp.servers.nixd.before_init = lib.generators.mkLuaInline ''
        function(_, server)
          local repo = vim.uv.fs_realpath(${builtins.toJSON repo})
          if not repo or not server.root_dir or vim.uv.fs_realpath(server.root_dir) ~= repo then
            return
          end

          server.settings = vim.tbl_deep_extend("force", server.settings or {}, {
            nixd = {
              nixpkgs = { expr = ${builtins.toJSON "import ${flake}.inputs.nixpkgs {}"} },
              options = {
                nixos = { expr = ${builtins.toJSON hostOptions} },
                home_manager = { expr = ${builtins.toJSON "(${hostOptions}.home-manager.users.type.getSubOptions [])"} },
              },
            },
          })
        end
      '';
      languages = {
        enableTreesitter = true;
        enableFormat = true;
        nix = {
          enable = true;
          lsp.servers = [ "nixd" ];
          format.type = [ "nixfmt" ];
        };
        lua.enable = true;
        bash.enable = true;
        zsh = {
          enable = true;
          lsp.enable = false;
          format.enable = false;
        };
      };

      autocomplete.blink-cmp = {
        enable = true;
        setupOpts.fuzzy.implementation = "lua";
      };
      binds.whichKey.enable = true;
      git.gitsigns.enable = true;
      utility.oil-nvim.enable = true;

      telescope = {
        enable = true;
        mappings = {
          findFiles = "<leader>ff";
          liveGrep = "<leader>fg";
          buffers = "<leader>fb";
        };
        setupOpts.defaults.vimgrep_arguments = [
          (lib.getExe pkgs.ripgrep)
          "--color=never"
          "--no-heading"
          "--with-filename"
          "--line-number"
          "--column"
          "--smart-case"
        ];
      };

      keymaps = [{
        mode = "n";
        key = "<leader>e";
        action = "<cmd>Oil<CR>";
        desc = "Open parent directory";
      }];
    };
  };
}
