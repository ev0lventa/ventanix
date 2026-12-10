{ ... }: {
  wayland.windowManager.mango.settings = {
    xkb_rules_layout = "us,ru";
    xkb_rules_options = "grp:caps_toggle";
  };
}
