_:
let
  mkApp = import ../../../lib/mkApp.nix;
in
mkApp {
  name = "ai-desktop";

  common.home =
    {
      inputs,
      pkgs,
      ...
    }:
    let
      llmAgents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
    in
    {
      home.packages = [
        llmAgents.orca
      ];
    };

  linux.home =
    {
      inputs,
      lib,
      pkgs,
      ...
    }:
    let
      llmAgents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};

      # Without an explicit password store, Electron cannot detect GNOME Keyring
      # outside a GNOME session and stores SSH passwords, environment variables
      # and extension secrets unencrypted.
      claude-desktop = pkgs.symlinkJoin {
        name = "claude-desktop";
        paths = [ llmAgents.claude-desktop ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/claude-desktop --add-flags "--password-store=gnome-libsecret"
        '';
        inherit (llmAgents.claude-desktop) meta;
      };
    in
    {
      home.packages = [
        llmAgents.chatgpt
        claude-desktop
      ];

      # The desktop launcher may not inherit NIXOS_OZONE_WL from the session.
      xdg.dataFile."applications/chatgpt.desktop" = {
        source = pkgs.runCommand "chatgpt-wayland.desktop" { } ''
          substitute ${llmAgents.chatgpt}/share/applications/chatgpt.desktop "$out" \
            --replace-fail 'Exec=chatgpt %U' 'Exec=${lib.getExe llmAgents.chatgpt} --ozone-platform=wayland %U'
        '';
      };
    };
}
