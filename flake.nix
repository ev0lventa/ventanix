{
 inputs = {
  nixpkgs.url = "github:NixOs/nixpkgs/nixos-unstable";
  mango = {
   url = "github:mangowm/mango";
   inputs.nixpkgs.follows = "nixpkgs";
  };
  home-manager = {
   url = "github:nix-community/home-manager";
   inputs.nixpkgs.follows = "nixpkgs";
  };
  zapret-lists = {
    url = "github:Snowy-Fluffy/zapret.cfgs";
    flake = false;
  };
  stud = {
    url = "github:Studstrap/Stud";
    inputs.nixpkgs.follows = "nixpkgs";
  };
  nix-wpe-webkit = {
    url = "github:eval-exec/nix-wpe-webkit";
    inputs.nixpkgs.follows = "nixpkgs";
  };
  nix-flatpak = { 
    url = "github:gmodena/nix-flatpak/?ref=latest";
  };
 };

 outputs = { self, nixpkgs, mango, home-manager, nix-flatpak, ... }@inputs:
  let
   user = "venta";
   mkHost = hostname: nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    specialArgs = { inherit inputs user; };
    modules = [
     nix-flatpak.nixosModules.nix-flatpak
     ./modules/nixos/flatpak.nix
     ./hosts/${hostname}
     mango.nixosModules.mango
     home-manager.nixosModules.home-manager
     {
      home-manager = {
       useGlobalPkgs = true;
       useUserPackages = true;
       backupFileExtension = "bak";
       extraSpecialArgs = { inherit inputs user; };
       sharedModules = [ mango.hmModules.mango ];
       users.${user}.imports = [
        ./home/venta.nix
        ./hosts/${hostname}/home.nix
       ];
      };
     }
    ];
   };
  in {
   nixosConfigurations = {
    desktop = mkHost "desktop";
   };
  }; 
}
