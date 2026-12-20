{
  description = "stringju's NixOS dotfiles";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    bongocat.url = "github:saatvik333/wayland-bongocat";
  };

  outputs = { nixpkgs, bongocat, ... }: {
    nixosConfigurations = nixpkgs.lib.genAttrs [
      "stringju-node1"
      "stringju-book3"
    ] (hostName: nixpkgs.lib.nixosSystem {
      modules = [
        bongocat.nixosModules.default
        ./modules/nixos/common.nix
        ./hosts/${hostName}/configuration.nix
        { networking.hostName = hostName; }
      ];
    });
  };
}
