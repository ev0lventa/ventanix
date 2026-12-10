{ ... }: {
  wayland.windowManager.mango.settings = {
    circle_layout = "tile,dwindle,scroller";
   
    new_is_master = 0;

    border_px = 1;

    focused_opacity = 1.0;
    unfocused_opacity = 1.0;

    border_radius = 0;
    gap_inner_horizontal = 20;
    gap_inner_vertical = 20;
    gap_outer_horizontal = 30;
    gap_outer_vertical = 30;

    scroller_default_proportion = 0.5;
    scroller_proportion_preset = "0.8,0.9";
    scroller_focus_center = 0;
    scroller_prefer_center = 1;
    scroller_prefer_overspread = 0;
    scroller_ignore_proportion_single = 0;
    scroller_default_proportion_single = 0.5;
  };
}
