{ config, pkgs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../modules/nixos/common.nix
  ];

  networking.hostName = "stringju-work";

  # Keep sops tooling available for this machine's local workflows.
  sops.age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
  environment.systemPackages = with pkgs; [ sops age ssh-to-age ];

  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  boot.kernel.sysctl = {
    "net.ipv4.ip_forward" = 1;
  };

  networking.nftables = {
    enable = true;
    # Reload only NixOS-managed tables so libvirt's NAT rules survive.
    tables = {
      public-ingress = {
        family = "ip";
        content = ''
          # Conntrack runs before priority -10. Keep replies to connections
          # initiated by this machine through its public address.
          chain input {
            type filter hook input priority -10; policy accept;
            iifname != "lo" ip daddr 115.145.150.233 ct state != { established, related } drop
          }
        '';
      };
      warp-forward = {
        family = "ip";
        content = ''
          # Only forwarded WARP traffic needs this masquerade rule.
          chain postrouting {
            type nat hook postrouting priority srcnat; policy accept;
            iifname "CloudflareWARP" oifname "enp2s0" masquerade
          }
        '';
      };
    };
  };

  # WARP is the only trusted ingress interface. The public-ingress chain above
  # drops unsolicited IPv4 input (including ping) to the public address, even
  # if another service later opens a port in the standard NixOS firewall.
  networking.firewall = {
    enable = true;
    trustedInterfaces = [ "CloudflareWARP" ];
    allowPing = false;
    allowedTCPPorts = [ ];
    allowedUDPPorts = [ ];
    # Allow only libvirt DNS and DHCP on the private guest bridge.
    interfaces.virbr0 = {
      allowedTCPPorts = [ 53 ];
      allowedUDPPorts = [ 53 67 ];
    };
  };

  # Local KVM guests managed through the system libvirt connection.
  programs.virt-manager.enable = true;
  virtualisation.libvirtd = {
    enable = true;
    sshProxy = false;
    qemu = {
      package = pkgs.qemu_kvm;
      runAsRoot = false;
      swtpm.enable = true;
    };
  };
  systemd.services.libvirtd.after = [ "nftables.service" ];
  # NixOS copies the packaged default NAT network before this runs.
  systemd.services.libvirtd-config.postStart = ''
    networks=/var/lib/libvirt/qemu/networks
    mkdir -p "$networks/autostart"
    ln -sfnT ../default.xml "$networks/autostart/default.xml"
  '';

  # SSH is reachable only through the trusted Cloudflare WARP interface above.
  services.openssh = {
    enable = true;
    openFirewall = false;
    settings = {
      PasswordAuthentication = true;
      KbdInteractiveAuthentication = true;
      PermitRootLogin = "no";
    };
  };

  # Keep the Orca daemon and its terminal scopes in this user's session even
  # when nobody is logged into the graphical desktop.
  users.users.stringju.linger = true;

  systemd.services.orca-serve = {
    description = "Orca remote server over Cloudflare WARP";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" "cloudflare-warp.service" ];
    after = [ "network-online.target" "cloudflare-warp.service" ];
    startLimitIntervalSec = 300;
    startLimitBurst = 10;
    serviceConfig = {
      Type = "simple";
      User = "stringju";
      WorkingDirectory = "/home/stringju";
      Environment = "LIBGL_ALWAYS_SOFTWARE=1";
      KillMode = "mixed";
      Restart = "on-failure";
      RestartPreventExitStatus = 3; # Existing desktop instance owns the profile.
      RestartSec = 10;
      ExecStart = pkgs.writeShellScript "orca-serve" ''
        set -eu
        # WARP can connect after network-online; advertise its current address,
        # not a public IP or localhost. Never expose Orca on the public NIC.
        for attempt in $(${pkgs.coreutils}/bin/seq 1 60); do
          address="$(${pkgs.iproute2}/bin/ip -4 -o addr show dev CloudflareWARP 2>/dev/null | ${pkgs.gawk}/bin/awk '{ split($4, parts, "/"); print parts[1]; exit }')"
          if [ -n "$address" ]; then
            exec ${config.system.path}/bin/orca-ade serve --port 6768 --pairing-address "$address"
          fi
          ${pkgs.coreutils}/bin/sleep 5
        done
        echo "Orca: Cloudflare WARP address unavailable" >&2
        exit 1
      '';
    };
  };

  # This profile matches any wired NIC. If the PC has more than one, set
  # connection."interface-name" to the intended interface before applying.
  networking.networkmanager.ensureProfiles.profiles.stringju-work-wired = {
    connection = {
      id = "stringju-work-wired";
      type = "ethernet";
      autoconnect = "true";
      autoconnect-priority = "100";
    };
    ipv4 = {
      method = "manual";
      address1 = "115.145.150.233/24";
      gateway = "115.145.150.1";
      # /32 does not include the gateway: mark the route as on-link.
      dns = "8.8.8.8;";
      ignore-auto-dns = "true";
      dns-priority = "-10000";
    };
    ipv6 = {
      method = "auto";
      ignore-auto-dns = "true";
    };
  };

  # Keep bootloader and disk-specific settings in hardware-configuration.nix
  # (or add them here after checking the actual machine).
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  users.users.stringju.extraGroups = [ "libvirtd" ];

  # Installs warp-cli and keeps the WARP daemon available at boot. Device
  # registration is intentionally local state under /var/lib/cloudflare-warp.
  services.cloudflare-warp = {
    enable = true;
    openFirewall = false;
  };

}
