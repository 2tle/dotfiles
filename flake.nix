{
  description = "stringju's NixOS dotfiles";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixpkgs-node1.url = "github:NixOS/nixpkgs/nixos-26.11";
    bongocat.url = "github:saatvik333/wayland-bongocat";
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, nixpkgs-node1, bongocat, sops-nix, ... }:
    let
      system = "x86_64-linux";
      # Only the workstation and laptop use the graphical WARP overlay,
      # office printer and additional development tools.
      workstation = { pkgs, ... }: {
        imports = [
          ./modules/nixos/cloudflare-packages.nix
          ./modules/nixos/performance.nix
          ./modules/nixos/pi.nix
          ./modules/nixos/orca-ade.nix
        ];
        nixpkgs.config.allowUnfree = true;
        environment.systemPackages = with pkgs; [
          vim wget gh github-desktop vscode nodejs pnpm
        ];

        # Printing
        services.printing.enable = true;
        hardware.printers.ensurePrinters = [
          {
            name = "Samsung-K3300NR";
            description = "Samsung K3300NR";
            deviceUri = "ipp://115.145.150.183/ipp/print";
            model = "everywhere";
          }
        ];
      };
    in
    {
      nixosConfigurations = {
        stringju-node1 = nixpkgs-node1.lib.nixosSystem {
          inherit system;
          modules = [
            ./hosts/stringju-node1/configuration.nix
            bongocat.nixosModules.default
          ];
        };
        thinkpad-t14-gen2 = nixpkgs.lib.nixosSystem {
          inherit system;
          modules = [
            ./hosts/thinkpad-t14-gen2/configuration.nix
            workstation
            bongocat.nixosModules.default
          ];
        };
        stringju-work = nixpkgs.lib.nixosSystem {
          inherit system;
          modules = [
            ./hosts/stringju-work/configuration.nix
            workstation
            bongocat.nixosModules.default
            sops-nix.nixosModules.sops
          ];
        };
      };
    };
}
