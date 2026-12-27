_:
let
  mkApp = import ../../../lib/mkApp.nix;
in
mkApp {
  name = "wayland";

  linux.system = _: {
    environment.sessionVariables = {
      ACCESSIBILITY_ENABLED = "1";
      NIXOS_OZONE_WL = "1";
      QT_ACCESSIBILITY = "1";
      QT_QPA_PLATFORM = "wayland;xcb";
    };
  };

  linux.home =
    { pkgs, ... }:
    {
      home.sessionVariables = {
        ELECTRON_OZONE_PLATFORM_HINT = "auto";
      };

      home.packages = with pkgs; [
        wl-clipboard
      ];
    };
}
