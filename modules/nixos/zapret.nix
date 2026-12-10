{ config, lib, pkgs, ... }:

let
  cfg = config.my.zapret;
  mihomoEnabled = config.my.mihomo.enable or false;

  fakeDir = "${pkgs.zapret}/usr/share/zapret/files/fake";
  quicFake = "${fakeDir}/quic_initial_www_google_com.bin";
  tlsFake = "${fakeDir}/tls_clienthello_www_google_com.bin";

  hostsDir = "/var/lib/zapret/ipset";
  hostlistArg = "--hostlist=${hostsDir}/zapret-hosts-user.txt";
  exclArg = "--hostlist-exclude=${hostsDir}/zapret-hosts-user-exclude.txt";

  defaultHosts = [
    "discord.com"
    "discord.gg"
    "discordapp.com"
    "discordapp.net"
    "media.discordapp.net"
    "discord.media"
    "discordvoice.com"
    "docker.io"
    "registry-1.docker.io"
    "registry-2.docker.io"
    "production.cloudflare.docker.com"
    "gcr.io"
    "k8s.gcr.io"
    "registry.k8s.io"
    "quay.io"
    "ghcr.io"
    "youtube.com"
    "googlevideo.com"
    "ytimg.com"
  ];

  hostsText = pkgs.writeText "zapret-hosts-user-base.txt"
    (lib.concatMapStringsSep "\n" (h: h) cfg.hosts + "\n");

  hostListGeneral = pkgs.runCommand "zapret-hosts-user.txt" { } ''
    cat ${hostsText} > $out
    ${lib.concatMapStringsSep "\n" (f: "cat ${f} >> $out; echo >> $out") cfg.hostFiles}
  '';

  hostListExclude = pkgs.writeText "zapret-hosts-user-exclude.txt" (lib.concatMapStringsSep "\n" (h: h) cfg.excludes + "\n");

  # --- game ipset (profiles with ports 1024-65535 only make sense with an ip list) ---
  gameEnabled = cfg.gameNets != [ ];
  gameFile = pkgs.writeText "zapret-ipset-game.txt" (lib.concatStringsSep "\n" cfg.gameNets + "\n");

  # ports queued to nfqws (from NFQWS_PORTS_TCP / NFQWS_PORTS_UDP of general_ALT)
  tcpPorts = "80, 443, 2053, 2083, 2087, 2096, 8443";
  udpPorts = "443, 19294-19344, 50000-50100";

  nftRules = pkgs.writeText "zapret.nft" ''
    # idempotent table recreation (add + delete never fails)
    add table ip zapret
    delete table ip zapret

    table ip zapret {
      set nozapret {
        type ipv4_addr
        flags interval
        auto-merge
        ${lib.optionalString (cfg.excludeNets != [ ]) "elements = { ${lib.concatStringsSep ", " cfg.excludeNets} }"}
      }

      ${lib.optionalString gameEnabled ''
        set game {
          type ipv4_addr
          flags interval
          auto-merge
          elements = { ${lib.concatStringsSep ", " cfg.gameNets} }
        }
      ''}

      # incoming: only the first 3 reply packets of TCP connections (NFQWS_TCP_PKT_IN=3)
      chain prerouting {
        type filter hook prerouting priority mangle; policy accept;
        meta mark & 0x40000000 == 0x40000000 return
        ${lib.optionalString mihomoEnabled ''
          iifname "Meta" return
        ''}
        ip saddr @nozapret return
        tcp sport { ${tcpPorts} } ct reply packets <= 3 queue num 200 bypass
        ${lib.optionalString gameEnabled ''
          ip saddr @game tcp sport 1024-65535 ct reply packets <= 3 queue num 200 bypass
        ''}
      }

      # outgoing: only the first 9 packets of a connection (6 + AUTOHOSTLIST_RETRANS_THRESHOLD)
      chain output {
        type filter hook output priority mangle; policy accept;
        meta mark & 0x40000000 == 0x40000000 return
        ${lib.optionalString mihomoEnabled ''
          # let mihomo handle the TUN leg
          oifname "mihomo" return
        ''}
        ip daddr @nozapret return
        tcp dport { ${tcpPorts} } ct original packets <= 9 queue num 200 bypass
        udp dport { ${udpPorts} } ct original packets <= 9 queue num 200 bypass
        ${lib.optionalString gameEnabled ''
          ip daddr @game tcp dport 1024-65535 ct original packets <= 9 queue num 200 bypass
          ip daddr @game udp dport 1024-65535 ct original packets <= 9 queue num 200 bypass
        ''}
      }

      chain postrouting {
        type filter hook postrouting priority mangle; policy accept;
        meta mark & 0x40000000 != 0x40000000 ip daddr != @nozapret udp dport 1337 ct original packets <= 9 queue num 200 bypass
      }
    }
  '';

  profiles =
    (map (a: a ++ [ exclArg ]) cfg.extraTcpProfiles)
    ++ [
      # 1. QUIC for listed hosts
      [
        "--filter-udp=443" hostlistArg
        "--dpi-desync=fake" "--dpi-desync-repeats=6"
        "--dpi-desync-fake-quic=${quicFake}"
        exclArg
      ]
      # 2. Discord voice / STUN
      [
        "--filter-udp=19294-19344,50000-50100" "--filter-l7=discord,stun"
        "--dpi-desync=fake"
        "--dpi-desync-fake-discord=${quicFake}"
        "--dpi-desync-fake-stun=${quicFake}"
        "--dpi-desync-repeats=6"
        exclArg
      ]
      # 3. Discord media over TCP on alt ports
      ([
        "--filter-tcp=2053,2083,2087,2096,8443" "--hostlist-domains=discord.media"
      ] ++ cfg.tcpStrategy ++ [ exclArg ])
      # 4. HTTPS for listed hosts (ip-id=zero)
      ([
        "--filter-tcp=443" hostlistArg "--ip-id=zero"
      ] ++ cfg.tcpStrategy ++ [ exclArg ])
      # 5. HTTP/HTTPS for listed hosts
      ([
        "--filter-tcp=80,443" hostlistArg
      ] ++ cfg.tcpStrategy ++ [ exclArg ])
      # 6. QUIC for everything else (except excludes)
      [
        "--filter-udp=443"
        "--dpi-desync=fake" "--dpi-desync-repeats=6"
        "--dpi-desync-fake-quic=${quicFake}"
        exclArg
      ]
    ]
    ++ lib.optionals gameEnabled [
      # 7. games over TCP
      ([
        "--filter-tcp=80,443,1024-65535" "--ipset=${gameFile}"
      ] ++ cfg.tcpStrategy ++ [ exclArg ])
      # 8. games over UDP
      [
        "--filter-udp=1024-65535" "--ipset=${gameFile}"
        "--dpi-desync=fake" "--dpi-desync-autottl=2" "--dpi-desync-repeats=12"
        "--dpi-desync-any-protocol=1"
        "--dpi-desync-fake-unknown-udp=${quicFake}"
        "--dpi-desync-cutoff=n3"
        exclArg
      ]
    ];
in {
  options.my.zapret = {
    enable = lib.mkEnableOption "zapret DPI bypass";
    extraTcpProfiles = lib.mkOption {
      type = lib.types.listOf (lib.types.listOf lib.types.str);
      default = [];
      description = "Additional nfqws TCP profiles before the default profiles. Include TCP/host filters; host exclusions are applied automatically.";
    };
    tcpStrategy = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "--dpi-desync=fake,fakedsplit"
        "--dpi-desync-repeats=6"
        "--dpi-desync-fooling=ts"
        "--dpi-desync-fakedsplit-pattern=0x00"
        "--dpi-desync-fake-tls=${tlsFake}"
      ];
      description = "nfqws TCP desync arguments (general_ALT); used by all default TCP profiles.";
    };
    hosts = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = defaultHosts;
      description = "Hosts to bypass DPI for (subdomains are matched too).";
    };
    hostFiles = lib.mkOption {
      type = lib.types.listOf lib.types.path;
      default = [ ];
      example = [ ./hostlists/my-list.txt ];
      description = " Files with extra hosts (one in line suka) merged into the user hostlist.";
    };
    excludeNets = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "192.168.0.0/16" "10.0.0.0/8" ];
      description = "IPv4 networks (CIDR) that zapret never touches.";
    };
    gameNets = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "104.16.0.0/12" ];
      description = ''
        IPv4 networks (CIDR) for the "game" profiles (TCP/UDP ports 1024-65535).
        Corresponds to ipset-game.txt from stategy. If empty, those profiles
        and their queue rules are disabled, so not all high-port traffic goes through nfqws.
      '';
    };
    excludes = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "github.com"
        "githubusercontent.com"
        "api.github.com"
        "octocaptcha.com"
        "githubassets.com"
        "github.blog"
        "github.dev"
        "github.status"
        "ghcr.io"
        "objects.githubusercontent.com"
        "nixos.org"
        "channels.nixos.org"
        "cache.nixos.org"
        "nix-community.cachix.org"
        "hydra.nixos.org"
        "status.nixos.org"
        "search.nixos.org"
        "steampowered.com"
        "steamcommunity.com"
        "steamgames.com"
        "steamcontent.com"
        "steam-chat.com"
        "steamstatic.com"
        "steampowered.com.edgesuite.net"
        "akamaihd.net"
        "crates.io"
        "api.zed.dev"
        "zed.dev"
        "zed-extensions.nyc3.digitaloceanspaces.com"
        "digitaloceanspaces.com"
      ];
      description = "Hosts to never touch (subdomains are matched too).";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ pkgs.zapret pkgs.nftables ];

    systemd.services.zapret = {
      description = "Zapret DPI Bypass Service";
      after = [ "network.target" "nss-lookup.target" ];
      wants = [ "network.target" ];
      wantedBy = [ "multi-user.target" ];

      path = [ pkgs.zapret pkgs.nftables pkgs.coreutils pkgs.kmod pkgs.procps ]
        ++ lib.optional mihomoEnabled pkgs.iproute2;

      preStart = ''
        ${pkgs.kmod}/bin/modprobe nf_conntrack 2>/dev/null || true
        ${pkgs.kmod}/bin/modprobe nft_queue 2>/dev/null || true
        ${pkgs.kmod}/bin/modprobe nft_ct 2>/dev/null || true

        # packet counters in conntrack are required for `ct original/reply packets`
        ${pkgs.procps}/bin/sysctl -w net.netfilter.nf_conntrack_acct=1 >/dev/null || true

        mkdir -p ${hostsDir}
        cp ${hostListGeneral} ${hostsDir}/zapret-hosts-user.txt
        cp ${hostListExclude} ${hostsDir}/zapret-hosts-user-exclude.txt

        ${lib.optionalString mihomoEnabled ''
          # route nfqws-generated packets directly, before Mihomo TUN rules (9000+)
          ${pkgs.iproute2}/bin/ip -4 rule del pref 8999 fwmark 0x40000000/0x40000000 lookup main 2>/dev/null || true
          ${pkgs.iproute2}/bin/ip -4 rule add pref 8999 fwmark 0x40000000/0x40000000 lookup main
        ''}

        ${pkgs.nftables}/bin/nft -f ${nftRules}
      '';

      script = ''
        exec ${pkgs.zapret}/bin/nfqws \
          --qnum=200 --daemon --pidfile=/run/zapret-nfqws.pid \
          ${lib.concatStringsSep " \\\n  --new \\\n  " (map lib.escapeShellArgs profiles)}
      '';

      postStop = ''
        ${lib.optionalString mihomoEnabled ''
          ${pkgs.iproute2}/bin/ip -4 rule del pref 8999 fwmark 0x40000000/0x40000000 lookup main 2>/dev/null || true
        ''}
        ${pkgs.nftables}/bin/nft delete table ip zapret 2>/dev/null || true
      '';

      serviceConfig = {
        Type = "forking";
        User = "root";
        RemainAfterExit = false;
        PIDFile = "/run/zapret-nfqws.pid";
        Restart = "on-failure";
        RestartSec = 5;
      };
    };
  };
}
