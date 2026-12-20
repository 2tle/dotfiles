{ pkgs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../modules/nixos/common.nix
  ];

  networking.hostName = "stringju-node1";
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  programs.nh.flake = "/home/stringju/dotfiles";
  services.displayManager.defaultSession = "hyprland-uwsm";

  # Register once with a Mesh node token on the machine. No subnet routing.
  services.cloudflare-warp = {
    enable = true;
    package = pkgs.cloudflare-warp.override { headless = true; };
    openFirewall = false;
  };

  nixpkgs.config.allowUnfreePackages = [ "cloudflare-warp-headless" "discord" "discord-unwrapped" "google-chrome" ];
  environment.systemPackages = [ pkgs.codex ];

  system.stateVersion = "26.11";
}
