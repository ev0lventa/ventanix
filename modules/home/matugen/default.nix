{ config, lib, pkgs, ... }:
let
  configHome = config.xdg.configHome;
  stateDir = "${config.xdg.stateHome}/matugen";
  folderIconDir = "${config.xdg.dataHome}/icons/Matugen-Folders/64x64/places";

  outputPaths = {
    foot = "${configHome}/foot/colors.ini";
    waybar = "${configHome}/waybar/colors.css";
    discord = "${stateDir}/system24-colors.css";
    zsh = "${configHome}/zsh/accent";
    mango = "${configHome}/mango/colors.conf";
    rofi = "${configHome}/rofi/colors.rasi";
    mako = "${configHome}/mako/colors.conf";
    thunar = "${configHome}/gtk-3.0/thunar-colors.css";
    yazi = "${configHome}/yazi/theme.toml";
    btop = "${configHome}/btop/themes/matugen.theme";
  };
  appPalettes = [ "thunar" "yazi" "btop" ];
  papirusFolders = pkgs.runCommand "papirus-folder-icons" { } ''
    mkdir -p "$out"
    places=${pkgs.papirus-icon-theme}/share/icons/Papirus-Dark/64x64/places
    for icon in "$places"/*.svg; do
      [[ -L $icon ]] || continue
      name=${"$"}{icon##*/}
      case "$name" in
        folder-blue*.svg|user-blue*.svg) continue ;;
      esac
      target=$(readlink -f -- "$icon")
      case "${"$"}{target##*/}" in
        folder-blue.svg|folder-blue-*.svg|user-blue-*.svg)
          cp -- "$target" "$out/$name"
          ;;
      esac
    done
    test -s "$out/folder.svg"
  '';
  renderFolderIcons = pkgs.writeShellApplication {
    name = "render-folder-icons";
    runtimeInputs = [ pkgs.coreutils pkgs.gnused ];
    text = "papirus_folders=${papirusFolders}\n" + builtins.readFile ./render-folder-icons;
  };
  reloadMango = pkgs.writeShellScript "mango-reload-colors" ''
    if [[ -z ${"$"}{MATUGEN_DEFER_MANGO_RELOAD:-} && -n ${"$"}{MANGO_INSTANCE_SIGNATURE:-} ]]; then
      exec ${config.wayland.windowManager.mango.package}/bin/mmsg dispatch reload_config
    fi
  '';
  matugenConfig = (pkgs.formats.toml { }).generate "matugen.toml" {
    config = { };
    templates = lib.mapAttrs (_: template: {
      input_path = "${template.input}";
      output_path = template.output;
    } // lib.optionalAttrs (template ? post_hook) {
      inherit (template) post_hook;
    }) {
      foot = { input = ./templates/foot-colors.ini; output = outputPaths.foot; };
      waybar = { input = ./templates/waybar-colors.css; output = outputPaths.waybar; };
      discord = { input = ./templates/system24.theme.css; output = outputPaths.discord; };
      zsh = { input = ./templates/zsh-accent; output = outputPaths.zsh; };
      rofi = { input = ./templates/rofi-colors.rasi; output = outputPaths.rofi; };
      mako = { input = ./templates/mako-colors.conf; output = outputPaths.mako; };
      thunar = { input = ./templates/thunar-colors.css; output = outputPaths.thunar; };
      yazi = { input = ./templates/yazi-theme.toml; output = outputPaths.yazi; };
      btop = { input = ./templates/btop.theme; output = outputPaths.btop; };
      mango = {
        input = ./templates/mango-colors.conf;
        output = outputPaths.mango;
        post_hook = "${reloadMango}";
      };
    };
  };

  defaultPalettes = pkgs.runCommand "matugen-default-palettes" {
    nativeBuildInputs = [ pkgs.matugen ];
  } ''
    export HOME="$TMPDIR"
    matugen --config ${matugenConfig} --prefix "$TMPDIR/palette" color hex '#9382df'
    mkdir -p "$out"
    cat ${./system24.css} "$TMPDIR/palette"${lib.escapeShellArg outputPaths.discord} > "$out/system24.theme.css"
    ${lib.concatMapStringsSep "\n" (name: ''
      cp "$TMPDIR/palette"${lib.escapeShellArg outputPaths.${name}} "$out/${name}"
    '') appPalettes}
  '';

  setWallpaper = pkgs.writeShellApplication {
    name = "set-wallpaper";
    runtimeInputs = [
      pkgs.awww
      pkgs.coreutils
      pkgs.matugen
      pkgs.procps
      pkgs.util-linux
      config.services.mako.package
    ];
    text = ''
      export XDG_CACHE_HOME=${lib.escapeShellArg config.xdg.cacheHome}
      config_home=${lib.escapeShellArg configHome}
      state_dir=${lib.escapeShellArg stateDir}
      discord_colors=${lib.escapeShellArg outputPaths.discord}
      system24=${./system24.css}
      folder_icon_dir=${lib.escapeShellArg folderIconDir}
      render_folder_icons=${lib.getExe renderFolderIcons}
      matugen_config=${matugenConfig}
      reload_foot=${pkgs.writeShellScript "foot-reload-colors" (builtins.readFile ../foot/foot-reload-colors)}
      reload_mango=${reloadMango}
    '' + builtins.readFile ./set-wallpaper;
  };
in {
  home.packages = [ pkgs.awww pkgs.matugen setWallpaper ];

  xdg.configFile."matugen/config.toml".source = matugenConfig;
  xdg.dataFile."icons/Matugen-Folders/index.theme".text = ''
    [Icon Theme]
    Name=Matugen Folders
    Inherits=Papirus-Dark
    Directories=64x64/places

    [64x64/places]
    Size=64
    Type=Scalable
    MinSize=8
    MaxSize=256
    Context=Places
  '';
  xdg.configFile."gtk-3.0/gtk.css".text = ''
    @import url(${builtins.toJSON outputPaths.thunar});
  '' + builtins.readFile ./thunar.css;

  wayland.windowManager.mango.extraConfig = lib.mkAfter ''
    source_optional=${outputPaths.mango}
  '';

  home.activation.matugenAppPalettes = lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ] ''
    ${lib.concatMapStringsSep "\n" (name: ''
      palette=${lib.escapeShellArg outputPaths.${name}}
      if [[ ! -e $palette ]]; then
        run install -Dm644 ${defaultPalettes}/${name} "$palette"
      fi
    '') appPalettes}

    run ${lib.getExe renderFolderIcons} ${lib.escapeShellArg outputPaths.thunar} ${lib.escapeShellArg folderIconDir}

    btop_config=${lib.escapeShellArg "${configHome}/btop/btop.conf"}
    btop_theme='color_theme = "matugen"'
    if [[ -f $btop_config ]] && grep -qE '^[[:space:]]*color_theme[[:space:]]*=' "$btop_config"; then
      if ! grep -Fxq "$btop_theme" "$btop_config"; then
        run sed -i --follow-symlinks -E "s/^[[:space:]]*color_theme[[:space:]]*=.*/$btop_theme/" "$btop_config"
      fi
    else
      run bash -c 'printf "\n%s\n" "$1" >> "$2"' bash "$btop_theme" "$btop_config"
    fi
  '';

  home.activation.system24Theme = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    theme=${lib.escapeShellArg "${configHome}/vesktop/themes/system24.theme.css"}
    settings=${lib.escapeShellArg "${configHome}/vesktop/settings/settings.json"}
    if [[ ! -e $theme ]]; then
      run install -Dm644 ${defaultPalettes}/system24.theme.css "$theme"
    fi

    if [[ ! -e $settings ]]; then
      run install -Dm600 ${pkgs.writeText "vencord-theme.json" (builtins.toJSON {
        enabledThemes = [ "system24.theme.css" ];
      })} "$settings"
    elif [[ -z ${"$"}{DRY_RUN:-} ]] &&
      ${pkgs.jq}/bin/jq -e '(.enabledThemes // []) | index("system24.theme.css") == null' "$settings" >/dev/null; then
      temp=$(mktemp -- "$settings.XXXXXXXX")
      if ${pkgs.jq}/bin/jq '.enabledThemes = ((.enabledThemes // []) + ["system24.theme.css"])' "$settings" > "$temp"; then
        mv -fT -- "$temp" "$settings"
      else
        rm -f -- "$temp"
      fi
    fi
  '';

  systemd.user.services.awww = {
    Unit = {
      Description = "awww wallpaper daemon";
      PartOf = [ "mango-session.target" ];
    };
    Service = {
      Environment = "XDG_CACHE_HOME=${config.xdg.cacheHome}";
      ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p ${builtins.toJSON "${config.xdg.cacheHome}/awww"}";
      ExecStart = "${pkgs.awww}/bin/awww-daemon";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "mango-session.target" ];
  };
}
