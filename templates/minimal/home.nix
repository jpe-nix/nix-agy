_: {
  home = {
    username = "you";
    homeDirectory = "/home/you";
    stateVersion = "26.05";
  };

  programs.antigravity-cli = {
    enable = true;
    # Auto Mode (agentMode = "auto") is already the default; everything
    # else stays at upstream defaults until you set it.
    settings.verbosity = "low";
  };
}
