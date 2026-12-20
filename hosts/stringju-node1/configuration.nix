{ pkgs, ... }:

{
  imports = [ ./hardware-configuration.nix ];

  # Register once with a Mesh node token on the machine. No subnet routing.
  services.cloudflare-warp.package = pkgs.cloudflare-warp.override { headless = true; };
  nixpkgs.config.allowUnfreePackages = [ "cloudflare-warp-headless" ];

  system.stateVersion = "26.11";
}
