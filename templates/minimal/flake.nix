{
  description = "Antigravity CLI (agy) via nix-agy — minimal home-manager standalone";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-agy = {
      url = "github:jpe-nix/nix-agy";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };
  };

  outputs =
    {
      nixpkgs,
      home-manager,
      nix-agy,
      ...
    }:
    let
      system = builtins.currentSystem or "x86_64-linux";
      # The CLI package in nixpkgs is unfree; allow exactly that package.
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfreePredicate =
          pkg:
          builtins.elem (nixpkgs.lib.getName pkg) [
            "antigravity-cli"
          ];
      };
    in
    {
      homeConfigurations."you" = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        modules = [
          nix-agy.homeModules.default
          ./home.nix
        ];
      };
    };
}
