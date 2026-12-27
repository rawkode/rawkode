# Hermes Agent through its upstream Home Manager module. Kept out of
# import-tree (leading underscore): ./default.nix imports it for the
# rawkOS.apps.ai.hermes option.
{
  inputs,
  lib,
  pkgs,
}:
let
  system = pkgs.stdenv.hostPlatform.system;

  # The Hermes flake builds against its own nixpkgs, and plugin Python
  # packages must come from the same interpreter and C runtime.
  hermesPkgs = inputs.hermes-agent.inputs.nixpkgs.legacyPackages.${system};

  # The flake reports 0.0.0 unless told otherwise, which fails every plugin's
  # requires_hermes. Derive the version directly from the locked release tag
  # in flake.lock so it cannot drift from the pinned input.
  flakeLock = builtins.fromJSON (builtins.readFile ../../../flake.lock);
  hermesRef = flakeLock.nodes.hermes-agent.original.ref or "";
  hermesRefMatch = builtins.match "^v([0-9]+\\.[0-9]+\\.[0-9]+([-.][0-9A-Za-z.]+)?)$" hermesRef;
  hermesVersion =
    if hermesRefMatch != null then
      builtins.head hermesRefMatch
    else
      throw "flake.lock hermes-agent input must pin a v<semver> release tag (got '${hermesRef}')";
  package = inputs.hermes-agent.packages.${system}.default.override {
    version = hermesVersion;
  };
  pythonPackages = package.python.pkgs;

  # cua-spaces needs the cua SDK, which nixpkgs does not package. Its wheel
  # bundles a native CLI and library that only link the C and GCC runtimes.
  cua = pythonPackages.buildPythonPackage rec {
    pname = "cua";
    version = "0.7.0";
    format = "wheel";
    src =
      hermesPkgs.fetchurl
        {
          x86_64-linux = {
            url = "https://files.pythonhosted.org/packages/fc/e0/c8cbb5aa2a7302bdb0ef1498dd099e8466919cdb65217215336a730c6e5e/cua-${version}-py3-none-manylinux_2_31_x86_64.whl";
            hash = "sha256-7voUbc/LY59mBSuIyjOTpzZzW7F153MDJ+UDmNzc/DY=";
          };
          aarch64-linux = {
            url = "https://files.pythonhosted.org/packages/ee/3a/0cc6d5f0a438edf74bd14e722543a89ba1258ac29042ba682c5ec2f1d65c/cua-${version}-py3-none-manylinux_2_31_aarch64.whl";
            hash = "sha256-dlnYEfrIX0GdQdW2HvVveiaxMeVAyTKiTfd4hOUUTvI=";
          };
        }
        .${system};
    nativeBuildInputs = [ hermesPkgs.autoPatchelfHook ];
    buildInputs = [ hermesPkgs.stdenv.cc.cc.lib ];
    pythonImportsCheck = [ "cua" ];
  };

  # google-meet drives Chromium through Playwright. Hermes' venv already
  # carries typing-extensions, and its build refuses an extra package that
  # duplicates one, so pyee takes the venv's copy instead of its own.
  pyee =
    let
      withoutTypingExtensions = lib.filter (dep: (dep.pname or "") != "typing-extensions");
    in
    pythonPackages.pyee.overridePythonAttrs (old: {
      dependencies = withoutTypingExtensions (old.dependencies or [ ]);
      propagatedBuildInputs = withoutTypingExtensions (old.propagatedBuildInputs or [ ]);
      pythonImportsCheck = [ ];
      dontCheckRuntimeDeps = true;
      doCheck = false;
    });
  playwright = pythonPackages.playwright.overridePythonAttrs (old: {
    dependencies = map (dep: if (dep.pname or "") == "pyee" then pyee else dep) (
      old.dependencies or [ ]
    );
  });

  # Hermes' plugin manager installs nothing into a Nix package, so plugins
  # come from pinned flake inputs. extraPlugins links each one into
  # ~/.hermes/plugins under its derivation name.
  plugin =
    name: src:
    pkgs.runCommand name { } ''
      ln -s ${src} $out
    '';
  officialPlugin = name: plugin name "${inputs.hermes-official-plugins}/${name}";

  # The agent screen runs TigerVNC's Xvnc with a minimal Xfce session, and
  # Hermes only installs those through apt, dnf or pacman. Link just their
  # executables, so the Xfce desktop entries stay out of the app launcher.
  screenTools = pkgs.runCommand "hermes-screen-tools" { } ''
    mkdir -p $out/bin
    for pkg in ${
      lib.concatMapStringsSep " " lib.getBin (
        with pkgs;
        [
          dbus
          gnugrep
          gnused
          setxkbmap
          tigervnc
          xauth
          xdpyinfo
          xfce4-panel
          xfce4-settings
          xfce4-terminal
          xfdesktop
          xfwm4
          xprop
          xset
          xsetroot
        ]
      )
    }; do
      ln -sf "$pkg"/bin/* $out/bin/
    done
  '';

  # Point Playwright at the browsers built for the same release.
  playwrightBrowsers = hermesPkgs.playwright-driver.browsers;
in
{
  inherit package;
  version = hermesVersion;
  config = {
    services.hermes-agent = {
      enable = true;
      inherit package;
      gateway.enable = true;

      extraPackages = [
        pkgs.systemd
        screenTools
      ];

      extraPythonPackages = [
        cua
        playwright
      ];

      extraPlugins = [
        (officialPlugin "advanced-delegation")
        (officialPlugin "google-meet")
        (plugin "cua-spaces" inputs.hermes-cua-spaces)
      ];

      environment.PLAYWRIGHT_BROWSERS_PATH = "${playwrightBrowsers}";

      settings.dashboard.font = "inter";

      settings.delegation = {
        backend = "model_map";
        backends.model_map = {
          default = "standard";
          options = [
            {
              name = "fast";
              description = "Fast, low-cost route for lookups, summaries, formatting, and mechanical edits.";
              provider = "openai-codex";
              model = "gpt-6-luna";
              service_tier = "fast";
            }
            {
              name = "standard";
              description = "Balanced everyday route for well-specified feature slices, bug fixes, and research.";
              provider = "google-ai-ultra";
              model = "gemini-4-hydrogen";
              reasoning_effort = "high";
            }
            {
              name = "coding";
              description = "Strong software-engineering route for multi-file implementation, refactors, and reviews.";
              provider = "anthropic";
              model = "claude-opus-5-5";
              reasoning_effort = "high";
            }
            {
              name = "deep";
              description = "Maximum-reasoning route for hard debugging, architecture, and complex verification.";
              provider = "openai-codex";
              model = "gpt-6.3-astra";
              reasoning_effort = "xhigh";
            }
          ];
        };
      };

      settings.desktop.font_family = "Inter";

      settings.display.message_reactions = true;

      settings.terminal.font_family = "Monaspace Neon";

      settings.moa = {
        enabled = true;
        default_preset = "Frontier";
        degraded_reference_policy = "loud";
        fanout = "user_turn";
        reference_models = [
          {
            provider = "openai-codex";
            model = "gpt-6.3-astra";
            enabled = true;
          }
          {
            provider = "anthropic";
            model = "claude-opus-5-5";
            enabled = true;
          }
        ];
        aggregator = {
          provider = "google-ai-ultra";
          model = "gemini-4-neon";
        };
        presets = {
          default = {
            reference_models = [
              {
                provider = "openai-codex";
                model = "gpt-6.1-sol";
                enabled = true;
              }
              {
                provider = "openai-codex";
                model = "gpt-6-astra";
                enabled = true;
              }
            ];
            degraded_reference_policy = "loud";
            fanout = "user_turn";
            aggregator = {
              provider = "anthropic";
              model = "claude-opus-5-5";
            };
          };
          Frontier = {
            enabled = true;
            reference_models = [
              {
                provider = "openai-codex";
                model = "gpt-6.3-astra";
                enabled = true;
              }
              {
                provider = "anthropic";
                model = "claude-opus-5-5";
                enabled = true;
              }
            ];
            aggregator = {
              provider = "google-ai-ultra";
              model = "gemini-4-neon";
            };
            degraded_reference_policy = "loud";
            fanout = "user_turn";
          };
        };
      };

      settings.mcp_servers.firecrawl = {
        url = "https://mcp.firecrawl.dev/v2/mcp-search";
        auth = "oauth";
      };

      settings.sessions = {
        auto_archive = true;
        auto_archive_days = 7;
      };

      # Deep-merged into config.yaml; settings changed in the app survive,
      # but this list replaces whatever plugins.enabled holds at runtime.
      # google is a model provider and cua-spaces a terminal backend, so
      # both load without an entry; cua-spaces still needs one because it
      # is user-installed.
      settings.plugins.enabled = [
        "advanced-delegation"
        "cua-spaces"
        "google-meet"
        "obsidian"
      ];
    };

    programs.hermes-agent = {
      enable = true;
      desktop.enable = true;
    };

    home.sessionVariables.PLAYWRIGHT_BROWSERS_PATH = "${playwrightBrowsers}";

    # obsidian is a portable Agent Plugin (plugin.json and skills, no
    # plugin.yaml), which extraPlugins refuses, so link it directly.
    home.file.".hermes/plugins/obsidian".source = "${inputs.obsidian-skills}/plugins/obsidian";

    # Hermes stages model-provider plugins by copying them into its runtime
    # directory and renaming the copy into place. A copy of a Nix store path
    # keeps its read-only directories, and renaming a read-only directory
    # fails, so the google provider is installed as a writable copy instead
    # of an extraPlugins link.
    home.activation.hermesGooglePlugin = lib.hm.dag.entryAfter [ "hermesAgentSetup" ] ''
      target="$HOME/.hermes/plugins/google"
      run rm -rf "$target"
      run cp -r --no-preserve=mode,ownership ${inputs.hermes-official-plugins}/google "$target"
    '';

    # Hermes Desktop persists minimize-to-tray outside config.yaml and writes it
    # atomically via rename, so keep it a writable file rather than a store link.
    home.activation.hermesDesktopMinimizeToTray = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run mkdir -p "$HOME/.config/Hermes"
      run install -m 0644 ${pkgs.writeText "minimize-to-tray.json" ''{"enabled":true}''} "$HOME/.config/Hermes/minimize-to-tray.json"
    '';
  };
}
