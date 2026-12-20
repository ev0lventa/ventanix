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

  gameEnabled = cfg.gameNets != [ ];
  gameFile = pkgs.writeText "zapret-ipset-game.txt" (lib.concatStringsSep "\n" cfg.gameNets + "\n");

  strategyText =
    if cfg.strategy == null then null
    else builtins.readFile (cfg.strategiesDir + "/${cfg.strategy}");

  strategyLines = lib.optionals (strategyText != null) (lib.splitString "\n" strategyText);

  strategyVar = name:
    let
      m = lib.concatMap
        (l:
          let r = builtins.match "${name}=([^[:space:]#]*).*" l;
          in lib.optional (r != null) (lib.head r))
        strategyLines;
    in if m == [ ] then null else lib.head m;

  # Read the NFQWS_OPT block up to the MODE_FILTER assignment.
  strategyTokens =
    let
      block = (lib.foldl'
        (st: l:
          if st.done then st
          else if !st.on then
            (if lib.hasPrefix "NFQWS_OPT=\"" l
             then { on = true; done = false; acc = [ l ]; }
             else st)
          else if lib.hasPrefix "MODE_FILTER=" l then st // { done = true; }
          else st // { acc = st.acc ++ [ l ]; })
        { on = false; done = false; acc = [ ]; }
        strategyLines).acc;
      body = lib.replaceStrings [ "NFQWS_OPT=" "\"" "^" "\r" ] [ "" "" "" "" ]
        (lib.concatStringsSep " " (lib.filter (l: !(lib.hasPrefix "#" l)) block));
    in lib.filter (s: s != "" && !(lib.isList s)) (builtins.split "[[:space:]]+" body);

  splitNew = lib.foldl'
    (acc: a:
      if a == "--new" then acc ++ [ [ ] ]
      else (lib.init acc) ++ [ (lib.last acc ++ [ a ]) ])
    [ [ ] ];

  # Match generated files before the general ipset path.
  fixPaths = lib.replaceStrings
    [ "/opt/zapret/ipset/ipset-game.txt"
      "/opt/zapret/ipset/zapret-hosts-user"
      "/opt/zapret/ipset/"
      "/opt/zapret/files/fake/" ]
    [ "${gameFile}"
      "${hostsDir}/zapret-hosts-user"
      (if cfg.listsDir != null then "${cfg.listsDir}/" else "${hostsDir}/")
      "${cfg.binDir}/" ];

  strategyProfiles =
    map (p: map fixPaths p)
      (lib.filter (p: p != [ ]) (splitNew strategyTokens));

  # Queue ports 1024-65535 only for addresses in the game set.
  portList = v: lib.filter (p: p != "1024-65535") (lib.splitString "," v);

  tcpPortList =
    let v = strategyVar "NFQWS_PORTS_TCP";
    in if v != null then portList v
       else [ "80" "443" "2053" "2083" "2087" "2096" "8443" ];
  udpPortList =
    let v = strategyVar "NFQWS_PORTS_UDP";
    in if v != null then portList v
       else [ "443" "19294-19344" "50000-50100" ];

  tcpPorts = lib.concatStringsSep ", " tcpPortList;
  udpPorts = lib.concatStringsSep ", " udpPortList;

  nftRules = pkgs.writeText "zapret.nft" ''
    # Ensure the table exists before deleting it.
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

      # The packet limit includes AUTOHOSTLIST_RETRANS_THRESHOLD.
      chain output {
        type filter hook output priority mangle; policy accept;
        meta mark & 0x40000000 == 0x40000000 return
        ${lib.optionalString mihomoEnabled ''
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

  defaultProfiles =
    (map (a: a ++ [ exclArg ]) cfg.extraTcpProfiles)
    ++ [
      [
        "--filter-udp=443" hostlistArg
        "--dpi-desync=fake" "--dpi-desync-repeats=6"
        "--dpi-desync-fake-quic=${quicFake}"
        exclArg
      ]
      [
        "--filter-udp=19294-19344,50000-50100" "--filter-l7=discord,stun"
        "--dpi-desync=fake"
        "--dpi-desync-fake-discord=${quicFake}"
        "--dpi-desync-fake-stun=${quicFake}"
        "--dpi-desync-repeats=6"
        exclArg
      ]
      ([
        "--filter-tcp=2053,2083,2087,2096,8443" "--hostlist-domains=discord.media"
      ] ++ cfg.tcpStrategy ++ [ exclArg ])
      ([
        "--filter-tcp=443" hostlistArg "--ip-id=zero"
      ] ++ cfg.tcpStrategy ++ [ exclArg ])
      ([
        "--filter-tcp=80,443" hostlistArg
      ] ++ cfg.tcpStrategy ++ [ exclArg ])
      [
        "--filter-udp=443"
        "--dpi-desync=fake" "--dpi-desync-repeats=6"
        "--dpi-desync-fake-quic=${quicFake}"
        exclArg
      ]
    ]
    ++ lib.optionals gameEnabled [
      ([
        "--filter-tcp=80,443,1024-65535" "--ipset=${gameFile}"
      ] ++ cfg.tcpStrategy ++ [ exclArg ])
      [
        "--filter-udp=1024-65535" "--ipset=${gameFile}"
        "--dpi-desync=fake" "--dpi-desync-autottl=2" "--dpi-desync-repeats=12"
        "--dpi-desync-any-protocol=1"
        "--dpi-desync-fake-unknown-udp=${quicFake}"
        "--dpi-desync-cutoff=n3"
        exclArg
      ]
    ];

  profiles =
    if cfg.strategy != null
    then (map (a: a ++ [ exclArg ]) cfg.extraTcpProfiles) ++ strategyProfiles
    else defaultProfiles;
in {
  options.my.zapret = {
    enable = lib.mkEnableOption "zapret DPI bypass";
    autoStart = lib.mkEnableOption "start zapret at boot";

    strategy = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "general_ALT";
      description = ''
        Strategy filename relative to strategiesDir. The file supplies nfqws
        profiles and can override the default nftables queue ports.
      '';
    };
    strategiesDir = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      example = lib.literalExpression ''"''${inputs.zapret-lists}/configurations"'';
      description = "Directory containing strategy files.";
    };
    binDir = lib.mkOption {
      type = lib.types.path;
      default = fakeDir;
      example = lib.literalExpression ''"''${inputs.zapret-lists}/bin"'';
      description = "Directory containing the payload files referenced under /opt/zapret/files/fake.";
    };
    listsDir = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      example = lib.literalExpression ''"''${inputs.zapret-lists}/lists"'';
      description = ''
        Directory containing the list files referenced under /opt/zapret/ipset.
        The module generates zapret-hosts-user*.txt and ipset-game.txt.
      '';
    };

    extraTcpProfiles = lib.mkOption {
      type = lib.types.listOf (lib.types.listOf lib.types.str);
      default = [];
      description = "Additional nfqws TCP profiles placed before the selected strategy's profiles. Include TCP and host filters. Host exclusions are added automatically.";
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
      description = "nfqws TCP desync arguments for the built-in profiles.";
    };
    hosts = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = defaultHosts;
      description = "Domains and subdomains eligible for DPI bypass.";
    };
    hostFiles = lib.mkOption {
      type = lib.types.listOf lib.types.path;
      default = [ ];
      example = [ ./hostlists/my-list.txt ];
      description = "Additional host lists to merge into the user host list, with one host per line.";
    };
    excludeNets = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "192.168.0.0/16" "10.0.0.0/8" ];
      description = "IPv4 networks in CIDR notation to exclude from packet processing.";
    };
    gameNets = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "104.16.0.0/12" ];
      description = ''
        IPv4 networks in CIDR notation for ipset-game.txt and the game queue
        rules on TCP and UDP ports 1024-65535. An empty list disables those
        queue rules and the built-in game profiles.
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
      description = "Domains and subdomains to exclude from DPI bypass.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [{
      assertion = cfg.strategy == null || cfg.strategiesDir != null;
      message = "my.zapret.strategy requires my.zapret.strategiesDir.";
    }];

    environment.systemPackages = [
      pkgs.zapret
      pkgs.nftables
      (pkgs.writeShellScriptBin "zapret-on" ''
        echo "Zapret on"
        exec sudo ${pkgs.systemd}/bin/systemctl start zapret
      '')
      (pkgs.writeShellScriptBin "zapret-off" ''
        echo "Zapret off"
        exec sudo ${pkgs.systemd}/bin/systemctl stop zapret
      '')
    ];

    systemd.services.zapret = {
      description = "Zapret DPI Bypass Service";
      after = [ "network.target" "nss-lookup.target" ];
      wants = [ "network.target" ];
      wantedBy = lib.optional cfg.autoStart "multi-user.target";

      path = [ pkgs.zapret pkgs.nftables pkgs.coreutils pkgs.kmod pkgs.procps ]
        ++ lib.optional mihomoEnabled pkgs.iproute2;

      preStart = ''
        ${pkgs.kmod}/bin/modprobe nf_conntrack 2>/dev/null || true
        ${pkgs.kmod}/bin/modprobe nft_queue 2>/dev/null || true
        ${pkgs.kmod}/bin/modprobe nft_ct 2>/dev/null || true

        # The nftables packet limits require conntrack accounting.
        ${pkgs.procps}/bin/sysctl -w net.netfilter.nf_conntrack_acct=1 >/dev/null || true

        mkdir -p ${hostsDir}
        cp ${hostListGeneral} ${hostsDir}/zapret-hosts-user.txt
        cp ${hostListExclude} ${hostsDir}/zapret-hosts-user-exclude.txt

        ${lib.optionalString mihomoEnabled ''
          # Route nfqws packets before Mihomo's TUN rules.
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
