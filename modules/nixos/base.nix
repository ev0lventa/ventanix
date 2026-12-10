{ pkgs, ... }: {
 environment.systemPackages = with pkgs; [
  vim
  git
  pavucontrol
  btop
  pfetch

  


  krita
 ]; 
}
