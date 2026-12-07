{
  description = "Antigravity CLI via nix-agy — flake-parts configuration";

  inputs = {
    pins.url = "github:jpe-nix/jpe-nix-inputs-pins?ref=v0";

    nixpkgs.follows = "pins/nixpkgs-unstable";

    home-manager.follows = "pins/home-manager-unstable";

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    nix-agy = {
      url = "github:jpe-nix/nix-agy?ref=v1";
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
      systems = [ "x86_64-linux" ];
      imports = [ inputs.home-manager.flakeModules.home-manager ];

      flake.homeConfigurations."you" = inputs.home-manager.lib.homeManagerConfiguration {
        pkgs = import inputs.nixpkgs { system = "x86_64-linux"; };
        modules = [
          inputs.nix-agy.homeModules.default
          ./home.nix
        ];
      };
    };
}
