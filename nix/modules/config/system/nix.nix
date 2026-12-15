let
  baseCacheSettings = {
    extra-substituters = [
      "https://cache.numtide.com"
      "https://korora-tech.cachix.org"
      # Packages built from the rawkode/rawkode monorepo, such as multipass and kree.
      "https://rawkode.cachix.org"
    ];
    extra-trusted-public-keys = [
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
      "korora-tech.cachix.org-1:42bs8TVW3uvxvMnuJtkXP5lkHFK7++Sral9uRDautuA="
      "rawkode.cachix.org-1:nwQjQZTLiuoIg5NGtQpWNleAPdCaI1eteoxhj//Ge0o="
    ];
  };

  daemonSettingNames = [
    "trusted-users"
    "extra-substituters"
    "extra-trusted-public-keys"
    "extra-trusted-substituters"
  ];

  isNonEmpty =
    value:
    if builtins.isList value then
      value != [ ]
    else if builtins.isString value then
      value != ""
    else
      value != null;

  renderSettingValue =
    lib: value:
    if builtins.isList value then
      lib.concatStringsSep " " (map (renderSettingValue lib) (lib.unique value))
    else if builtins.isBool value then
      lib.boolToString value
    else
      toString value;

  renderDaemonSettings =
    lib: settings:
    let
      daemonSettings = lib.filterAttrs (
        name: value: builtins.elem name daemonSettingNames && isNonEmpty value
      ) settings;

      renderSetting = name: value: "${name} = ${renderSettingValue lib value}";
    in
    lib.concatStringsSep "\n" (lib.mapAttrsToList renderSetting daemonSettings);

  # Caches declared by Home Manager modules only reach the user's nix.conf,
  # which does not exist before the first activation. Fold them into the
  # daemon-level settings so the bootstrap covers every cache the host uses.
  withHomeCaches =
    lib: config:
    let
      homeSettings = map (user: user.nix.settings) (
        builtins.attrValues (config.home-manager.users or { })
      );
      collect =
        name:
        lib.unique (
          lib.concatMap (settings: settings.${name} or [ ]) ([ config.nix.settings ] ++ homeSettings)
        );
    in
    config.nix.settings
    // {
      extra-substituters = collect "extra-substituters";
      extra-trusted-public-keys = collect "extra-trusted-public-keys";
    };
in
{
  flake.nixosModules.nix =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.rawkOS.user;
      bootstrapConfigText = renderDaemonSettings lib (withHomeCaches lib config);
    in
    {
      environment.systemPackages = with pkgs; [
        nix-forecast
        nixd
        nixfmt
      ];

      programs.nh = {
        enable = true;
        flake = lib.mkDefault "/home/${cfg.username}/Code/src/github.com/rawkode/rawkode/nix";
        clean.enable = true;
        clean.extraArgs = "--keep-since 30d --keep 3";
      };

      nix = {
        channel.enable = false;
        optimise.automatic = true;
        gc.automatic = false; # Disabled in favor of programs.nh.clean

        settings = lib.recursiveUpdate baseCacheSettings {
          trusted-users = [
            "root"
            cfg.username
          ];
          experimental-features = [
            "nix-command"
            "flakes"
          ];
          min-free = 5 * 1024 * 1024 * 1024;
          max-free = 20 * 1024 * 1024 * 1024;
          warn-dirty = false;
        };

        # Root-run builds (`sudo nixos-rebuild`) read only /etc/nix/nix.conf,
        # so caches declared by Home Manager modules must reach it too. This
        # goes through extraOptions because deriving nix.settings from
        # home-manager.users would make the option depend on itself.
        extraOptions = renderDaemonSettings lib {
          inherit (withHomeCaches lib config) extra-substituters extra-trusted-public-keys;
        };
      };

      environment.etc."rawkos-nix-bootstrap.conf".text = ''
        # Managed by rawkOS bootstrap.

        ${bootstrapConfigText}
      '';
    };

  flake.darwinModules.nix =
    {
      config,
      lib,
      ...
    }:
    let
      cfg = config.rawkOS.user;
      bootstrapConfigText = renderDaemonSettings lib (withHomeCaches lib config);
    in
    {
      nix.settings = lib.recursiveUpdate baseCacheSettings {
        trusted-users = [
          "root"
          cfg.username
        ];
      };

      # Determinate Nix owns /etc/nix/nix.conf and includes nix.custom.conf.
      # Materialize the merged nix.settings there so darwin switches program the
      # daemon-side trust and cache configuration instead of only user nix.conf.
      environment.etc."nix/nix.custom.conf".text = ''
        # Managed by nix-darwin for Determinate Nix.
        # /etc/nix/nix.conf is owned by Determinate and includes this file.

        ${bootstrapConfigText}
      '';

      environment.etc."rawkos-nix-bootstrap.conf".text = ''
        # Managed by rawkOS bootstrap.

        ${bootstrapConfigText}
      '';
    };

  flake.homeModules.nix-home =
    { lib, pkgs, ... }:
    {
      nix = {
        package = lib.mkDefault pkgs.nix;
        settings = lib.recursiveUpdate baseCacheSettings {
          experimental-features = [
            "nix-command"
            "flakes"
          ];
        };
      };

      home.packages = with pkgs; [
        nixd
      ];

      programs.fish.functions = {
        nixpkgs-hash-git = {
          description = "Get a nixpkgs hash for a Git revision";
          argumentNames = [
            "repoUrl"
            "revision"
          ];
          body = ''
            set -l hash (nix run nixpkgs#nix-prefetch-git -- --url "$repoUrl" --quiet --rev "$revision" | jq -r '.sha256')
            nix hash convert "sha256:$hash"
          '';
        };
      };
    };
}
