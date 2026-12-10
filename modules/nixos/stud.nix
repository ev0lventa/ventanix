{ inputs, ... }:
let
  rosemarySrc = inputs.stud.inputs.rosemary;
  crane = rosemarySrc.inputs.crane;
  rustOverlay = rosemarySrc.inputs.rust-overlay;
in {
  hardware.graphics.enable = true;

  nixpkgs.overlays = [
    inputs.nix-wpe-webkit.overlays.default # pkgs.wpewebkit

    (final: prev:
      let
        lib = final.lib;

        # rust-bin нужен только для сборки Rosemary
        toolchain = (final.extend rustOverlay.overlays.default).rust-bin.stable.latest.minimal;
        craneLib = (crane.mkLib final).overrideToolchain toolchain;
        steamclient = final.callPackage "${rosemarySrc}/nix/steamclient.nix" { };

        rosemary = final.callPackage "${rosemarySrc}/nix/package.nix" {
          inherit craneLib steamclient;
          buildType = "release";
        };
      in {
        stud = final.stdenv.mkDerivation rec {
          pname = "stud";
          version = "2.0.9";

          src = final.fetchurl {
            url = "https://github.com/Studstrap/Stud/archive/refs/tags/2.0.9.tar.gz";
            sha256 = "d66b654f554dcf7fcd3a353118b285d1655a8fdeb4b7cc5be05630546a44adf6";
          };

          miniz = final.fetchFromGitHub {
            owner = "richgel999";
            repo = "miniz";
            rev = "3.1.2";
            hash = "sha256-/MAJWZXZ+pbelFduGE75rK/x9qEzxSFEj8RJWe3JUv0=";
          };

          nativeBuildInputs = with final; [
            cmake ninja pkg-config
            qt6.wrapQtAppsHook qt6.qttools
          ];

          buildInputs = with final; [
            qt6.qtbase qt6.qtwayland openssl libsecret
          ];

          cmakeFlags = [
            "-DSTUD_BUILD_ROSEMARY=OFF"
            "-DSTUD_BUILD_TESTS=OFF"
            "-DSTUD_VERSION=${version}"
            "-DFETCHCONTENT_FULLY_DISCONNECTED=ON"
            "-DFETCHCONTENT_SOURCE_DIR_MINIZ=${miniz}"
          ];

          dontWrapQtApps = true;

          postInstall = ''
            mkdir -p $out/libexec/stud
            ln -s ${lib.getExe rosemary} $out/libexec/stud/rosemary
            install -Dm644 ${rosemarySrc}/LICENSE $out/share/licenses/stud/rosemary/LICENSE-Rosemary.txt
            patchelf --add-rpath ${lib.makeLibraryPath [ final.vulkan-loader ]} $out/bin/stud
          '';

          postFixup = ''
            wrapQtApp $out/bin/stud
          '';

          qtWrapperArgs = [
            "--prefix PATH : ${lib.makeBinPath (with final; [ wl-clipboard xdg-utils ])}"
          ];

          meta = {
            description = "Play and create games on Roblox";
            homepage = "https://github.com/Studstrap/Stud";
            license = lib.licenses.agpl3Plus;
            platforms = [ "x86_64-linux" ];
            mainProgram = "stud";
          };
        };
      })
  ];
}
