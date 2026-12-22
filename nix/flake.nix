{
  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.home-manager.flakeModules.home-manager
        inputs.treefmt-nix.flakeModule
        (inputs.import-tree ./modules)
      ];
    };

  inputs = {
    # Inputs consumed for their packages keep their own nixpkgs so store paths
    # match the caches their maintainers push to; a follows would rebuild them
    # locally against this nixpkgs. Follows are only used for inputs consumed
    # as modules or libraries, which evaluate against this flake's pkgs anyway.
    # Primary channel for the whole system.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # Older channels kept only so individual packages can be pinned off
    # unstable: nixpkgs-stable (25.11) -> Darwin bat-extras/FZF/Nushell and
    # CoreWeave's teleport_17 client; nixpkgs-teleport -> modules/apps/teleport
    # (unstable's teleport_18 fails to link its RDP client). Drop a pin once the
    # package works on unstable again.
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-25.11";
    nixpkgs-teleport.url = "github:NixOS/nixpkgs/e39ece893d8549175630848b279b29c9d75947aa";

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    import-tree.url = "github:vic/import-tree";

    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Keep the Korora Tech package pins so their matching builds can come from its cache.
    antarctical.url = "github:korora-tech/antarctical";
    chinstrap.url = "github:korora-tech/chinstrap";
    eloquawk.url = "github:korora-tech/eloquawk";
    flipper.url = "github:korora-tech/flipper";
    rockhopper.url = "github:korora-tech/rockhopper";
    dern.url = "github:rawkode-academy/rawkode-academy?dir=projects/dern";
    coreweave = {
      url = "github:coreweave/coreweave.nix";
      inputs.nixpkgs.follows = "nixpkgs-stable";
      inputs.home-manager.follows = "home-manager";
      inputs.nix-darwin.follows = "nix-darwin";
      inputs.treefmt-nix.follows = "treefmt-nix";
    };
    cuenv.url = "github:cuenv/cuenv";
    dagger.url = "github:dagger/nix";
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    datumctl.url = "github:datum-cloud/datumctl/v0.18.2";
    kree.url = "path:../apps/kree";
    multipass.url = "path:../apps/multipass";
    flatpaks.url = "github:gmodena/nix-flatpak";

    # Lanzaboote keeps its own nixpkgs so lzbt and the stub come from
    # nix-community.cachix.org instead of compiling locally.
    lanzaboote.url = "github:nix-community/lanzaboote";
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # The cachix branches track the newest commit with prebuilt binaries.
    luciole.url = "github:noctalia-dev/luciole/cachix";
    noctalia.url = "github:noctalia-dev/noctalia/cachix";
    noctalia-greeter.url = "github:noctalia-dev/noctalia-greeter";
    umbriel.url = "github:noctalia-dev/umbriel/cachix";
    llm-agents.url = "github:numtide/llm-agents.nix";
    # Hermes keeps its own nixpkgs: its uv2nix Python set is locked against it.
    # Pin a release tag; modules/apps/ai passes the matching version to the
    # package, which otherwise reports 0.0.0 and fails plugins' requires_hermes.
    hermes-agent = {
      url = "github:NousResearch/hermes-agent/v1.0.6";
      inputs.home-manager.follows = "home-manager";
    };
    hermes-official-plugins = {
      url = "github:NousResearch/hermes-official-plugins";
      flake = false;
    };
    hermes-cua-spaces = {
      url = "github:trycua/hermes-cua-spaces";
      flake = false;
    };
    # OpenClaw's own packaging. Its package keeps the flake's nixpkgs so the
    # gateway build matches what nix-openclaw tests.
    nix-openclaw = {
      url = "github:openclaw/nix-openclaw";
      inputs.home-manager.follows = "home-manager";
    };
    obsidian-skills = {
      url = "github:obsidianmd/obsidian-skills";
      flake = false;
    };
    security-audit-skill = {
      url = "github:cloudflare/security-audit-skill";
      flake = false;
    };
    nur = {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };
    stylix = {
      url = "github:danth/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
      inputs.nur.follows = "nur";
      inputs.systems.follows = "systems";
    };
    # The stable branch only advances to commits sonora.cachix.org already
    # holds, and Sonora keeps its own nixpkgs pin so the output paths match.
    sonora.url = "github:sonorahq/sonora/stable";
    systems = {
      url = "github:nix-systems/default";
    };
    firefox-nightly.url = "github:nix-community/flake-firefox-nightly";
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Waddle tracks main and keeps its own nixpkgs so store paths match
    # waddle-social.cachix.org once CI has pushed that commit.
    waddle.url = "github:waddle-social/waddle/main";
  };
}
