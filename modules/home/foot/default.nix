{ config, lib, pkgs, ... }: {
  programs.foot = {
    enable = true;
    settings.main = {
      shell = lib.getExe pkgs.zsh;
      include = "${config.xdg.configHome}/foot/colors.ini";
      font = "GoMono Nerd Font:size=12";
      pad = "33x33 center-when-maximized-and-fullscreen";
      resize-by-cells = "no";
    };
  };

  # стартовая палитра: копия, а не симлинк, чтобы matugen мог перезаписывать
  home.activation.footColors = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -e ${lib.escapeShellArg "${config.xdg.configHome}/foot/colors.ini"} ]; then
      $DRY_RUN_CMD install -Dm644 ${./colors.ini} ${lib.escapeShellArg "${config.xdg.configHome}/foot/colors.ini"}
    fi
  '';
}
