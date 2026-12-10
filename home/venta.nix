{ ... }: {
 imports = [
  ../modules/home/mango
  ../modules/home/waybar
  ../modules/home/rofi
  ../modules/home/foot

  #../modules/home/stud.nix
  ../modules/home/browser.nix
  ../modules/home/discord.nix
  ../modules/home/vscodium.nix
  # ../modules/home/flclashx.nix
  # ../modules/home/waybar.nix
 ];

 home.stateVersion = "26.05";
}
