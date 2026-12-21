# OpenClaw through nix-openclaw's Home Manager module. Kept out of import-tree
# (leading underscore): ./default.nix imports it for the
# rawkOS.apps.ai.openclaw option.
{
  config,
  lib,
  pkgs,
}:
let
  # The gateway reads OPENCLAW_GATEWAY_TOKEN from this file at startup, so the
  # token never enters the Nix store. Activation creates it once.
  gatewayTokenFile = "${config.xdg.configHome}/openclaw/gateway-token";
in
{
  config = {
    programs.openclaw = {
      enable = true;

      environment.OPENCLAW_GATEWAY_TOKEN = gatewayTokenFile;

      # Model sign-ins (`openclaw models auth login`) live in OpenClaw's state
      # directory, not here; this only picks which signed-in models to use.
      config = {
        gateway = {
          mode = "local";
          bind = "loopback";
        };
        agents.defaults.model = {
          primary = "anthropic/claude-opus-5-5";
          fallbacks = [ "openai-codex/gpt-6.3-astra" ];
        };
      };
    };

    home.activation.openclawGatewayToken = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      if [ ! -s ${lib.escapeShellArg gatewayTokenFile} ]; then
        run mkdir -p ${lib.escapeShellArg (dirOf gatewayTokenFile)}
        run ${lib.getExe pkgs.bash} -c ${lib.escapeShellArg ''
          umask 077
          ${lib.getExe pkgs.openssl} rand -hex 32 > ${lib.escapeShellArg gatewayTokenFile}
        ''}
      fi
    '';
  };
}
