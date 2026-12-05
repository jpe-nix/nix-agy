{
  description = "Declarative Antigravity CLI (agy) on home-manager — Auto Mode by default, upstream defaults everywhere else.";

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

    # Org-wide dev-hygiene (treefmt + pre-commit + zizmor) as a flake-module,
    # the same one nix-claude-code imports. Lean: treefmt-nix + git-hooks
    # only, with the org-wide config kept in one home instead of inlined.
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
        "x86_64-darwin"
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
