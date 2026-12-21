_:
let
  mkApp = import ../../../lib/mkApp.nix;
in
mkApp {
  name = "scaleway";

  common.home =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        scaleway-cli
      ];
    };
}
