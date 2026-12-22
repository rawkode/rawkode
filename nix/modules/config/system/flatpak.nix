_:
let
  mkApp = import ../../../lib/mkApp.nix;
in
mkApp {
  name = "flatpak";

  linux.system = _: {
    services.flatpak = {
      enable = true;
      update.auto = {
        enable = true;
        onCalendar = "weekly";
      };
      packages = [ ];
    };
  };

  linux.home = _: {
    services.flatpak = {
      enable = true;

      remotes = [
        {
          name = "flathub";
          location = "https://dl.flathub.org/repo/flathub.flatpakrepo";
        }
      ];

      packages = [ ];
    };
  };
}
