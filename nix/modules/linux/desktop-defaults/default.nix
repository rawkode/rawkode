{ inputs, ... }:
let
  mkApp = import ../../../lib/mkApp.nix;
in
mkApp {
  name = "desktop-defaults";

  # Desktop services for accessibility, network mounts, trash and removable drives.
  linux.system = _: {
    services.gnome.at-spi2-core.enable = true;
    services.gvfs.enable = true;
    services.udisks2.enable = true;
  };

  linux.home =
    {
      lib,
      pkgs,
      ...
    }:
    let
      file-chooser = {
        date-format = "regular";
        location-mode = "path-bar";
        show-hidden = false;
        show-size-column = true;
        show-type-column = true;
        sidebar-width = 512;
        sort-column = "name";
        sort-directories-first = true;
        sort-order = "ascending";
        type-format = "category";
        view-type = "list";
      };
    in
    {
      home.sessionVariables.TERMINAL = "cuetty";

      gtk = {
        enable = true;

        gtk3.extraConfig = {
          gtk-decoration-layout = "menu:";
          gtk-xft-antialias = 1;
          gtk-xft-hinting = 1;
          gtk-xft-hintstyle = "hintfull";
          gtk-xft-rgba = "rgb";
          gtk-recent-files-enabled = false;
        };
      };

      # GTK/libadwaita apps and xdg-desktop-portal-gtk still read these keys
      # outside GNOME Shell.
      dconf.settings = {
        "org/gnome/desktop/interface" = {
          accent-color = "teal";
          enable-animations = true;
          font-hinting = lib.gvariant.mkString "slight";
          font-antialiasing = lib.gvariant.mkString "rgba";
          toolkit-accessibility = true;
        };

        "org/gnome/desktop/privacy" = {
          report-technical-problems = false;
        };

        "org/gnome/desktop/wm/preferences" = {
          button-layout = ":close";
        };

        "org/gtk/gtk4/settings/file-chooser" = file-chooser;
        "org/gtk/settings/file-chooser" = file-chooser;
      };

      # Enable AT-SPI2 on the session bus outside GNOME Shell so accessibility
      # clients can inspect windows immediately after login.
      systemd.user.services.at-spi2-enable = {
        Unit = {
          Description = "Enable AT-SPI2 accessibility bus for graphical session";
          PartOf = [ "graphical-session.target" ];
          After = [
            "graphical-session.target"
            "dbus.socket"
            "at-spi-dbus-bus.service"
          ];
          Wants = [ "at-spi-dbus-bus.service" ];
        };
        Service = {
          Type = "oneshot";
          RemainAfterExit = true;
          TimeoutStartSec = "10s";
          # Bound busctl below TimeoutStartSec and prefix with '-' so a transient bus
          # stall or error exits cleanly without marking the unit failed or degrading
          # graphical-session.target.
          ExecStart = "-${lib.getExe' pkgs.coreutils "timeout"} 5s ${lib.getExe' pkgs.systemd "busctl"} --user set-property org.a11y.Bus /org/a11y/bus org.a11y.Status IsEnabled b true";
        };
        Install.WantedBy = [ "graphical-session.target" ];
      };

      home.packages = [
        inputs.luciole.packages.${pkgs.stdenv.hostPlatform.system}.default
        pkgs.decibels
        pkgs.loupe
        pkgs.papers
      ];

      # Explicit defaults so the session doesn't fall back to whichever app sorts first.
      xdg.mimeApps = {
        enable = true;
        defaultApplications =
          let
            forTypes = app: types: lib.genAttrs types (_: [ app ]);
          in
          forTypes "dev.noctalia.luciole.desktop" [ "inode/directory" ]
          // forTypes "org.gnome.Papers.desktop" [ "application/pdf" ]
          // forTypes "org.gnome.Loupe.desktop" [
            "image/avif"
            "image/bmp"
            "image/gif"
            "image/heic"
            "image/jpeg"
            "image/png"
            "image/svg+xml"
            "image/tiff"
            "image/webp"
          ]
          // forTypes "org.gnome.Decibels.desktop" [
            "audio/aac"
            "audio/flac"
            "audio/mp4"
            "audio/mpeg"
            "audio/ogg"
            "audio/wav"
            "audio/x-wav"
          ];
      };
    };
}
