{ pkgs, ... }:
let
 flclashx = pkgs.appimageTools.wrapType2 rec {
  pname = "flclashx";
  version = "0.5.8";
  
  src = pkgs.fetchurl {
   url = "https://github.com/pluralplay/FlClashX/releases/download/v${version}/FlClashX-linux-amd64.AppImage";
   hash = "sha256-ZmX5nMmb1w1b94WQSvnI6hbb1PiG3OYbvFp31Mq+m0E=";
  };

  extraPkgs =  pkgs: with pkgs; [ libepoxy ];
  
  extraInstallCommands = ''
   mkdir -p $out/share/applications
   cat > $out/share/applications/flclashx.desktop <<'E0F'
   [Desktop Entry]
   Type=Application
   Name=FlClashX
   Exec=flclashx
   Categories=network;
   E0F
  '';
  
  meta.mainProgram = "flclashx";
 };
in {
 home.packages = [ flclashx ];
}
