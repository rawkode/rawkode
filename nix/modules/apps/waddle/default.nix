{ inputs, ... }:
let
  mkApp = import ../../../lib/mkApp.nix;
in
(mkApp {
  name = "waddle";

  linux.home =
    { pkgs, ... }:
    {
      home.packages = [ inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.waddle ];
    };
})
// {
  perSystem =
    { pkgs, lib, ... }:
    let
      # webrtc-sys downloads a prebuilt libwebrtc in its build script, which
      # the Nix sandbox forbids. Fetch the same archive up front and point the
      # build at it through LK_CUSTOM_WEBRTC. The tag must match WEBRTC_TAG in
      # the webrtc-sys-build version pinned by waddle's apps/linux/Cargo.lock.
      webrtcTag = "webrtc-a545de4";
      webrtcPrebuilt =
        {
          x86_64-linux = {
            arch = "x64";
            hash = "sha256-4G9vkHbzD2vXruBOWSbcw2cBmNrWVDFJHy8FYvHVGJQ=";
          };
          aarch64-linux = {
            arch = "arm64";
            hash = "sha256-GsTPCRTgl5dQXvNfinKu5buWILakaucRX+q+rbcP9ig=";
          };
        }
        .${pkgs.stdenv.hostPlatform.system} or null;
      libwebrtc = pkgs.fetchzip {
        url = "https://github.com/livekit/rust-sdks/releases/download/${webrtcTag}/webrtc-linux-${webrtcPrebuilt.arch}-release.zip";
        inherit (webrtcPrebuilt) hash;
        stripRoot = false;
      };
    in
    {
      packages = lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        waddle = pkgs.rustPlatform.buildRustPackage {
          pname = "waddle-linux";
          version = "0.1.0";
          src = inputs.waddle;

          # Keep the monorepo source for the shared Rust crates in server/.
          cargoRoot = "apps/linux";
          buildAndTestSubdir = "apps/linux";
          cargoLock.lockFile = "${inputs.waddle}/apps/linux/Cargo.lock";

          nativeBuildInputs = with pkgs; [
            pkg-config
            blueprint-compiler
            wrapGAppsHook4
          ];
          buildInputs = with pkgs; [
            gtk4
            libadwaita
            glib
            libva
          ];

          env = {
            # reqwest's platform verifier needs a trust store in sandboxed tests.
            SSL_CERT_FILE = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
            LK_CUSTOM_WEBRTC = "${libwebrtc}/linux-${webrtcPrebuilt.arch}-release";
            # libwebrtc.a links against Chromium's hermetic libc++, so webrtc-sys
            # refuses to compile its C++ bridge with anything but clang 21+.
            # rustPlatform's cargo hooks pin CXX_<target_with_underscores> to the
            # default GCC; cc-rs consults the hyphenated form first, so this wins.
            "CXX_${pkgs.stdenv.hostPlatform.rust.rustcTarget}" = "${pkgs.clangStdenv.cc}/bin/c++";
          };

          postInstall = ''
            install -Dm644 apps/linux/data/social.waddle.Waddle.desktop \
              "$out/share/applications/social.waddle.Waddle.desktop"
            install -Dm644 apps/linux/data/social.waddle.Waddle.metainfo.xml \
              "$out/share/metainfo/social.waddle.Waddle.metainfo.xml"
            mkdir -p "$out/share/icons"
            cp -r apps/linux/data/icons/hicolor "$out/share/icons/"
          '';

          meta = {
            description = "Native GTK client for Waddle";
            homepage = "https://github.com/waddle-social/waddle";
            license = lib.licenses.agpl3Plus;
            mainProgram = "waddle-linux";
            platforms = lib.platforms.linux;
          };
        };
      };
    };
}
