{ lib, pkgs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../modules/nixos/common.nix
  ];

  networking.hostName = "thinkpad-t14-gen2";

  environment.systemPackages = [ pkgs.zoom-us ];

  # Only the laptop shows battery percentage in Waybar.
  stringju.waybar.battery.enable = true;
  environment.etc."xdg/waybar/icons/battery.svg".text = ''
    <svg xmlns="http://www.w3.org/2000/svg" width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="#161616" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">
      <rect x="2" y="6" width="18" height="12" rx="2.5"/><path d="M22 10v4M5.5 9.5h9v5h-9z" fill="#161616" stroke="none"/>
    </svg>
  '';
  environment.etc."xdg/waybar/icons/battery-charging.svg".text = ''
    <svg xmlns="http://www.w3.org/2000/svg" width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="#161616" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">
      <rect x="2" y="6" width="18" height="12" rx="2.5"/><path d="M22 10v4M12.5 8l-4 5h3l-1 3 4-5h-3z" fill="#161616" stroke="none"/>
    </svg>
  '';

  # Use 100% scale on the built-in display.
  # External displays keep their automatic settings.
  environment.etc."xdg/hypr/hyprland.conf".text = lib.mkAfter ''
    monitor = eDP-1, preferred, auto, 1
    device {
      name = synps/2-synaptics-touchpad
      sensitivity = 0.6
    }
  '';

  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # Client only: no forwarding, NAT, trusted WARP ingress or server ports.
  services.cloudflare-warp = {
    enable = true;
    openFirewall = false;
  };

  # Install the graphical Orca client; do not start orca-serve.
  programs.orca-ade.desktopEntry = true;

  # Bootloader
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
}
