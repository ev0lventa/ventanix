{ lib, pkgs, ... }: {
  wayland.windowManager.mango.settings = {
    tap_to_click = 1;
    trackpad_scroll_method = 1;
    trackpad_disable_while_typing = 1;

    device_rule = [
      "name:TPPS/2 IBM TrackPoint,scroll_method:4,scroll_button:274"
      "name:TPPS/2 Elan TrackPoint,scroll_method:4,scroll_button:274"
    ];

    bind = lib.mkAfter [
      "NONE,XF86MonBrightnessUp,spawn,${lib.getExe pkgs.brightnessctl} -c backlight set +5%"
      "NONE,XF86MonBrightnessDown,spawn,${lib.getExe pkgs.brightnessctl} -c backlight -n set 5%-"
    ];
  };
}
