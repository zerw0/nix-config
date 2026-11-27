{
  config,
  lib,
  pkgs,
  nixvimNixpkgs,
  ...
}:
let
  development = config.dots.nvim.development.enable;
in
{
  options.dots.nvim.development.enable =
    lib.mkEnableOption "Neovim development plugins and language servers";

  config.programs.nixvim = {
    enable = true;
    enableMan = false;
    nixpkgs.source = nixvimNixpkgs;
    viAlias = true;
    vimAlias = true;
    defaultEditor = true;
    colorscheme = "gruvbox";

    opts = {
      compatible = false;
      shell = "zsh";
      textwidth = 0;
      clipboard = "unnamedplus";
      backspace = "indent,eol,start";
      termguicolors = true;
      background = "dark";
      number = true;
      relativenumber = true;
      encoding = "utf-8";
      laststatus = 2;
      signcolumn = "yes";
      updatetime = 300;
      completeopt = [
        "menu"
        "menuone"
        "noselect"
      ];
      swapfile = false;
      backup = false;
      undofile = true;
      timeoutlen = 300;
    };

    globals = {
      mapleader = " ";
      maplocalleader = ",";
    };

    colorschemes.gruvbox = {
      enable = true;
      settings.contrast = "hard";
    };

    plugins = lib.mkIf development {
      lsp = {
        enable = true;
        servers = {
          ts_ls = {
            enable = true;
            package =
              let
                server = pkgs.typescript-language-server;
              in
              if
                pkgs.stdenv.hostPlatform.isDarwin
                && server.version == "6.0.2"
                && server.pnpmDeps.outputHash == "sha256-MUSxDMlbG21KSesGdEvqa2kEpuVfLlXRUX1qV/FGsSo="
              then
                server.overrideAttrs (old: {
                  # The pinned 6.0.2 pnpm dependency hash differs on Darwin.
                  # Remove this workaround when nixpkgs fixes the dependency fetcher.
                  pnpmDeps = old.pnpmDeps.overrideAttrs {
                    outputHash = "sha256-PmyJb8090pEPc09Tbv8RgdvQpzpba2L8ve87+aVncQU=";
                  };
                })
              else
                server;
          };
          pyright.enable = true;
          html.enable = true;
          cssls.enable = true;
          jsonls.enable = true;
          nixd.enable = true;
        };
      };
      cmp = {
        enable = true;
        autoEnableSources = true;
        settings = {
          snippet.expand = "function(args) vim.snippet.expand(args.body) end";
          sources = [
            { name = "nvim_lsp"; }
            { name = "path"; }
            { name = "buffer"; }
          ];
          mapping = {
            "<C-Space>" = "cmp.mapping.complete()";
            "<C-d>" = "cmp.mapping.scroll_docs(-4)";
            "<C-f>" = "cmp.mapping.scroll_docs(4)";
            "<C-e>" = "cmp.mapping.close()";
            "<CR>" = "cmp.mapping.confirm({ select = true })";
            "<Tab>" = "cmp.mapping(cmp.mapping.select_next_item(), {'i', 's'})";
            "<S-Tab>" = "cmp.mapping(cmp.mapping.select_prev_item(), {'i', 's'})";
          };
        };
      };
      cmp-nvim-lsp.enable = true;
      cmp-buffer.enable = true;
      cmp-path.enable = true;
      treesitter = {
        enable = true;
        grammarPackages = with pkgs.vimPlugins.nvim-treesitter.builtGrammars; [
          bash
          c
          css
          dockerfile
          git_config
          git_rebase
          gitattributes
          gitcommit
          gitignore
          go
          html
          javascript
          json
          lua
          markdown
          markdown_inline
          nix
          python
          regex
          toml
          tsx
          typescript
          vim
          vimdoc
          yaml
        ];
      };
      telescope = {
        enable = true;
        keymaps = {
          "<leader>ff" = "find_files";
          "<leader>fg" = "live_grep";
          "<leader>fb" = "buffers";
          "<leader>fh" = "help_tags";
        };
        extensions.fzf-native.enable = true;
      };
      gitsigns = {
        enable = true;
        settings = {
          signs = {
            add.text = "✚";
            change.text = "✹";
            delete.text = "-";
            topdelete.text = "-";
            changedelete.text = "-";
          };
        };
      };
      web-devicons.enable = false;
      vim-surround.enable = true;
    };

    autoCmd = lib.optionals development [
      {
        event = "FileType";
        pattern = "python";
        command = "setlocal tabstop=4 softtabstop=4 shiftwidth=4 textwidth=79 expandtab autoindent";
      }
      {
        event = "FileType";
        pattern = [
          "javascript"
          "typescript"
          "html"
          "css"
          "json"
        ];
        command = "setlocal tabstop=2 softtabstop=2 shiftwidth=2 expandtab";
      }
    ];

    keymaps = [
      {
        mode = "n";
        key = "Q";
        action = "<Nop>";
      }
      {
        mode = "n";
        key = "<leader>c";
        action = ":lcl<CR>:pc<CR>:cclose<CR>";
        options.desc = "Close lists";
      }
    ]
    ++ lib.optionals development [
      {
        mode = "n";
        key = "]h";
        action = ":Gitsigns next_hunk<CR>";
        options.desc = "Next hunk";
      }
      {
        mode = "n";
        key = "[h";
        action = ":Gitsigns prev_hunk<CR>";
        options.desc = "Prev hunk";
      }
      {
        mode = "n";
        key = "<leader>hs";
        action = ":Gitsigns stage_hunk<CR>";
        options.desc = "Stage hunk";
      }
      {
        mode = "n";
        key = "<leader>hu";
        action = ":Gitsigns undo_stage_hunk<CR>";
        options.desc = "Undo stage";
      }
      {
        mode = "n";
        key = "<leader>hp";
        action = ":Gitsigns preview_hunk<CR>";
        options.desc = "Preview hunk";
      }
      {
        mode = "n";
        key = "gd";
        action = "<cmd>lua vim.lsp.buf.definition()<CR>";
        options.desc = "Go to definition";
      }
      {
        mode = "n";
        key = "gr";
        action = "<cmd>lua vim.lsp.buf.references()<CR>";
        options.desc = "References";
      }
      {
        mode = "n";
        key = "K";
        action = "<cmd>lua vim.lsp.buf.hover()<CR>";
        options.desc = "Hover";
      }
      {
        mode = "n";
        key = "<leader>rn";
        action = "<cmd>lua vim.lsp.buf.rename()<CR>";
        options.desc = "Rename";
      }
      {
        mode = "n";
        key = "<leader>ca";
        action = "<cmd>lua vim.lsp.buf.code_action()<CR>";
        options.desc = "Code action";
      }
    ];
  };
}
