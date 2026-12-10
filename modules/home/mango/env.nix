{ pkgs, ... }: {
  home.pointerCursor = {
    enable = true;
    package = pkgs.bibata-cursors;
    name = "Bibata-Modern-Classic";
    size = 24;
    gtk.enable = true;
    x11.enable = true;
  };
  
  wayland.windowManager.mango.settings = {
    sloppy_focus = 1;
    enable_hotarea = 0;
    cursor_hide_on_keypress = 1;

    env = [
      "ELECTRON_OZONE_PLATFORM_HINT,auto"
      "QT_QPA_PLATFORM,wayland;xcb"
    ];
  };
}
