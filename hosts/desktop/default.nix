{ inputs, user, pkgs, ... }: {
 imports = [
  ./hardware-configuration.nix
  ../../modules/nixos/nix.nix
  ../../modules/nixos/mango.nix
  ../../modules/nixos/ly.nix
  ../../modules/nixos/nvidia.nix
  ../../modules/nixos/steam.nix 
  #../../modules/nixos/stud.nix
  ../../modules/nixos/flatpak.nix

  ../../modules/nixos/base.nix

  ../../modules/nixos/mihomo.nix
  ../../modules/nixos/zapret.nix
  ../../modules/nixos/firewall.nix
  ../../modules/nixos/net.nix
 ];

 networking.hostName = "desktop";
  
 my.mihomo = {
  enable = true;
  autoStart = false;
 };

 my.zapret = {
  enable = true;
  hostFiles = [ "${inputs.zapret-lists}/lists/list-ultimate.txt" ];
 };

 boot.loader.systemd-boot.enable = true;
 boot.loader.efi.canTouchEfiVariables = true; 
 boot.kernelPackages = pkgs.linuxPackages_latest;
 
 time.timeZone = "Europe/Moscow";


 security.rtkit.enable = true;
 services.pipewire = {
   enable = true; # if not already enabled
   alsa.enable = true;
   alsa.support32Bit = true;
   pulse.enable = true;
   # If you want to use JACK applications, uncomment the following
   #jack.enable = true;
 };
 
 users.users.${user} = {
  isNormalUser = true;
  description = "alex fischer";
  extraGroups = [ "networkmanager" "wheel" ];
 };

 system.stateVersion = "26.05";
}
