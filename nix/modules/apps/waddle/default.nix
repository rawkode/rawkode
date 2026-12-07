{ inputs, ... }:
let
  mkApp = import ../../../lib/mkApp.nix;
in
mkApp {
  name = "waddle";

  linux.home =
    { pkgs, ... }:
    {
      nix.settings = {
        extra-substituters = [ "https://waddle-social.cachix.org" ];
        extra-trusted-public-keys = [
          "waddle-social.cachix.org-1:IN1tU9Pt7QTzvKDfl6Rretgo0rCFC1b/2rSO9JRM9qA="
        ];
      };

      home.packages = [ inputs.waddle.packages.${pkgs.stdenv.hostPlatform.system}.linux ];
    };
}
