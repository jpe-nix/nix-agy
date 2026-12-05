{
  flake.lib = {
    mkLauncher = import ../lib/mk-launcher.nix;

    # A function taking `{ forbiddenModelNames ? [ ]; }` and returning the
    # policy constants (schemaUrl, forbiddenModelNames).
    settingsPolicy = import ../lib/settings-policy.nix;

    # `validateSettings { pkgs; schemaFile; ... }` builds the hard-fail
    # settings validator; the vendored schema validates offline by default.
    validateSettings =
      args: import ../lib/validate-settings.nix ({ schemaFile = ../schemas/settings.json; } // args);
  };
}
