{ ... }: {
  imports = [ 
    ./binds.nix 
    ./input.nix 
    ./env.nix
    ./layout.nix
  ];

  wayland.windowManager.mango.enable = true;
}
