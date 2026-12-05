_: {
  perSystem =
    { config, pkgs, ... }:
    {
      devShells.default = pkgs.mkShell {
        inputsFrom = [ config.treefmt.build.devShell ];
        packages = with pkgs; [
          check-jsonschema
          jq
          nixfmt-rfc-style
        ];
      };
    };
}
