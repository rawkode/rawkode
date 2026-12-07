{ inputs, ... }:
{
  flake.nixosModules.lanzaboote =
    { lib, pkgs, ... }:
    {
      imports = [ inputs.lanzaboote.nixosModules.lanzaboote ];

      nix.settings = {
        extra-substituters = [ "https://nix-community.cachix.org" ];
        extra-trusted-public-keys = [
          "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
        ];
      };
      environment.systemPackages = with pkgs; [
        sbctl
        tpm2-tss
      ];

      boot = {
        # Lanzaboote currently replaces the systemd-boot module.
        # This setting is usually set to true in configuration.nix
        # generated at installation time. So we force it to false
        # for now.
        loader = {
          systemd-boot.enable = lib.mkForce false;
          efi.canTouchEfiVariables = lib.mkDefault true;
        };

        lanzaboote = {
          enable = true;
          pkiBundle = "/var/lib/sbctl";
          # Each distinct kernel+initrd pair takes ~85M of the 511M ESP.
          configurationLimit = 3;

          # Enrollment only succeeds while the firmware is in setup mode, which
          # requires clearing the Secure Boot keys in the firmware menu. On the
          # next boot systemd-boot enrolls the keys from pkiBundle; enforcement
          # is then switched on in the firmware.
          autoEnrollKeys = {
            enable = true;
            # Option ROMs and fwupd capsules are signed by Microsoft; without
            # these keys the firmware can refuse to boot or update.
            includeMicrosoftKeys = true;
            # The preparation service starts during activation, so rebooting on
            # success would restart the machine in the middle of a switch.
            autoReboot = false;
          };
        };
      };
    };
}
