{ inputs, ... }:
{
  imports = [ inputs.treefmt-nix.flakeModule ];

  perSystem =
    { config, pkgs, ... }:
    let
      baseShell = pkgs.mkShell {
        packages = with pkgs; [
          just
          jq
          zsh
        ];
        shellHook = ''
          export SHELL=${pkgs.zsh}/bin/zsh
        '';
      };
    in
    {
      treefmt = {
        projectRootFile = "flake.nix";
        programs = {
          nixfmt.enable = true;
          deadnix.enable = true;
          statix.enable = true;
          shellcheck.enable = true;
        };
      };

      devShells.default = pkgs.mkShell {
        inputsFrom = [ baseShell ];
        packages = with pkgs; [
          nh
          statix
          nixd
          inputs.agenix.packages.${pkgs.stdenv.hostPlatform.system}.default
        ];
      };

      devShells.web = pkgs.mkShell {
        inputsFrom = [ baseShell ];
        packages = with pkgs; [
          nodejs
          pnpm
          typescript
          typescript-language-server
          vscode-langservers-extracted
        ];
      };
      devShells.go = pkgs.mkShell {
        inputsFrom = [ baseShell ];
        packages = with pkgs; [
          go
          golangci-lint
          gopls
        ];
      };
      devShells.python = pkgs.mkShell {
        inputsFrom = [ baseShell ];
        packages = [
          pkgs.basedpyright
          (pkgs.python313.withPackages (
            ps: with ps; [
              requests
              pyyaml
              pyopenssl
              python-dateutil
              hcloud
              ipykernel
            ]
          ))
        ];
      };
      devShells.infra = pkgs.mkShell {
        inputsFrom = [ config.devShells.default ];
        packages = with pkgs; [
          ansible
          awscli2
          hcloud
          iperf3
          opentofu
          openbao
          pwgen
          yaml-language-server
          terraform-ls
        ];
      };
    };
}
