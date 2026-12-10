{ ... }: {
 nix.settings.experimental-features = [
  "nix-command"
  "flakes"
 ];
 nixpkgs.config.allowUnfree = true;
 
 programs.nh = {
  enable = true;
  clean = {
   enable = true;
   dates = "weekly";
   extraArgs = "--keep 10";
  };
 };
}
