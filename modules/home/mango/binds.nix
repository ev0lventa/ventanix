{ lib, ... }:
let
  terminal = "foot";
  fileManager = "thunar";
  menu = "rofi -show drun";
  mod = "SUPER";

  tags = lib.range 1 9;
in {
  wayland.windowManager.mango.settings = {
    bind = [
      "${mod},Return,spawn,${terminal}"
      "${mod},q,killclient,"
      "${mod},e,spawn,${fileManager}"
      "${mod},r,spawn,${menu}"
      "${mod}+SHIFT,v,spawn,clipboard-history"
      "${mod},m,reload_config,"
      "${mod}+SHIFT,e,quit,"
      "${mod},v,togglefloating,"
      "${mod},f,togglefullscreen,"
      ''${mod},Print,spawn_shell,grim -g "$(slurp -d)" - | wl-copy''

      "${mod},Left,focusdir,left"
      "${mod},Right,focusdir,right"
      "${mod},Up,focusdir,up"
      "${mod},Down,focusdir,down"

      "${mod}+SHIFT,Left,exchange_client,left"
      "${mod}+SHIFT,Right,exchange_client,right"
      "${mod}+SHIFT,Up,exchange_client,up"
      "${mod}+SHIFT,Down,exchange_client,down"

      "${mod}+SHIFT,space,switch_layout,"

      "NONE,XF86AudioRaiseVolume,spawn,wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"
      "NONE,XF86AudioLowerVolume,spawn,wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"
      "NONE,XF86AudioMute,spawn,wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"
      "NONE,XF86AudioPlay,spawn,playerctl play-pause"
      "NONE,XF86AudioNext,spawn,playerctl next"
      "NONE,XF86AudioPrev,spawn,playerctl previous"
    ]
    ++ map (n: "${mod},${toString n},view,${toString n}") tags
    ++ map (n: "${mod}+SHIFT,${toString n},tag,${toString n}") tags;

    mousebind = [
      "${mod},btn_left,moveresize,curmove"
      "${mod},btn_right,moveresize,curresize"
    ];
  };
}
