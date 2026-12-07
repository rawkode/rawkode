{ inputs, ... }:
let
  mkApp = import ../../../lib/mkApp.nix;

  noctaliaCache = {
    extra-substituters = [ "https://noctalia.cachix.org" ];
    extra-trusted-public-keys = [
      "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
    ];
  };
in
mkApp {
  name = "noctalia";

  linux.system = _: {
    nix.settings = noctaliaCache;
  };

  linux.home =
    { lib, pkgs, ... }:
    {
      imports = [ inputs.noctalia.homeModules.default ];

      # Lets the Phone Connect plugin mount and browse the phone's files.
      home.packages = [ pkgs.sshfs ];

      # No systemd unit: Umbriel autostarts the shell. Stylix's noctalia target
      # supplies the palette, font and wallpaper.
      programs.noctalia = {
        enable = true;

        # Every gap, padding, margin and radius is a power of two, matching the
        # compositor's 16px layout gap.
        settings = {
          bar.default = {
            # Full width and docked; the 16px padding lines the widgets up with
            # the window edges below.
            margin_ends = 0;
            margin_edge = 0;
            thickness = 32;
            padding = 16;
            # Also the gap between tray icons, which has no setting of its own.
            widget_spacing = 16;
            capsule_padding = 8;
            radius = 16;
            background_opacity = 0.96;
            # Stays on the Top layer, and moves to Overlay while a panel
            # attached to the bar is open so the panel is never covered.
            layer = "auto";

            start = [
              "workspaces"
              "umbriel_layout"
            ];
            center = [ "active_window" ];
            # Everything else, including session controls, is reached through
            # the control center, which a right click on the clock opens.
            # Clipboard history opens with Mod+V (rockhopper) instead of a bar button.
            end = [
              "tray"
              "volume"
              "network"
              # Shows only where UPower reports a battery, so desktops are unaffected.
              "battery"
              "notifications"
              # The next meeting today; a single glyph once nothing is left.
              "antarctical"
              "clock"
            ];
          };

          # Plugins are fetched from Noctalia's official and community git
          # sources at runtime; only the enabled list is declared here.
          plugins.enabled = [
            # Needs KDE Connect itself, which desktop-common installs.
            "icefish/phone-connect"
            "noctalia/umbriel-companion"
            # Not fetched: the Antarctical module links it into the local plugin directory.
            "korora-tech/antarctical"
          ];

          # Antarctical owns the Google sign-in and mirrors its calendars into this
          # directory, which fills the control center's Calendar tab.
          calendar = {
            enabled = true;
            account.antarctical = {
              type = "vdir";
              name = "Antarctical";
              path = "~/.local/share/antarctical/calendars";
            };
            # Antarctical sends the reminders.
            reminders.enabled = false;
          };

          widget = {
            # A named instance, because a raw plugin widget id in a bar list
            # cannot carry settings.
            antarctical.type = "korora-tech/antarctical:bar";
            active_window = {
              display = "icon_only";
              icon_size = 24;
            };
            # Shows the focused workspace's layout; a click opens the layout
            # panel and a scroll cycles layouts.
            umbriel_layout.type = "noctalia/umbriel-companion:bar";
            # Tray icons collapse behind a single glyph until it is clicked.
            tray = {
              drawer = true;
              capsule_padding = 8;
              scale = 1.0;
            };
            # Left click keeps the default calendar panel.
            clock.actions.right = "panel-toggle control-center";
            # Glyph only; hovering reveals the SSID, volume level or charge.
            network.peek = true;
            volume.peek = true;
            battery.peek = true;
          };

          # The control center opens under the clock at the bar's right end.
          shell.panel = {
            control_center_position = "top_right";
            open_near_click_control_center = true;
          };

          shell.launcher = {
            compact = true;
            show_navigation_labels = false;
            show_session_button = false;
            show_settings_button = false;
            # Single-letter triggers, typed after the "/" provider prefix.
            providers = {
              emoji.prefix = "e";
              session.prefix = "s";
              windows.prefix = "w";
            };
          };

          # Idle behaviours run in Noctalia's idle manager. Power-source specific
          # timeouts are not supported, so AC and battery share these values.
          idle.behavior = {
            lock = {
              timeout = 600;
              action = "lock";
            };
            screen-off = {
              timeout = lib.mkDefault 1800;
              action = "screen_off";
            };
          };

          shell.window_switcher = {
            style = "grid";
            mru = true;
          };

          lockscreen = {
            # Notifications stay quiet while locked; the previous state returns
            # on unlock.
            dnd = true;
            tint_color = "surface";
          };

          notification.newest_on_edge = true;

          # Follows the location schedule for day and night brightness.
          brightness.enable_scheduled_brightness = true;

          # Warms the display between sunset and sunrise at the current location.
          nightlight.enabled = true;
          # Resolves coordinates from the public IP, so the sunset schedule
          # follows the laptop when travelling.
          location.auto_locate = true;

          control_center.width = 1080;
          dock.item_spacing = 8;
          notification.offset_x = 16;
          osd.offset_x = 16;
        };
      };
    };
}
