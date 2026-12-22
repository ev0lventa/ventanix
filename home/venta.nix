{ pkgs, ... }: {
 imports = [
  ../modules/home/mango
  ../modules/home/waybar
  ../modules/home/rofi
  ../modules/home/mako
  ../modules/home/cliphist.nix
  ../modules/home/foot
  ../modules/home/matugen
  ../modules/home/zsh.nix
  ../modules/home/browser.nix
  ../modules/home/discord.nix
  ../modules/home/nvf.nix
 ];

 home.packages = [
  pkgs.codex
  pkgs.krita
 ];
 programs.yazi.enable = true;
 programs.ssh.matchBlocks."github.com" = {
   identityFile = "/run/secrets/github-ssh-key";
   identitiesOnly = true;
 };
 home.stateVersion = "26.05";
}
