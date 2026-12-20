{ config, lib, pkgs, ... }:
let
  configHome = config.xdg.configHome;
  stateDir = "${config.xdg.stateHome}/matugen";

  outputPaths = {
    foot = "${configHome}/foot/colors.ini";
    waybar = "${configHome}/waybar/colors.css";
    discord = "${stateDir}/system24-colors.css";
    zsh = "${configHome}/zsh/accent";
    mango = "${configHome}/mango/colors.conf";
    rofi = "${configHome}/rofi/colors.rasi";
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
      mango = {
        input = ./templates/mango-colors.conf;
        output = outputPaths.mango;
        post_hook = "${reloadMango}";
      };
    };
  };

  defaultSystem24 = pkgs.runCommand "system24.theme.css" {
    nativeBuildInputs = [ pkgs.matugen ];
  } ''
    export HOME="$TMPDIR"
    matugen --config ${matugenConfig} --prefix "$TMPDIR/palette" color hex '#9382df'
    cat ${./system24.css} "$TMPDIR/palette"${lib.escapeShellArg outputPaths.discord} > "$out"
  '';

  setWallpaper = pkgs.writeShellApplication {
    name = "set-wallpaper";
    runtimeInputs = [ pkgs.awww pkgs.coreutils pkgs.matugen pkgs.procps pkgs.util-linux ];
    text = ''
      export XDG_CACHE_HOME=${lib.escapeShellArg config.xdg.cacheHome}
      config_home=${lib.escapeShellArg configHome}
      state_dir=${lib.escapeShellArg stateDir}
      discord_colors=${lib.escapeShellArg outputPaths.discord}
      system24=${./system24.css}
      matugen_config=${matugenConfig}
      reload_foot=${pkgs.writeShellScript "foot-reload-colors" (builtins.readFile ../foot/foot-reload-colors)}
      reload_mango=${reloadMango}
    '' + builtins.readFile ./set-wallpaper;
  };
in {
  home.packages = [ pkgs.awww pkgs.matugen setWallpaper ];

  xdg.configFile."matugen/config.toml".source = matugenConfig;

  wayland.windowManager.mango.extraConfig = lib.mkAfter ''
    source_optional=${outputPaths.mango}
  '';

  home.activation.system24Theme = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    theme=${lib.escapeShellArg "${configHome}/vesktop/themes/system24.theme.css"}
    settings=${lib.escapeShellArg "${configHome}/vesktop/settings/settings.json"}
    if [[ ! -e $theme ]]; then
      run install -Dm644 ${defaultSystem24} "$theme"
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
