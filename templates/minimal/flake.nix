{
  description = "Antigravity CLI via nix-agy — standalone Home Manager configuration";

  inputs = {
    pins.url = "github:jpe-nix/jpe-nix-inputs-pins?ref=v0";

    nixpkgs.follows = "pins/nixpkgs-unstable";

    home-manager.follows = "pins/home-manager-unstable";

    nix-agy = {
      url = "github:jpe-nix/nix-agy?ref=v1";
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
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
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
