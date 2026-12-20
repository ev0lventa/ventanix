{ pkgs, ... }: {
 imports = [
  ../modules/home/mango
  ../modules/home/waybar
  ../modules/home/rofi
  ../modules/home/foot
  ../modules/home/matugen
  ../modules/home/zsh.nix
  ../modules/home/browser.nix
  ../modules/home/discord.nix
  ../modules/home/vscodium.nix
 ];

 home.packages = [
  pkgs.codex
  pkgs.opencode
 ];
 programs.ssh.matchBlocks."github.com" = {
   identityFile = "/run/secrets/github-ssh-key";
   identitiesOnly = true;
 };
 home.stateVersion = "26.05";
}
