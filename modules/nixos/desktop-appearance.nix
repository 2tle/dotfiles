{ config, lib, pkgs, ... }:

let
  menus = import ./waybar-menus.nix { inherit config lib pkgs; };
  battery = config.stringju.waybar.battery.enable;
  trayFilter = lib.versionAtLeast pkgs.waybar.version "0.16";

  # Anchor drop-downs to the bottom of the menu bar, even for clicks at y=0.
  waybar = pkgs.waybar.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./waybar-menubar.patch ];
  });

  # hyprpaper's contain mode uses a black canvas by default.
  hyprpaperWhite = pkgs.hyprpaper.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace src/ui/UI.cpp \
        --replace-fail 'CHyprColor{0xFF000000}' 'CHyprColor{0xFFFFFFFF}'
    '';
  });
in
{
  # Enabled only by hosts with a battery (currently the ThinkPad).
  options.stringju.waybar.battery.enable = lib.mkEnableOption "a Waybar battery percentage";

  config = {
    environment.systemPackages = [ waybar ];
    # Older Waybar builds lack tray filtering. Hide only the two indicators
    # at their source, keeping the NM secret agent and Fcitx input active.
    programs.dconf = lib.mkIf (!trayFilter) {
      enable = true;
      profiles.user.databases = [ {
        settings."org/gnome/nm-applet".show-applet = false;
      } ];
    };
    # On those builds, only the service below passes the tray-disable flag.
    environment.etc."xdg/autostart/org.fcitx.Fcitx5.desktop" = lib.mkIf (!trayFilter) {
      text = ''
        [Desktop Entry]
        Type=Application
        Name=Fcitx 5
        Hidden=true
      '';
    };
    i18n.inputMethod.fcitx5.settings.inputMethod = {
      GroupOrder."0" = "Default";
      "Groups/0" = {
        Name = "Default";
        "Default Layout" = "us";
        DefaultIM = "hangul";
      };
      "Groups/0/Items/0".Name = "keyboard-us";
      "Groups/0/Items/1" = {
        Name = "hangul";
        Layout = "us";
      };
    };
    systemd.user.services.fcitx5 = {
      description = "Fcitx5 input method";
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      serviceConfig.ExecStart = "${config.i18n.inputMethod.package}/bin/fcitx5"
        + lib.optionalString (!trayFilter) " --disable notificationitem";
    };

    environment.etc."xdg/waybar/config".text = builtins.toJSON (menus // {
      layer = "top";
      position = "top";
      height = 28;
      fixed-center = false;
      spacing = 0;
      modules-left = [
        "custom/apple" "hyprland/window" "custom/file" "custom/edit"
        "custom/view" "custom/go" "custom/window" "custom/help"
      ];
      modules-right = [ "tray" "pulseaudio" "custom/ime" ]
        ++ lib.optional battery "battery"
        ++ [ "network" "custom/spotlight" "custom/control" "clock" ];

      tray = {
        icon-size = 16;
        spacing = 13;
      } // lib.optionalAttrs trayFilter {
        ignore-list = [ "nm-applet" "NetworkManager Applet" "fcitx" "Fcitx" ];
      };
      network = {
        format = " ";
        tooltip-format-wifi = "{essid} · 신호 {signalStrength}% · 클릭하여 네트워크 설정 열기";
        tooltip-format-ethernet = "유선 연결 · 클릭하여 네트워크 설정 열기";
        tooltip-format-disconnected = "오프라인 · 클릭하여 네트워크 설정 열기";
        tooltip-format-disabled = "Wi-Fi 꺼짐 · 클릭하여 네트워크 설정 열기";
        on-click = "${pkgs.networkmanagerapplet}/bin/nm-connection-editor";
      };
      pulseaudio = {
        format = " ";
        scroll-step = 2;
        tooltip-format = "{desc} · {volume}%\n클릭으로 음량 조절, 휠로 2%씩 변경\n가운데 버튼으로 음소거 전환\n오른쪽 버튼으로 출력 장치 설정";
        on-click = "/run/current-system/sw/bin/desktop-volume";
        on-click-middle = "${pkgs.wireplumber}/bin/wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle";
        on-click-right = "${pkgs.pavucontrol}/bin/pavucontrol";
      };
      "custom/ime" = {
        exec = "/etc/xdg/waybar/ime-status";
        return-type = "json";
        format = "{}";
        interval = 1;
        on-click = "${config.i18n.inputMethod.package}/bin/fcitx5-remote -t";
        on-click-right = "${config.i18n.inputMethod.package}/bin/fcitx5-configtool";
      };
      clock = {
        locale = "ko_KR.UTF-8";
        format = "{:L%b %e일 (%a)  %p %I:%M}";
        tooltip-format = "<b>{:L%Y년 %B}</b>\n<tt>{calendar}</tt>";
        on-click = "${pkgs.dunst}/bin/dunstctl history-pop";
      };
    } // lib.optionalAttrs battery {
      battery = {
        format = "{capacity}%";
        states = { warning = 30; critical = 15; };
        tooltip-format = "배터리 잔량 {capacity}%\n{timeTo}";
      };
    });

    environment.etc."xdg/waybar/style.css".text = ''
      @import url("file:///etc/xdg/stringju/controls.css");
      * {
        font-size: 13.5px;
        font-weight: 500;
        min-height: 0;
      }
      /* The four wallpapers have a white upper edge. Let it show through. */
      window#waybar { background: transparent; color: #161616; }
      .modules-left { margin-left: 6px; }
      .modules-right { margin-right: 9px; }
      .modules-left .module, .modules-right .module {
        margin: 2px 0;
        border-radius: 12px;
        transition: background-color 100ms ease-out;
      }
      .modules-left .module { padding: 0 10px; }
      #window, #window label { font-weight: 700; }
      #custom-apple, #pulseaudio, #network, #custom-spotlight, #custom-control, #custom-ime {
        min-width: 33px;
        padding: 0;
        background-repeat: no-repeat;
        background-position: center;
      }
      #custom-apple {
        min-width: 37px;
        background-image: url("/etc/xdg/waybar/icons/apple.svg");
      }
      #tray { padding: 0 7px; }
      #pulseaudio { background-image: url("/etc/xdg/waybar/icons/volume.svg"); }
      #pulseaudio.muted { background-image: url("/etc/xdg/waybar/icons/muted.svg"); }
      #custom-ime {
        color: white;
        font-weight: 700;
        font-size: 11px;
        background-image: url("/etc/xdg/waybar/icons/input.svg");
      }
      #custom-ime.offline { opacity: 0.55; }
      #network {
        background-image: url("/etc/xdg/waybar/icons/wifi.svg");
      }
      #network.ethernet { background-image: url("/etc/xdg/waybar/icons/ethernet.svg"); }
      #network.disconnected, #network.disabled, #network.linked {
        background-image: url("/etc/xdg/waybar/icons/offline.svg");
      }
      #custom-spotlight { background-image: url("/etc/xdg/waybar/icons/spotlight.svg"); }
      #custom-control { background-image: url("/etc/xdg/waybar/icons/control.svg"); }
      #clock { padding: 0 9px 0 8px; }
      ${lib.optionalString battery ''
      #battery {
        font-size: 12px;
        padding: 0 30px 0 6px;
        margin-right: 5px;
        background-image: url("/etc/xdg/waybar/icons/battery.svg");
        background-repeat: no-repeat;
        background-position: right center;
      }
      #battery.charging { background-image: url("/etc/xdg/waybar/icons/battery-charging.svg"); }
      #battery.warning:not(.charging) { color: #8a5000; }
      #battery.critical:not(.charging) { color: #bb2126; }
      ''}
      .modules-left .module:hover, .modules-right .module:hover {
        background-color: rgba(0, 0, 0, 0.10);
      }
      *:checked .module { background-color: rgba(0, 0, 0, 0.15); }
      window.popup, window.popup decoration {
        background-color: transparent;
        border: none;
        box-shadow: none;
      }
      window.popup decoration {
        border-radius: 13px;
        box-shadow: 0 5px 14px rgba(0, 0, 0, 0.19);
      }
      menu {
        padding: 5px;
        border-radius: 13px;
        border: 1px solid rgba(0, 0, 0, 0.14);
        background: rgba(249, 249, 250, 0.96);
        color: #181818;
      }
      menuitem {
        min-width: 180px;
        padding: 4px 9px;
        border-radius: 8px;
      }
      menuitem:hover { background: #087aff; }
      menuitem:hover label { color: white; }
      menu separator { margin: 4px 8px; background: rgba(0, 0, 0, 0.14); min-height: 1px; }
      tooltip {
        background: rgba(30, 30, 32, 0.96);
        border: 1px solid rgba(255, 255, 255, 0.2);
        border-radius: 10px;
      }
      tooltip label { color: white; padding: 5px 7px; }
    '';

    systemd.user.services.waybar = {
      description = "Waybar top panel";
      # /etc symlink updates alone do not change the unit: restart the panel
      # on switch so it cannot retain an outdated app-menu click command.
      restartTriggers = [
        config.environment.etc."xdg/stringju/controls.css".source
        config.environment.etc."xdg/waybar/config".source
        config.environment.etc."xdg/waybar/style.css".source
        config.environment.etc."xdg/waybar/top-usage".source
        config.environment.etc."xdg/waybar/ime-status".source
      ];
      # Keep system commands available to the panel and its modules.
      path = [ "/run/current-system/sw" ];
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      serviceConfig = {
        Type = "exec";
        ExecStart = "${waybar}/bin/waybar";
        Restart = "on-failure";
        RestartSec = 2;
      };
    };

    environment.etc."xdg/hypr/hyprpaper.conf".text = ''
      splash = false

      wallpaper {
        monitor =
        path = ${../../background}
        fit_mode = contain
        timeout = 60
        order = default
      }
    '';
    systemd.user.services.stringju-wallpaper = {
      description = "Rotate wallpapers with hyprpaper";
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      serviceConfig = {
        ExecStart = "${hyprpaperWhite}/bin/hyprpaper --config /etc/xdg/hypr/hyprpaper.conf";
        Restart = "on-failure";
        RestartSec = 3;
      };
    };
  };
}
