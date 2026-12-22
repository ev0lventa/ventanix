{ config, lib, osConfig, pkgs, ... }:
let
  laptop = osConfig.networking.hostName == "laptop";
  output = "DP-2";
  screenWidth = 3440;  
  barPercent = 60;   

  sideMargin = if laptop then 10 else (screenWidth * (100 - barPercent)) / 200;

  dim = text: "<span alpha='55%'>${text}</span>";

  bar = {
    layer = "bottom";
    height = 24;
    margin-left = sideMargin;
    margin-right = sideMargin;
  } // lib.optionalAttrs (!laptop) { inherit output; };


  unitStatus = unit: pkgs.writeShellScript "status-${unit}" ''
    if ${pkgs.systemd}/bin/systemctl is-active --quiet ${unit}; then
      echo '{"text":"On","class":"on"}'
    else
      echo '{"text":"Off","class":"off"}'
    fi
  '';
in {
  home.packages = [
    pkgs.nerd-fonts.go-mono
  ];
  fonts.fontconfig.enable = true;

  programs.waybar = {
    enable = true;
    systemd = {
      enable = true;
      targets = [ "mango-session.target" ];
    };
    style = ''
      @import ${builtins.toJSON "${config.xdg.configHome}/waybar/colors.css"};
    '' + builtins.readFile ./style.css + lib.optionalString laptop ''
      #battery {
        padding: 0 10px;
      }

      #battery.warning.discharging,
      #battery.critical.discharging {
        color: @error;
      }
    '';

    settings = [
      (bar // {
        name = "top";
        position = "top";
        margin-top = 10;

        modules-left = [ "cpu" "memory" "temperature" ];
        modules-center = [ "clock" ];
        modules-right = if laptop then [ "battery" ] else [ "custom/gpu-temp" "custom/gpu-mem" "custom/gpu-load" ];

        cpu = {
          interval = 2;
          format = "${dim "cpu"} {usage}%";
          tooltip = true;
        };

        memory = {
          interval = 2;
          format = "${dim "ram"} {percentage}%";
          tooltip-format = "{used:0.1f} / {total:0.1f} GiB";
        };

        temperature = {
          interval = 2;
          critical-threshold = 80;
          format = "${dim "tmp"} {temperatureC} °C";
          format-critical = "${dim "tmp"} {temperatureC} °C";
        } // (if laptop then {
          hwmon-path-abs = "/sys/devices/platform/coretemp.0/hwmon";
          input-filename = "temp1_input";
        } else {
          hwmon-path = "/sys/class/hwmon/hwmon1/temp1_input";
        });

        clock = {
          locale = "C";
          format = "{:%a %d %b %H:%M}";
          tooltip-format = "{:%A, %d %B %Y}";
        };
      } // (if laptop then {
        battery = {
          interval = 10;
          weighted-average = true;
          format = "${dim "bat"} {capacity}%";
          format-charging = "${dim "chg"} {capacity}%";
          format-plugged = "${dim "ac"} {capacity}%";
          states = { warning = 20; critical = 10; };
        };
      } else {
        "custom/gpu-load" = {
          interval = 2;
          exec = "nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits";
          format = "${dim "gpu"} {}%";
        };

        "custom/gpu-mem" = {
          interval = 2;
          exec = "nvidia-smi --query-gpu=memory.used,memory.total --format=csv,noheader,nounits | awk -F', *' '{printf \"%.0f\", $1/$2*100}'";
          format = "${dim "vram"} {}%";
          tooltip = false;
        };

        "custom/gpu-temp" = {
          interval = 2;
          exec = "nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader,nounits";
          format = "${dim "gtmp"} {} °C";
        };
      }))

      (bar // {
        name = "bottom";
        position = "bottom";
        margin-bottom = 10;

        modules-left = [ "network#name" "network#status" "network#down" "network#up" ];
        modules-center = [ "ext/workspaces" ];
        modules-right = [
          "tray"
          "pulseaudio"
          "pulseaudio#mic"
          "custom/zapret"
          "custom/mihomo"
        ];

        "ext/workspaces" = {
          format = "{name}";
          on-click = "activate";
          sort-by-id = true;
        };

        pulseaudio = {
          format = "${dim "vol"} {volume}%";
          format-muted = "${dim "vol"} muted";
          format-bluetooth = "${dim "vol"} {volume}%";
          scroll-step = 5;
          on-click = "pactl set-sink-mute @DEFAULT_SINK@ toggle";
          on-click-right = "pavucontrol";
        };

        "pulseaudio#mic" = {
          format = "{format_source}";
          format-source = "${dim "mic"} {volume}%";
          format-source-muted = "${dim "mic"} muted";
          on-click = "pactl set-source-mute @DEFAULT_SOURCE@ toggle";
          on-scroll-up = "pactl set-source-volume @DEFAULT_SOURCE@ +5%";
          on-scroll-down = "pactl set-source-volume @DEFAULT_SOURCE@ -5%";
          on-click-right = "pavucontrol --tab=4";
        };

        "custom/zapret" = {
          interval = 2;
          return-type = "json";
          exec = "${unitStatus "zapret.service"}";
          format = "${dim "zap"} {}";
          tooltip = false;
        };

        "custom/mihomo" = {
          interval = 2;
          return-type = "json";
          exec = "${unitStatus "mihomo.service"}";
          format = "${dim "mih"} {}";
          tooltip = false;
        };

        tray = {
          icon-size = 16;
          spacing = 8;
          show-passive-items = true;
        };

        "network#name" = {
          format-wifi = "{essid}";
          format-ethernet = "{ifname}";
          format-linked = "{ifname}";
          format-disconnected = "no network";
          format-disabled = "disabled";
          tooltip-format = "{ifname}: {ipaddr}";
        };

        "network#status" = {
          format-wifi = "connected";
          format-ethernet = "connected";
          format-linked = "no ip";
          format-disconnected = "disconnected";
          format-disabled = "disabled";
          tooltip-format-wifi = "Wifi: {signalStrength}%";
        };

        "network#down" = {
          interval = 1;
          format = "${dim "down"} {bandwidthDownBytes}";
          format-disconnected = "${dim "down"} 0 B/s";
        };

        "network#up" = {
          interval = 1;
          format = "${dim "up"} {bandwidthUpBytes}";
          format-disconnected = "${dim "up"} 0 B/s";
        };
      })
    ];
  };

  home.activation.waybarColors = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -e ${lib.escapeShellArg "${config.xdg.configHome}/waybar/colors.css"} ]; then
      $DRY_RUN_CMD install -Dm644 ${./colors.css} ${lib.escapeShellArg "${config.xdg.configHome}/waybar/colors.css"}
    fi
  '';
}
