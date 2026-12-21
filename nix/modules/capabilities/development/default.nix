{ inputs, ... }:
let
  mkCapability = import ../../../lib/mkCapability.nix;
in
mkCapability {
  name = "development";

  home = with inputs.self.appBundles; [
    ai.home
    visual-studio-code.home

    bun.home
    cloudflare.home
    comma.home
    cuenv.home
    cue.home
    ({ pkgs, ... }: {
      home.packages = [ inputs.dagger.packages.${pkgs.stdenv.hostPlatform.system}.dagger ];
    })
    datumctl.home
    deno.home
    dern.home
    devenv.home
    direnv.home
    go.home
    infisical.home
    just.home
    kubernetes.home
    nh.home
    nix-dev.home
    python.home
    rust.home
    scaleway.home
    swamp.home
  ];

  nixos =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.rawkOS.development;
    in
    {
      options.rawkOS.development.guiTools.enable = lib.mkEnableOption "GUI development tools" // {
        default = true;
      };

      imports = [
        inputs.self.appBundles.ai.nixos
        inputs.self.appBundles.cuenv.nixos
        inputs.self.appBundles.devenv.nixos
        inputs.self.nixosModules.android
        inputs.self.nixosModules.containers
        inputs.self.nixosModules.documentation
      ];

      config = {
        environment.systemPackages =
          with pkgs;
          [
            cmake
            gcc
            gdb
            gh
            gnumake
            ltrace
            neovim
            nmap
            nodejs
            pkg-config
            podman-compose
            strace
            tcpdump
          ]
          ++ lib.optionals cfg.guiTools.enable [
            pkgs.wireshark
          ];

        boot.kernel.sysctl = {
          "fs.inotify.max_user_watches" = 524288;
          "fs.inotify.max_user_instances" = 1024;
        };
      };
    };

  darwin = with inputs.self.appBundles; [
    ai.darwin
    visual-studio-code.darwin

    bun.darwin
    cuenv.darwin
    datumctl.darwin
    devenv.darwin
    ({ lib, ... }: {
      homebrew = {
        enable = lib.mkDefault true;
        casks = [ "docker-desktop" ];
      };
    })
  ];
}
