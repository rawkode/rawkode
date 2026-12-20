_:
let
  mkApp = import ../../../lib/mkApp.nix;
in
mkApp {
  name = "dern";

  # The CLI, dern-agent as a user service, and the browser extension's
  # Native Messaging host, from Dern's own Home Manager module.
  common.home =
    { inputs, ... }:
    {
      imports = [ inputs.dern.homeModules.default ];

      programs.dern = {
        enable = true;
        browserExtension = {
          enable = true;
          browsers = [
            "vivaldi-snapshot"
            "firefox"
          ];
        };
      };
    };

  linux.home = _: {
    programs.dern.desktop.enable = true;
  };
}
