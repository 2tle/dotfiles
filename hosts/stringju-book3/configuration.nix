{ pkgs, ... }:

{
  imports = [ ./hardware-configuration.nix ];

  # Use the graphical WARP client with interactive enrollment.
  nixpkgs.config.allowUnfreePackages = [ "cloudflare-warp" ];
  stringju.batteryDevice = "BAT1";
  services.printing.enable = true;

  environment.systemPackages = with pkgs; [
    # Samsung pen, drawing and input tools
    rnote krita libwacom libinput wev evtest
    vim wget kdePackages.kate
  ];

  system.stateVersion = "26.11";
}
