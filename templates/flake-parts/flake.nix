{
  description = "Antigravity CLI (agy) via nix-agy — flake-parts setup";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    nix-agy = {
      url = "github:jpe-nix/nix-agy";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
        flake-parts.follows = "flake-parts";
      };
    };
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-darwin"
      ];
      imports = [ inputs.home-manager.flakeModules.home-manager ];
      flake = {
        homeConfigurations."you" = inputs.home-manager.lib.homeManagerConfiguration {
          # The CLI package in nixpkgs is unfree; allow exactly that package.
          pkgs = import inputs.nixpkgs {
            system = builtins.currentSystem or "x86_64-linux";
            config.allowUnfreePredicate =
              pkg: builtins.elem (inputs.nixpkgs.lib.getName pkg) [ "antigravity-cli" ];
          };
          modules = [
            inputs.nix-agy.homeModules.default
            (_: {
              home = {
                username = "you";
                homeDirectory = "/home/you";
                stateVersion = "26.05";
              };
              programs.antigravity-cli.enable = true;
            })
          ];
        };
      };
    };
}
