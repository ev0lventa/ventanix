{ config, inputs, user, pkgs, ... }: {
 imports = [
  ./hardware-configuration.nix
  ../../modules/nixos/nix.nix
  ../../modules/nixos/mango.nix
  ../../modules/nixos/ly.nix
  ../../modules/nixos/nvidia.nix
  ../../modules/nixos/steam.nix 
  inputs.nix-flatpak.nixosModules.nix-flatpak
  ../../modules/nixos/flatpak.nix

  ../../modules/nixos/base.nix

  ../../modules/nixos/mihomo.nix
  ../../modules/nixos/zapret.nix
  ../../modules/nixos/firewall.nix
  ../../modules/nixos/net.nix
 ];

 networking.hostName = "desktop";

 hardware.opentabletdriver.enable = true;
 programs.gpu-screen-recorder.ui.enable = true;
 programs.thunar.enable = true;

 sops = {
   defaultSopsFile = ../../secrets/personal.yaml;
   age.keyFile = "/var/lib/sops-nix/key.txt";
   secrets."mihomo-subscriptions".mode = "0400";
   secrets."github-ssh-key" = {
     owner = user;
     mode = "0400";
   };
 };
 my.mihomo.subscriptionFile = config.sops.secrets."mihomo-subscriptions".path;
  
 my.mihomo = {
  enable = true;
  autoStart = true;
 };

 my.zapret = {
   enable = true;
   autoStart = false;
   hostFiles = [ "${inputs.zapret-lists}/lists/list-ultimate.txt" ];

   strategiesDir = "${inputs.zapret-lists}/configurations";
   binDir        = "${inputs.zapret-lists}/bin";
   listsDir      = "${inputs.zapret-lists}/lists";
   strategy      = "general_ALT";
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
 
 programs.zsh.enable = true;

 users.users.${user} = {
  isNormalUser = true;
  shell = pkgs.zsh;
  description = "alex fischer";
  extraGroups = [ "networkmanager" "wheel" ];
 };

 system.stateVersion = "26.05";
}
