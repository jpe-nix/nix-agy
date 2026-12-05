# pkgs-free policy constants for Antigravity CLI (agy) settings validation.
#
# Deployment-specific rules stay OUT of this repo: consumers pass their own
# name lists to lib.validateSettings; the default here is empty.
{
  forbiddenModelNames ? [ ],
}:
{
  # The settings schema agy itself publishes. settings.json carries this as
  # its `$schema` value; lib.validateSettings' vendored copy lives at
  # schemas/settings.json so validation works offline.
  schemaUrl = "https://antigravity.google/schemas/v1/settings.json";

  # agy validates `model` against its own registry at load time; a rejected
  # name causes the ENTIRE settings file to be discarded, not just the model
  # key — every other configured value silently stops applying. Names listed
  # here are hard-rejected by lib.validateSettings regardless of whether the
  # schema accepts them.
  inherit forbiddenModelNames;
}
