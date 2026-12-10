{ ... }: {
  networking.nameservers = [
    "9.9.9.9"
    "149.112.112.112"
  ];

  networking.dhcpcd.extraConfig = ''
    nohook resolv.conf
  '';
}
