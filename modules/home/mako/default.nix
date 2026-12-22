{ config, lib, ... }:
let
  colors = "${config.xdg.configHome}/mako/colors.conf";
  package = config.services.mako.package;
in {
  services.mako = {
    enable = true;
    settings = {
      include = colors;
      font = "GoMono Nerd Font 12";
      anchor = "top-right";
      margin = 12;
      padding = 12;
      border-size = 1;
      border-radius = 0;
      default-timeout = 5000;
    };
  };

  systemd.user.services.mako = {
    Unit = {
      Description = "Mako notification daemon";
      PartOf = [ "mango-session.target" ];
    };
    Service = {
      Type = "dbus";
      BusName = "org.freedesktop.Notifications";
      ExecStart = "${lib.getExe' package "mako"}";
      ExecReload = "${lib.getExe' package "makoctl"} reload";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "mango-session.target" ];
  };

  home.activation.makoColors = lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ] ''
    if [[ ! -e ${lib.escapeShellArg colors} ]]; then
      run install -Dm644 ${./colors.conf} ${lib.escapeShellArg colors}
    fi
  '';
}
