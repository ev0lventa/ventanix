{ config, lib, ... }:
let
  colors = "${config.xdg.configHome}/rofi/colors.rasi";
in {
  programs.rofi = {
    enable = true;
    settings.font = "GoMono Nerd Font 12";
    theme = "matugen";
  };

  xdg.configFile."rofi/matugen.rasi".text = ''
    @theme "default"
    @import ${builtins.toJSON colors}
  '' + builtins.readFile ./style.rasi;

  home.activation.rofiColors = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [[ ! -e ${lib.escapeShellArg colors} ]]; then
      run install -Dm644 ${./colors.rasi} ${lib.escapeShellArg colors}
    fi
  '';
}
