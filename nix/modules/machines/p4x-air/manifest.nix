{
  flake.machineManifests.p4x-air = {
    platform = "darwin";
    system = "aarch64-darwin";
    primaryUser = "rawkode";
    capabilities = [
      "foundation"
      "theming"
      "desktop"
      "productivity"
      "personal"
      "development"
      "vpn"
    ];
    disabledCapabilities = [ ];
    traits = [ ];
    users.rawkode = { };
    modules = [ ];
  };
}
