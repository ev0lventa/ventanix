{ config, lib, pkgs, ... }: {
  programs.foot = {
    enable = true;
    settings.main = {
      # цвета лежат отдельным файлом, чтобы их мог перезаписывать matugen
      include = "${config.xdg.configHome}/foot/colors.ini";
      font = "GoMono Nerd Font:size=12";
      pad = "33x33 center-when-maximized-and-fullscreen";
      resize-by-cells = "no";
    };
  };

  # стартовая палитра: копия, а не симлинк, чтобы matugen мог перезаписывать
  home.activation.footColors = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -e "$HOME/.config/foot/colors.ini" ]; then
      $DRY_RUN_CMD install -Dm644 ${./colors.ini} "$HOME/.config/foot/colors.ini"
    fi
  '';

  # применяет colors.ini к уже открытым терминалам
  home.packages = [
    (pkgs.writeShellScriptBin "foot-reload-colors" (builtins.readFile ./foot-reload-colors))
  ];
}
