_: {
  flake.nixosModules.host-metadata =
    {
      config,
      inputs,
      lib,
      machine,
      pkgs,
      ...
    }:
    let
      capabilityResolver = import ../../../lib/capabilityResolver.nix { inherit inputs; };
      manifest = inputs.self.machineManifests.${machine};
      capabilities = capabilityResolver.resolveMachineCapabilityNames { inherit machine; };
      traits = manifest.traits or [ ];
      hasDesktop = builtins.elem "desktop" capabilities;
      hasDevelopment = builtins.elem "development" capabilities;
      hasUmbriel = config.programs.umbriel.enable or false;

      gpuEnabled = config.hardware.graphics.enable or false;
      videoDrivers = if gpuEnabled then config.services.xserver.videoDrivers else [ ];
      rocmOpencl = config.hardware.amdgpu.opencl.enable or false;
      hasRocmHip = lib.any (
        rule: lib.hasInfix "/opt/rocm/hip" (builtins.unsafeDiscardStringContext rule)
      ) (config.systemd.tmpfiles.rules or [ ]);
      isAmdGpu =
        gpuEnabled
        && (
          builtins.elem "amdgpu" videoDrivers
          || (config.hardware.amdgpu.initrd.enable or false)
          || rocmOpencl
          || lib.any (trait: lib.hasInfix "amd" trait) traits
        );

      hostMetadata = {
        schemaVersion = 1;
        os = "rawkOS";
        hostname = config.networking.hostName;
        inherit (manifest) platform system primaryUser;
        inherit capabilities traits;
        compositor = if hasUmbriel then "umbriel" else null;
        shell = if hasDesktop then "noctalia" else null;
        launcher = if hasDesktop then "rockhopper" else null;
        gpu = {
          enabled = gpuEnabled;
          vendor = if isAmdGpu then "amd" else null;
          drivers = videoDrivers;
          rocm = {
            enabled = rocmOpencl || hasRocmHip;
            opencl = rocmOpencl;
            hipPath = if hasRocmHip then "/opt/rocm/hip" else null;
          };
        };
        tools = {
          crashes = "coredumpctl";
          logs = "journalctl";
          services = "systemctl";
        }
        // lib.optionalAttrs hasDevelopment {
          tasks = "cuenv";
          rebuild = "nh";
        }
        // lib.optionalAttrs hasDesktop {
          shell = "noctalia msg";
          launcher = "rockhopper";
        }
        // lib.optionalAttrs hasUmbriel {
          compositor = "umbriel";
        }
        // lib.optionalAttrs (hasDesktop && hasDevelopment) {
          desktopAutomation = "computer-use-linux";
        };
      };
    in
    {
      options.rawkOS.hostMetadata = lib.mkOption {
        type = lib.types.attrs;
        default = hostMetadata;
        readOnly = true;
        description = "Structured host metadata emitted to /etc/rawkos/host.json.";
      };

      config = {
        environment.etc."rawkos/host.json".source =
          (pkgs.formats.json { }).generate "rawkos-host.json"
            config.rawkOS.hostMetadata;
      };
    };
}
