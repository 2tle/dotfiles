{ pkgs, ... }:

{
  imports = [ ./hardware-configuration.nix ];

  # Register once with a Mesh node token on the machine. No subnet routing.
  services.cloudflare-warp.package = pkgs.cloudflare-warp.override { headless = true; };
  nixpkgs.config.allowUnfreePackages = [ "cloudflare-warp-headless" ];

  programs.virt-manager.enable = true;
  users.users.stringju.extraGroups = [ "libvirtd" ];
  virtualisation.libvirtd = {
    enable = true;
    sshProxy = false;
    qemu = {
      package = pkgs.qemu_kvm;
      runAsRoot = false;
      swtpm.enable = true;
    };
  };

  # Start libvirt's packaged NAT network after its XML has been installed.
  systemd.services.libvirtd-config.postStart = ''
    networks=/var/lib/libvirt/qemu/networks
    mkdir -p "$networks/autostart"
    ln -sfnT ../default.xml "$networks/autostart/default.xml"
  '';
  # Only guests on the private bridge need DNS and DHCP from the host.
  networking.firewall.interfaces.virbr0 = {
    allowedTCPPorts = [ 53 ];
    allowedUDPPorts = [ 53 67 ];
  };

  system.stateVersion = "26.11";
}
