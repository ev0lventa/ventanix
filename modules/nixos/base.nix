{ pkgs, ... }: {
 environment.systemPackages = with pkgs; [
  vim
  git
  age
  sops
  jq
  pavucontrol
  btop
  pfetch
  dig
  slurp
  grim
  wl-clipboard
 ]; 
}
