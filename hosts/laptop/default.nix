{ config, inputs, lib, user, pkgs, ... }: {
 imports = [
  ../../modules/nixos/nix.nix
  ../../modules/nixos/mango.nix
  ../../modules/nixos/ly.nix

  ../../modules/nixos/base.nix

  ../../modules/nixos/mihomo.nix
  ../../modules/nixos/zapret.nix
  ../../modules/nixos/firewall.nix
  ../../modules/nixos/net.nix
 ] ++ lib.optional (builtins.pathExists ./hardware-configuration.nix) ./hardware-configuration.nix;

 assertions = [{
  assertion = builtins.pathExists ./hardware-configuration.nix;
  message = "Generate hosts/laptop/hardware-configuration.nix on the ThinkPad using the installation guide.";
 }];

 networking.hostName = "laptop";
 networking.networkmanager.enable = true;

 hardware.enableRedistributableFirmware = true;
 hardware.cpu.intel.updateMicrocode = true;
 hardware.graphics = {
  enable = true;
  extraPackages = [ pkgs.intel-media-driver ];
 };

 services.tlp = {
  enable = true;
  settings = {
   START_CHARGE_THRESH_BAT0 = 75;
   STOP_CHARGE_THRESH_BAT0 = 80;
   START_CHARGE_THRESH_BAT1 = 75;
   STOP_CHARGE_THRESH_BAT1 = 80;
  };
 };

 services.logind.settings.Login = {
  HandleLidSwitch = "suspend";
  HandleLidSwitchExternalPower = "suspend";
  HandleLidSwitchDocked = "ignore";
 };

 environment.systemPackages = [ pkgs.brightnessctl ];
 services.udev.packages = [ pkgs.brightnessctl ];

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
 boot.kernelModules = [ "coretemp" ];

 time.timeZone = "Europe/Moscow";

 security.rtkit.enable = true;
 services.pipewire = {
   enable = true;
   alsa.enable = true;
   alsa.support32Bit = true;
   pulse.enable = true;
 };

 programs.zsh.enable = true;

 users.users.${user} = {
  isNormalUser = true;
  shell = pkgs.zsh;
  description = "alex fischer";
  extraGroups = [ "networkmanager" "video" "wheel" ];
 };

 system.stateVersion = "26.05";
}
