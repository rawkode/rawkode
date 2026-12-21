_:
let
  mkApp = import ../../../lib/mkApp.nix;
in
mkApp {
  name = "espanso";

  linux = {
    home =
      { pkgs, ... }:
      let
        yaml = pkgs.formats.yaml { };

        # `word` requires a separator on both sides, so "for-all" and "r.add"
        # are left alone.
        expand = trigger: replace: {
          inherit trigger replace;
          word = true;
        };
      in
      {
        xdg.configFile."espanso/config/default.yml".source = yaml.generate "espanso-config.yml" {
          # Espanso reads raw key codes on Wayland and cannot ask the compositor
          # for the layout.
          keyboard_layout.layout = "us";

          # The default, Alt+Space, would intercept application shortcuts.
          search_shortcut = "off";

          # Espanso's defaults plus "/" and "@", so triggers also expand inside
          # URLs and email addresses. Setting this replaces the default list.
          word_separators = [
            " "
            ","
            ";"
            ":"
            "."
            "?"
            "!"
            "("
            ")"
            "{"
            "}"
            "["
            "]"
            "<"
            ">"
            "'"
            "\""
            "\r"
            "\t"
            "\n"
            "/"
            "@"
          ];
        };

        xdg.configFile."espanso/match/base.yml".source = yaml.generate "espanso-matches.yml" {
          matches = [
            (expand "r-a" "rawkode-academy")
            (expand "r.a" "rawkode.academy")
          ];
        };
      };

    # The NixOS module, unlike Home Manager's, installs the capability wrapper
    # Espanso needs to read and emit input events on Wayland.
    system =
      { pkgs, ... }:
      {
        services.espanso = {
          enable = true;
          package = pkgs.espanso-wayland;
        };
      };
  };
}
