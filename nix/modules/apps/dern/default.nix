_:
let
  mkApp = import ../../../lib/mkApp.nix;
in
mkApp {
  name = "dern";

  common.home =
    { inputs, pkgs, ... }:
    {
      home.packages = [
        inputs.dern.packages.${pkgs.stdenv.hostPlatform.system}.dern
      ];
    };
}
