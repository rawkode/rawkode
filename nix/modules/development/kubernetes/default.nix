_:
let
  mkApp = import ../../../lib/mkApp.nix;
in
mkApp {
  name = "kubernetes";

  common.home =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      kubectlKrew = pkgs.symlinkJoin {
        name = "kubectl-krew";
        paths = [ pkgs.krew ];
        postBuild = ''
          ln -s $out/bin/krew $out/bin/kubectl-krew
        '';
      };
    in
    {
      home.packages = with pkgs; [
        kind
        # Provides `kubectl oidc-login`, which OIDC kubeconfigs call to sign in.
        kubelogin-oidc
        kubectl
        kubectlKrew
        kubernetes-helm
        kubectx
        stern
        kubecolor
        kustomize
        talosctl
      ];

      home.sessionPath = [
        "${config.home.homeDirectory}/.krew/bin"
      ];

      programs.bash.shellAliases = lib.mkIf config.programs.bash.enable {
        k = "kubectl";
        kctx = "kubectx";
        kns = "kubens";
      };

      programs.fish.interactiveShellInit = lib.mkIf config.programs.fish.enable ''
        set -q KREW_ROOT; or set -gx KREW_ROOT $HOME/.krew
        fish_add_path $KREW_ROOT/bin
      '';

      programs.fish.shellAbbrs = lib.mkIf config.programs.fish.enable {
        k = {
          expansion = "kubectl ";
          position = "command";
        };

        kcx = {
          expansion = "kubectx ";
          position = "command";
        };

        kns = {
          expansion = "kubectl config set-context --current --namespace=%";
          position = "command";
          setCursor = true;
        };
      };

      programs.nushell.settings.abbreviations =
        lib.mkIf
          (
            config.programs.nushell.enable
            && lib.versionAtLeast config.programs.nushell.package.version "0.113.0"
          )
          {
            k = "kubectl";
            kcx = "kubectx";
            kns = "kubectl config set-context --current --namespace";
          };
    };
}
