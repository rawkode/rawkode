_:
let
  mkApp = import ../../../lib/mkApp.nix;
in
mkApp {
  name = "slack";

  linux.home =
    { lib, pkgs, ... }:
    let
      hasSlack = lib.meta.availableOn pkgs.stdenv.hostPlatform pkgs.slack;
    in
    lib.mkIf hasSlack {
      home.packages = [ pkgs.slack ];

      xdg = {
        enable = true;
        mime.enable = true;
        mimeApps = {
          enable = true;
          associations.added = {
            "x-scheme-handler/slack" = [ "slack.desktop" ];
          };
        };
      };
    };

  darwin.system =
    { lib, ... }:
    {
      homebrew = {
        enable = lib.mkDefault true;
        casks = [ "slack" ];
      };
    };
}
