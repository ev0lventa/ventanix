{ ... }: {
  wayland.windowManager.mango.extraConfig = ''
    monitor_rule=name:^DP-2$,width:3440,height:1440,refresh:100,x:0,y:480,scale:1,rr:0
    monitor_rule=name:^HDMI-A-1$,width:1920,height:1080,refresh:60,x:3440,y:0,scale:1,rr:3
  '';
}
