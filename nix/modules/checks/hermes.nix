{ inputs, lib, ... }:
{
  perSystem =
    { pkgs, ... }:
    let
      flakeLock = builtins.fromJSON (builtins.readFile ../../flake.lock);
      hermesRef = flakeLock.nodes.hermes-agent.original.ref or "";
      hermesRefMatch = builtins.match "^v([0-9]+\\.[0-9]+\\.[0-9]+([-.][0-9A-Za-z.]+)?)$" hermesRef;
      expectedVersion =
        if hermesRefMatch != null then
          builtins.head hermesRefMatch
        else
          throw "flake.lock hermes-agent input must pin a v<semver> release tag (got '${hermesRef}')";

      # _hermes.nix only targets Linux (cua wheels are Linux-only).
      targetPkgs =
        if pkgs.stdenv.hostPlatform.isLinux then pkgs else inputs.nixpkgs.legacyPackages.x86_64-linux;
      hermes = import ../apps/ai/_hermes.nix {
        inherit inputs lib;
        pkgs = targetPkgs;
      };

      contract =
        assert lib.assertMsg (
          hermes.version == expectedVersion
        ) "Hermes module version (${hermes.version}) must match flake.lock ref (${hermesRef})";
        assert lib.assertMsg (
          hermes.package.version == expectedVersion
        ) "Hermes package version (${hermes.package.version}) must match flake.lock ref (${hermesRef})";
        assert lib.assertMsg (
          hermes.package.version != "0.0.0"
        ) "Hermes package version must not fall back to 0.0.0";
        true;
    in
    {
      checks.hermes-pin = pkgs.runCommand "rawkos-hermes-pin" { inherit contract; } ''
        touch "$out"
      '';
    };
}
