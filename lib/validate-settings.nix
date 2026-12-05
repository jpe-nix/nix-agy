{
  pkgs,
  schemaFile ? ../schemas/settings.json,
  forbiddenModelNames ? (import ./settings-policy.nix).forbiddenModelNames,
  validateSchema ? true,
}:
pkgs.writeShellApplication {
  name = "validate-antigravity-settings";
  runtimeInputs = [
    pkgs.check-jsonschema
    pkgs.jq
  ];
  text = ''
    export SCHEMA_FILE="${schemaFile}"
    export FORBIDDEN_MODEL_NAMES='${builtins.toJSON forbiddenModelNames}'
    export VALIDATE_SCHEMA="${if validateSchema then "1" else "0"}"
    ${builtins.readFile ../scripts/validate-settings.sh}
  '';
}
