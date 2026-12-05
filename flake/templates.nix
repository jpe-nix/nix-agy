_: {
  flake.templates = {
    minimal = {
      path = ../templates/minimal;
      description = "Standalone Home Manager configuration for Antigravity CLI.";
    };

    flake-parts = {
      path = ../templates/flake-parts;
      description = "Home Manager configuration for a flake-parts flake.";
    };
  };
}
