# merge-json-settings.sh regression fixtures. Each subdirectory under
# ./tests/merge-json-settings is one scenario: an existing-settings.json
# (runtime state before merge), a nix-settings.json (this activation's
# rendered settings), and the expected-settings.json the merge must
# produce. A scenario that also exercises the deprecated-key strip adds an
# empty `run-strip` marker file. Adding a scenario is adding a directory —
# no Nix changes needed.
{ pkgs, lib }:
let
  testsDir = ./tests/merge-json-settings;
  scenarios = builtins.attrNames (builtins.readDir testsDir);
in
lib.listToAttrs (
  map (scenarioName: {
    name = "merge-json-settings-${scenarioName}";
    value =
      let
        fixture = testsDir + "/${scenarioName}";
      in
      pkgs.runCommand "agy-merge-json-settings-${scenarioName}"
        {
          nativeBuildInputs = [
            pkgs.jq
            pkgs.coreutils
          ];
        }
        ''
          set -euo pipefail
          cp ${fixture}/existing-settings.json target.json
          bash ${../../modules/scripts/merge-json-settings.sh} ${fixture}/nix-settings.json target.json
          if [ -e ${fixture}/run-strip ]; then
            bash ${../../modules/scripts/strip-deprecated-keys.sh} target.json
          fi
          # The merge must always leave a 0600 settings file behind.
          test "$(stat -c %a target.json)" = 600
          jq -S . target.json > actual.json
          jq -S . ${fixture}/expected-settings.json > expected.json
          diff -u expected.json actual.json
          echo ok > $out
        '';
  }) scenarios
)
