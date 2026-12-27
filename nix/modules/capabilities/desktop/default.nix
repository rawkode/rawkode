{ inputs, ... }:
let
  mkCapability = import ../../../lib/mkCapability.nix;
in
mkCapability {
  name = "desktop";

  home =
    {
      isDarwin,
      lib,
      ...
    }:
    {
      imports =
        with inputs.self;
        [
          appBundles.ai-desktop.home
          appBundles.handy.home
          appBundles.onepassword.home
          appBundles.zed.home
        ]
        ++ lib.optionals (!isDarwin) [
          inputs.flatpaks.homeManagerModules.nix-flatpak

          appBundles.antarctical.home
          appBundles.chinstrap.home
          appBundles.eloquawk.home
          appBundles.espanso.home
          appBundles.firefox-nightly.home
          appBundles.flipper.home
          appBundles.github-copilot-app.home
          appBundles.rockhopper.home
          appBundles.sonora.home

          homeModules.dconf-editor
          homeModules.flatpak
          homeModules.desktop-defaults
          homeModules.noctalia
          homeModules.rquickshare
          homeModules.umbriel
          homeModules.wayland
        ];
    };

  nixos = [
    inputs.flatpaks.nixosModules.nix-flatpak
    inputs.self.nixosModules.audio
    inputs.self.nixosModules.bluetooth
    inputs.self.nixosModules.desktop-common
    inputs.self.nixosModules.espanso
    inputs.self.nixosModules.firefox-nightly
    inputs.self.nixosModules.greetd
    inputs.self.nixosModules.flatpak
    inputs.self.nixosModules.fonts
    inputs.self.nixosModules.desktop-defaults
    inputs.self.nixosModules.location
    inputs.self.nixosModules.noctalia
    inputs.self.nixosModules.onepassword
    inputs.self.nixosModules.plymouth
    inputs.self.nixosModules.polkit
    inputs.self.nixosModules.portals
    inputs.self.nixosModules.rquickshare
    inputs.self.nixosModules.umbriel
    inputs.self.nixosModules.vivaldi-snapshot
    inputs.self.nixosModules.wayland
    (_: {
      services.printing.enable = true;
    })
  ];

  darwin = with inputs.self; [
    appBundles.firefox-nightly.darwin
    appBundles.handy.darwin
    appBundles.onepassword.darwin
    appBundles.vivaldi-snapshot.darwin
    appBundles.zed.darwin

    darwinModules.apps
    darwinModules.kree
  ];
}
