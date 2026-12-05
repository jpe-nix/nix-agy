_:
let
  settingsPolicy = import ../lib/settings-policy.nix;
in
{
  flake.lib = {
    inherit settingsPolicy;

    mkLauncher = import ../lib/mk-launcher.nix;

    validateSettings =
      args:
      import ../lib/validate-settings.nix (
        {
          schemaFile = ../schemas/settings.json;
        }
        // args
      );
  };
}
