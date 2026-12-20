{ config, lib, pkgs, ... }:
#arigato scclie
let
  cfg = config.my.mihomo;
  yaml = pkgs.formats.yaml { };
  dashboardDir = "${cfg.configDir}/ui";

  localOverride = yaml.generate "mihomo-local-override.yaml" {
    mixed-port = cfg.mixedPort;
    socks-port = cfg.socksPort;
    external-controller = "127.0.0.1:${toString cfg.apiPort}";
    external-ui = "ui";
    mode = "rule";
    ipv6 = false;
    find-process-mode = "strict";
    profile.store-selected = true;

    dns = {
      enable = true;
      listen = "127.0.0.1:1053";
      enhanced-mode = "redir-host";
      default-nameserver = [ "1.1.1.1" "8.8.8.8" ];
      nameserver = [ "1.1.1.1" "8.8.8.8" ];
    };

    tun = {
      enable = true;
      device = "mihomo";
      stack = "gvisor";
      auto-route = true;
      auto-detect-interface = true;
      dns-hijack = [ "any:53" ];
    };

    proxy-groups = [
      {
        name = "proxy";
        type = "select";
        use = [ "proxy" ];
      }
    ];

    rules =
      (map (p: "PROCESS-NAME,${p},DIRECT") cfg.bypassProcesses)
      ++ (map (d: "DOMAIN-SUFFIX,${d},DIRECT") cfg.bypassDomains)
      ++ (map (c: "IP-CIDR,${c},DIRECT,no-resolve") cfg.bypassCidrs)
      ++ [
        "IP-CIDR,192.168.0.0/16,DIRECT,no-resolve"
        "IP-CIDR,10.0.0.0/8,DIRECT,no-resolve"
        "IP-CIDR,172.16.0.0/12,DIRECT,no-resolve"
        "IP-CIDR,100.64.0.0/10,DIRECT,no-resolve"
        "IP-CIDR,127.0.0.0/8,DIRECT,no-resolve"
        "GEOIP,LAN,DIRECT"
        "MATCH,proxy"
      ];
  };

  mergeConfig = pkgs.writeScriptBin "mihomo-merge-config" ''
    #!${pkgs.python3.withPackages (ps: [ ps.pyyaml ])}/bin/python3
    import os
    import sys
    import urllib.request
    import yaml

    secret_path = sys.argv[1]
    override_path = sys.argv[2]
    output_path = sys.argv[3]
    fake_hwid = sys.argv[4]

    with open(secret_path) as f:
        sub_urls = [
            line.strip() for line in f
            if line.strip() and not line.lstrip().startswith("#")
        ]

    provider_dir = os.path.join(os.path.dirname(output_path), "providers")
    os.makedirs(provider_dir, exist_ok=True)

    headers = {
        "User-Agent": "clash.meta/1.19.24",
        "x-hwid": fake_hwid,
    }

    providers = {}
    for i, sub_url in enumerate(sub_urls, 1):
        name = f"sub{i}"
        cache_path = os.path.join(provider_dir, f"{name}.yaml")
        try:
            req = urllib.request.Request(sub_url, headers=headers)
            with urllib.request.urlopen(req, timeout=30) as resp:
                sub_config = yaml.safe_load(resp.read())
            proxies = sub_config.get("proxies", [])
            print(f"[{name}] fetched successfully ({len(proxies)} proxies)")
            if proxies:
                with open(cache_path, "w") as f:
                    yaml.dump({"proxies": proxies}, f, default_flow_style=False, allow_unicode=True, sort_keys=False)
        except Exception as e:
            print(f"[{name}] fetch failed: {e}", file=sys.stderr)

        providers[name] = {
            "type": "http",
            "url": sub_url,
            "interval": 86400,
            "path": f"./providers/{name}.yaml",
            "header": {
                "x-hwid": [fake_hwid],
                "User-Agent": ["clash.meta/1.19.24"],
            },
            # Keep proxy names unique across subscriptions.
            "override": {"additional-prefix": f"[{i}] "},
        }

    base_config = {"proxy-providers": providers}

    with open(override_path) as f:
        override = yaml.safe_load(f)

    for group in override.get("proxy-groups", []):
        if "use" in group:
            group["use"] = list(providers.keys())

    for key in override:
        base_config[key] = override[key]

    os.makedirs(os.path.dirname(output_path), exist_ok=True)
    with open(output_path, "w") as f:
        yaml.dump(base_config, f, default_flow_style=False, allow_unicode=True, sort_keys=False)

    print(f"Merged config written to {output_path}")
  '';
in
{
  options.my.mihomo = {
    enable = lib.mkEnableOption "mihomo TUN proxy service";

    autoStart = lib.mkEnableOption "start mihomo at boot";

    subscriptionFile = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/mihomo-secrets/subscription-url";
      description = "File with subscription URLs, one per line (outside /nix/store)";
    };

    mixedPort = lib.mkOption { type = lib.types.int; default = 7890; };
    socksPort = lib.mkOption { type = lib.types.int; default = 7891; };
    apiPort = lib.mkOption { type = lib.types.int; default = 9090; };

    bypassProcesses = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Process names whose traffic goes DIRECT (bypasses the VPN)";
    };

    bypassDomains = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Domains (with subdomains) whose traffic goes DIRECT (bypasses the VPN)";
    };

    bypassCidrs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "IP CIDR ranges whose traffic goes DIRECT (bypasses the VPN)";
    };

    fakeHwid = lib.mkOption {
      type = lib.types.str;
      default = lib.substring 0 12 (builtins.hashString "sha256" "mihomo-hwid-${config.networking.hostName}");
      description = "HWID sent with subscription requests (x-hwid header)";
    };

    configDir = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/mihomo";
    };
  };

  config = lib.mkIf cfg.enable {
    networking.firewall.checkReversePath = "loose";
    networking.firewall.trustedInterfaces = [ "mihomo" ];

    systemd.services.mihomo = {
      description = "Mihomo TUN Proxy";
      after = [ "network-online.target" "nss-lookup.target" ];
      wants = [ "network-online.target" ];
      wantedBy = lib.optional cfg.autoStart "multi-user.target";

      serviceConfig = {
        Type = "simple";
        User = "root";
        Group = "root";
        AmbientCapabilities = [ "CAP_NET_ADMIN" "CAP_NET_RAW" "CAP_NET_BIND_SERVICE" "CAP_DAC_READ_SEARCH" "CAP_SYS_PTRACE" ];
        CapabilityBoundingSet = [ "CAP_NET_ADMIN" "CAP_NET_RAW" "CAP_NET_BIND_SERVICE" "CAP_DAC_READ_SEARCH" "CAP_SYS_PTRACE" ];
        Restart = "always";
        RestartSec = 5;
        LimitNOFILE = 1048576;
        TimeoutStopSec = 10;
        KillMode = "mixed";
        KillSignal = "SIGKILL";

        StateDirectory = "mihomo";
        StateDirectoryMode = "0700";
        UMask = "0077";
        WorkingDirectory = cfg.configDir;

        ExecStartPre = [
          ''${pkgs.coreutils}/bin/mkdir -p ${cfg.configDir}''
          ''${pkgs.coreutils}/bin/rm -rf ${dashboardDir}''
          ''${pkgs.coreutils}/bin/cp -r --no-preserve=mode ${pkgs.metacubexd} ${dashboardDir}''
          ''${mergeConfig}/bin/mihomo-merge-config ${cfg.subscriptionFile} ${localOverride} ${cfg.configDir}/config.yaml "${cfg.fakeHwid}"''
          ''${pkgs.coreutils}/bin/chown -R root:root ${cfg.configDir}''
        ];

        ExecStart = "${pkgs.mihomo}/bin/mihomo -d ${cfg.configDir} -f ${cfg.configDir}/config.yaml";
      };
    };

    environment.systemPackages = [
      (pkgs.writeShellScriptBin "vpn-on" ''
        echo "VPN on"
        exec sudo ${pkgs.systemd}/bin/systemctl start mihomo
      '')
      (pkgs.writeShellScriptBin "vpn-off" ''
        echo "VPN off"
        exec sudo ${pkgs.systemd}/bin/systemctl stop mihomo
      '')
    ];
  };
}
