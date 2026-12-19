{
  description = "Home Manager configuration of fcaddet";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    nixvim.url = "github:nix-community/nixvim";
    vscode-extensions.url = "github:nix-community/nix-vscode-extensions";
    vscode-extensions.inputs.nixpkgs.follows = "nixpkgs";
    flake-parts.url = "github:hercules-ci/flake-parts";
    # Claude Code and its plugins (claude-code.nix). Pinned by flake.lock only: `nix flake update <name>` moves one.
    claude-code.url = "github:sadjow/claude-code-nix";
    claude-code.inputs.nixpkgs.follows = "nixpkgs";
    superpowers.url = "github:obra/superpowers";
    superpowers.flake = false;
    claude-plugins-official.url = "github:anthropics/claude-plugins-official";
    claude-plugins-official.flake = false;
    huggingface-skills.url = "github:huggingface/skills";
    huggingface-skills.flake = false;
  };

  outputs =
    inputs@{ flake-parts, ... }:
    # https://flake.parts/module-arguments.html
    flake-parts.lib.mkFlake { inherit inputs; } (
      top@{
        config,
        withSystem,
        moduleWithSystem,
        ...
      }:
      {
        imports = [
          # Optional: use external flake logic, e.g.
          # inputs.foo.flakeModules.default
          inputs.home-manager.flakeModules.home-manager
        ];
        flake = {
          nixpkgs.overlays = [
            inputs.nixvim.overlays.default
            inputs.vscode-extensions.overlays.default
          ];
          homeModules.fcaddet = {
            imports = [
              ./home.nix
              inputs.nixvim.homeModules.nixvim
              ./nvim.nix
              ./screen-reader.nix
              ./git-checks.nix
              (flake-parts.lib.importApply ./claude-code.nix { inherit inputs; })
            ];
          };
          homeModules.fcaddetNixOS = {
            imports = [
              ./nixos.nix
            ];
          };
          homeConfigurations.fcaddet = inputs.home-manager.lib.homeManagerConfiguration {
            pkgs = import inputs.nixpkgs {
              system = "x86_64-linux";
              overlays = config.flake.nixpkgs.overlays;
            };
            modules = [
              config.flake.homeModules.fcaddet
              {
                home.username = "fcaddet";
              }
            ];
          };
          homeConfigurations.f_caddet = inputs.home-manager.lib.homeManagerConfiguration {
            pkgs = import inputs.nixpkgs {
              system = "x86_64-linux";
              overlays = config.flake.nixpkgs.overlays;
            };
            modules = [
              config.flake.homeModules.fcaddet
              ./cybee.nix
              {
                home.username = "f_caddet";
              }
            ];
          };
        };
        systems = [
          # systems for which you want to build the `perSystem` attributes
          "x86_64-linux"
          # ...
        ];
        perSystem =
          {
            config,
            pkgs,
            lib,
            ...
          }:
          {
            # Recommended: move all package definitions here.
            # e.g. (assuming you have a nixpkgs input)
            # packages.foo = pkgs.callPackage ./foo/package.nix { };
            # packages.bar = pkgs.callPackage ./bar/package.nix {
            #   foo = config.packages.foo;
            # };

            # `nix fmt` formats every .nix file of the repository; `nix flake check` fails when one is not formatted.
            formatter = pkgs.nixfmt-tree;
            checks.nixfmt =
              pkgs.runCommand "nixfmt-check"
                {
                  nativeBuildInputs = [ pkgs.nixfmt ];
                  src = lib.fileset.toSource {
                    root = ./.;
                    fileset = lib.fileset.fileFilter (file: file.hasExt "nix") ./.;
                  };
                }
                ''
                  find "$src" -name '*.nix' -print0 | xargs -0 nixfmt --check
                  touch "$out"
                '';
          };
      }
    );
}
