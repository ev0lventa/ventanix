{ config, pkgs, ... }:
let
  databaseFile = "cliphist/db";
  clipboardHistory = pkgs.writeShellApplication {
    name = "clipboard-history";
    runtimeInputs = [
      config.services.cliphist.package
      config.services.cliphist.clipboardPackage
      config.programs.rofi.package
      pkgs.coreutils
      pkgs.gdk-pixbuf
      pkgs.xdg-utils
    ];
    text = ''
      database="$XDG_RUNTIME_DIR/${databaseFile}"
      theme='
        window {
          location: southeast;
          anchor: southeast;
          x-offset: -16px;
          y-offset: -16px;
          width: 30em;
          padding: 14px;
        }
        mainbox { spacing: 12px; }
        inputbar { padding: 8px 10px; }
        listview { lines: 5; fixed-height: false; spacing: 4px; }
        element { padding: 5px 8px; spacing: 10px; }
        element-icon { size: 2.6em; }
        element-text { vertical-align: 0.5; }
      '

      entries=
      if [[ -f $database ]]; then
        entries=$(cliphist -db-path "$database" list)
      fi
      if [[ -z $entries ]]; then
        rofi -theme-str "$theme" -e "История буфера обмена пуста"
        exit
      fi

      previews=$(mktemp -d "$XDG_RUNTIME_DIR/cliphist-menu.XXXXXXXX")
      trap 'rm -rf -- "$previews"' EXIT

      menu_rows() {
        local entry preview
        local image_entry=$'^([0-9]+)\t\\[\\[ binary data .* (png|jpe?g|gif|bmp|webp|tiff?) [0-9]+x[0-9]+ \\]\\]$'
        while IFS= read -r entry; do
          if [[ $entry =~ $image_entry ]]; then
            preview="$previews/${"$"}{BASH_REMATCH[1]}.png"
            if printf '%s\n' "$entry" | cliphist -db-path "$database" decode > "$previews/source" &&
              gdk-pixbuf-thumbnailer -s 112 "$previews/source" "$preview" 2>/dev/null; then
              printf '%s\0icon\x1f%s\n' "$entry" "$preview"
              continue
            fi
          fi
          printf '%s\n' "$entry"
        done <<< "$entries"
      }

      menu_rows > "$previews/rows"
      if selection=$(rofi -dmenu -i -no-custom -display-columns 2 -show-icons \
        -theme-str "$theme" -p 'Буфер обмена' < "$previews/rows"); then
        printf '%s\n' "$selection" | cliphist -db-path "$database" decode | wl-copy
      fi
    '';
  };
in {
  services.cliphist = {
    enable = true;
    systemdTargets = [ "mango-session.target" ];
    extraOptions = [ "-db-path" "%t/${databaseFile}" "-max-dedupe-search" "10" "-max-items" "20" ];
  };

  home.packages = [ clipboardHistory ];
}
