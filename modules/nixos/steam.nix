{ pkgs, ... }: {
  programs.steam.enable = true;
  programs.steam.gamescopeSession.enable = true;

  #enviroment.systemPackages = with pkgs; [
  #  mangohud
  #];
}
