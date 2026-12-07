{
  description = "Upstream-default Antigravity CLI configuration as composable Home Manager modules.";

  inputs = {
    pins.url = "github:jpe-nix/jpe-nix-inputs-pins?ref=v0";

    nixpkgs.follows = "pins/nixpkgs-unstable";

    home-manager.follows = "pins/home-manager-unstable";

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    dryvist-github = {
      url = "github:JacobPEvans/.github?ref=v1";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];

      imports = [
        ./flake/modules.nix
        ./flake/lib.nix
        inputs.dryvist-github.flakeModules.dev-hygiene
        ./flake/checks.nix
        ./flake/dev-shell.nix
        ./flake/templates.nix
      ];
    };
}
