{ config, lib, pkgs, ... }: {
  imports = [ ../../modules/home/vscodium.nix ];

  home.packages = [
    pkgs.godot
    pkgs.gimp
    pkgs.opencode
  ];

  systemd.user.services.gpu-screen-recorder-ui = {
    Unit = {
      Description = "GPU Screen Recorder overlay";
      PartOf = [ "mango-session.target" ];
      ConditionEnvironment = "WAYLAND_DISPLAY";
    };
    Service = {
      ExecStart = "/run/current-system/sw/bin/gsr-ui";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "mango-session.target" ];
  };

  home.activation.seedOpenTabletDriver = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    settings=${lib.escapeShellArg "${config.xdg.configHome}/OpenTabletDriver/settings.json"}
    if [[ ! -e "$settings" && ! -L "$settings" ]]; then
      run install -Dm600 ${./opentabletdriver.json} "$settings"
    fi
  '';

  wayland.windowManager.mango.extraConfig = ''
    monitor_rule=name:^DP-2$,width:3440,height:1440,refresh:100,x:0,y:480,scale:1,rr:0
    monitor_rule=name:^HDMI-A-1$,width:1920,height:1080,refresh:60,x:3440,y:0,scale:1,rr:3
  '';
}
