_:
let
  mkApp = import ../../../lib/mkApp.nix;
in
mkApp {
  name = "ai";

  linux.home =
    {
      config,
      inputs,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.rawkOS.apps.ai;
      system = pkgs.stdenv.hostPlatform.system;
      agentPackages = inputs.llm-agents.packages.${system};
      localPackages = inputs.self.packages.${system};
      hermes = import ./_hermes.nix {
        inherit inputs lib pkgs;
      };
      openclaw = import ./_openclaw.nix {
        inherit
          config
          lib
          pkgs
          ;
      };
    in
    {
      imports = [
        inputs.hermes-agent.homeManagerModules.default
        inputs.nix-openclaw.homeManagerModules.openclaw
      ];

      config = lib.mkMerge [
        (lib.mkIf cfg.hermes.enable hermes.config)
        (lib.mkIf cfg.openclaw.enable openclaw.config)
        (lib.mkIf cfg.cliPackages.enable {
          home.packages = [
            agentPackages.amp
            agentPackages.antigravity-cli
            agentPackages.claude-code
            agentPackages.codex
          ]
          ++ lib.optional (localPackages ? computer-use-linux) localPackages.computer-use-linux;
        })
        (lib.mkIf cfg.bb.enable {
          home.packages = [ agentPackages.bb-app ];

          # bb-app supervises its server and host daemon and restarts either
          # child itself; systemd only keeps the launcher alive. In-app updates
          # are off so the Nix package stays the version that runs.
          systemd.user.services.bb = {
            Unit.Description = "bb agentic IDE server and host daemon";
            Service = {
              ExecStart = lib.concatStringsSep " " (
                [
                  (lib.getExe' agentPackages.bb-app "bb-app")
                  "--no-in-app-updates"
                ]
                ++ lib.optionals (cfg.bb.serverBindHost != null) [
                  "--server-bind-host"
                  cfg.bb.serverBindHost
                ]
              );
              # bb spawns agent CLIs (claude, codex, …), so it needs the user's
              # profile on PATH rather than systemd's minimal default.
              Environment = [
                "PATH=${
                  lib.concatStringsSep ":" [
                    "${config.home.profileDirectory}/bin"
                    "/etc/profiles/per-user/${config.home.username}/bin"
                    "/run/wrappers/bin"
                    "/run/current-system/sw/bin"
                  ]
                }"
              ]
              # bb only answers requests for localhost, IP addresses, and the
              # hostname in BB_APP_URL. A BB_APP_URL in ~/.bb/config.json (set
              # with `bb-app config set`) takes precedence over this.
              ++ lib.optional (cfg.bb.appUrl != null) "BB_APP_URL=${cfg.bb.appUrl}";
              # The launcher documents Ctrl+C as its clean shutdown path.
              KillSignal = "SIGINT";
              Restart = "on-failure";
              RestartSec = 5;
            };
            Install.WantedBy = [ "default.target" ];
          };
        })
      ];
    };

  common.home =
    {
      config,
      inputs,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.rawkOS.apps.ai;
      agentPackages = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
      skillsDir = ./skills;
      localSkills = lib.mapAttrs (name: _type: "${skillsDir}/${name}") (
        lib.filterAttrs (_name: type: type == "directory") (builtins.readDir skillsDir)
      );
      skills = localSkills;
      # Each agent discovers personal skills from its own directory.
      agentSkillDirs = [
        ".codex/skills"
        ".copilot/skills"
      ];
      skillFiles = lib.concatMap (
        name:
        map (dir: {
          name = "${dir}/${name}";
          value = {
            source = skills.${name};
            force = true;
          };
        }) agentSkillDirs
      ) (builtins.attrNames skills);
      # Skills from other repositories, each with the agents that should load it.
      externalSkills = {
        security-audit = {
          source = "${inputs.security-audit-skill}/skills/security-audit";
          dirs = [
            ".claude/skills"
            ".codex/skills"
            # Read by the Antigravity app, CLI (agy) and IDE.
            ".gemini/config/skills"
          ];
        };
      };
      externalSkillFiles = lib.concatLists (
        lib.mapAttrsToList (
          name: skill:
          map (dir: {
            name = "${dir}/${name}";
            value = {
              inherit (skill) source;
              force = true;
            };
          }) skill.dirs
        ) externalSkills
      );
    in
    {
      options.rawkOS.apps.ai.cliPackages.enable = lib.mkEnableOption "AI CLI packages" // {
        default = true;
      };

      options.rawkOS.apps.ai.hermes.enable =
        lib.mkEnableOption "the Hermes agent, its desktop app, and its gateway service";

      options.rawkOS.apps.ai.openclaw.enable =
        lib.mkEnableOption "the OpenClaw agent and its gateway user service";

      options.rawkOS.apps.ai.bb.enable =
        lib.mkEnableOption "the bb agentic IDE and its background user service";

      options.rawkOS.apps.ai.bb.serverBindHost = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "0.0.0.0";
        description = ''
          Address the bb server listens on. Null keeps bb's loopback-only
          default. bb documents non-loopback listeners as security-sensitive,
          so pair this with a firewall rule scoped to a trusted interface.
        '';
      };

      options.rawkOS.apps.ai.bb.appUrl = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "http://bb.example.internal:38886";
        description = ''
          URL people use to open bb. bb uses it for generated links and
          allowed browser origins, and accepts requests for its hostname in
          addition to localhost and IP addresses.
        '';
      };

      config = {
        home.packages = lib.optionals cfg.cliPackages.enable [
          agentPackages.antigravity-hub
          agentPackages.ccusage
        ];

        home.file = builtins.listToAttrs (skillFiles ++ externalSkillFiles) // {
          "AGENTS.md" = {
            source = ./AGENTS.md;
            force = true;
          };
          ".codex/AGENTS.md" = {
            source = ./AGENTS.md;
            force = true;
          };
        };

        programs.fish.shellAliases = lib.optionalAttrs cfg.cliPackages.enable {
          codex = ''codex --approve-for-me --search --config commit_attribution='"This commit was created with the assistance of a LLM."' '';
        };

        programs.nushell.shellAliases = lib.optionalAttrs cfg.cliPackages.enable {
          codex = "codex --approve-for-me";
        };
      };
    };

  # nix-openclaw's Home Manager module resolves pkgs.openclaw, which must be
  # its own package: nixpkgs' openclaw is an older, insecure-marked release.
  # Home Manager shares the system pkgs, so the overlay is applied here.
  linux.system =
    { inputs, ... }:
    {
      nixpkgs.overlays = [ inputs.nix-openclaw.overlays.default ];
    };

  darwin.system =
    { lib, ... }:
    {
      homebrew = {
        enable = lib.mkDefault true;
        taps = [ "ampcode/tap" ];
        brews = [
          {
            name = "ampcode/tap/ampcode";
            conflicts_with = [ "amp" ];
          }
          "gemini-cli"
        ];
        casks = [
          "antigravity-cli"
          "chatgpt"
          "claude-code@latest"
          "codex"
          "openusage"
        ];
      };
    };
}
