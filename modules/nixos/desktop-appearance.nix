{ config, lib, pkgs, ... }:

let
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
  # Hyprland does not start XDG autostart entries on its own.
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
    serviceConfig.ExecStart = "${config.i18n.inputMethod.package}/bin/fcitx5";
  };

  environment.etc."xdg/waybar/config".text = ''
    {
      "layer": "top",
      "position": "top",
      "height": 38,
      "spacing": 6,
      "modules-left": ["custom/appmenu", "hyprland/workspaces"],
      "modules-center": [],
      "modules-right": ["custom/top-cpu", "custom/top-memory", "network", "pulseaudio", ${lib.optionalString config.stringju.waybar.battery.enable ''"battery", ''}"custom/ime", "custom/settings", "clock"],
      "custom/settings": {
        "format": " ",
        "tooltip": "환경설정 열기 (Super+I)",
        "on-click": "/run/current-system/sw/bin/desktop-settings"
      },
      "custom/appmenu": {
        "format": " ",
        "tooltip": "앱 목록 열기",
        "on-click": "${config.programs.hyprland.package}/bin/hyprctl dispatch exec /etc/xdg/wofi/app-menu"
      },
      "hyprland/workspaces": {
        "disable-scroll": true,
        "all-outputs": true,
        "format": "{name}",
        "persistent-workspaces": {"*": 5}
      },
      "custom/top-cpu": {
        "exec": "/etc/xdg/waybar/top-usage cpu",
        "return-type": "json",
        "format": "{}",
        "interval": 5,
        "tooltip": true
      },
      "custom/top-memory": {
        "exec": "/etc/xdg/waybar/top-usage memory",
        "return-type": "json",
        "format": "{}",
        "interval": 5,
        "tooltip": true
      },
      "network": {
        "format-wifi": " ",
        "format-ethernet": " ",
        "format-disconnected": " ",
        "tooltip-format-wifi": "{essid} · 신호 {signalStrength}% · 클릭: 네트워크 설정",
        "tooltip-format-ethernet": "유선 연결 · 클릭: 네트워크 설정",
        "tooltip-format-disconnected": "오프라인 · 클릭: 네트워크 설정",
        "on-click": "${pkgs.networkmanagerapplet}/bin/nm-connection-editor"
      },
      "pulseaudio": {
        "format": " ",
        "format-muted": " ",
        "tooltip-format": "음량 {volume}% · 클릭: 소리 조절 · 우클릭: 출력 장치 · 스크롤: 음량",
        "tooltip-format-muted": "음소거 · 클릭: 소리 조절 · 우클릭: 출력 장치",
        "on-click": "/run/current-system/sw/bin/desktop-volume",
        "on-click-right": "${pkgs.pavucontrol}/bin/pavucontrol"
      },
      ${lib.optionalString config.stringju.waybar.battery.enable ''
      "battery": {
        "format": "{capacity}%",
        "format-charging": "{capacity}%",
        "states": {"warning": 30, "critical": 15},
        "tooltip-format": "배터리 {capacity}%",
        "interval": 30
      },
      ''}
      "custom/ime": {
        "exec": "/etc/xdg/waybar/ime-status",
        "return-type": "json",
        "format": "{text}",
        "interval": 1,
        "on-click": "${config.i18n.inputMethod.package}/bin/fcitx5-remote -t",
        "on-click-right": "${pkgs.kdePackages.fcitx5-configtool}/bin/fcitx5-configtool"
      },
      "clock": {
        "format": "{:%m월 %d일  %a  %H:%M}",
        "tooltip": false
      }
    }
  '';
  environment.etc."xdg/waybar/style.css".text = ''
    * {
      font-family: "Pretendard JP", "Noto Sans CJK KR", sans-serif;
      font-size: 13px;
      min-height: 0;
      border: none;
    }
    window#waybar {
      background: rgba(247, 248, 250, 0.94);
      color: #202b3a;
    }
    .modules-left, .modules-right {
      background: transparent;
      border-radius: 10px;
    }
    .modules-left { padding-left: 10px; }
    .modules-right { padding-right: 12px; }
    #custom-appmenu {
      min-width: 18px;
      padding: 0 10px;
      background-image: url("/etc/xdg/waybar/icons/appmenu.svg");
      background-size: 20px 20px;
      background-position: center;
      background-repeat: no-repeat;
    }
    #custom-appmenu:hover, #workspaces button:hover,
    #custom-top-cpu:hover, #custom-top-memory:hover,
    #network:hover, #pulseaudio:hover, #custom-ime:hover, #custom-settings:hover, #clock:hover {
      background-color: #e8eef6;
    }
    #workspaces button {
      color: #526175;
      padding: 0 11px;
      border-radius: 8px;
    }
    #workspaces button.active {
      color: #173d69;
      background: #dce9fa;
      font-weight: 700;
    }
    #custom-top-cpu, #custom-top-memory {
      padding: 0 6px 0 27px;
      color: #334b68;
      font-size: 12px;
      font-weight: 600;
      background-size: 20px 20px;
      background-position: 3px center;
      background-repeat: no-repeat;
    }
    #custom-top-cpu { background-image: url("/etc/xdg/waybar/icons/cpu.svg"); }
    #custom-top-memory { background-image: url("/etc/xdg/waybar/icons/memory.svg"); }
    #network, #pulseaudio {
      min-width: 26px;
      padding: 0 3px;
      background-size: 20px 20px;
      background-position: center;
      background-repeat: no-repeat;
    }
    #network { background-image: url("/etc/xdg/waybar/icons/wifi.svg"); }
    #network.ethernet { background-image: url("/etc/xdg/waybar/icons/ethernet.svg"); }
    #network.disconnected { background-image: url("/etc/xdg/waybar/icons/offline.svg"); }
    #pulseaudio { background-image: url("/etc/xdg/waybar/icons/volume.svg"); }
    #pulseaudio.muted { background-image: url("/etc/xdg/waybar/icons/muted.svg"); }
    #custom-ime {
      min-width: 21px;
      padding: 0 4px;
      color: #202b3a;
      font-size: 12px;
      font-weight: 700;
    }
    #custom-ime.offline { color: #8793a3; }
    ${lib.optionalString config.stringju.waybar.battery.enable ''
    #battery {
      padding: 0 8px 0 28px;
      background-image: url("/etc/xdg/waybar/icons/battery.svg");
      background-size: 18px 18px;
      background-position: 7px center;
      background-repeat: no-repeat;
      font-weight: 600;
    }
    #battery.charging { background-image: url("/etc/xdg/waybar/icons/battery-charging.svg"); }
    #battery.warning { color: #a06a13; }
    #battery.critical { color: #b44040; }
    #battery:hover { background-color: #e8eef6; }
    ''}
    #custom-settings {
      min-width: 26px;
      padding: 0 3px;
      background-image: url("/etc/xdg/waybar/icons/settings.svg");
      background-size: 20px 20px;
      background-position: center;
      background-repeat: no-repeat;
    }
    #clock { padding: 0 12px; }
    #clock { color: #202b3a; font-weight: 600; }
    tooltip {
      background: #20232a;
      color: #f4f5f7;
      border: 1px solid rgba(255, 255, 255, 0.18);
      border-radius: 6px;
    }
  '';
  systemd.user.services.waybar = {
    description = "Waybar top panel";
    # /etc symlink updates alone do not change the unit: restart the panel
    # on switch so it cannot retain an outdated app-menu click command.
    restartTriggers = [
      config.environment.etc."xdg/waybar/config".source
      config.environment.etc."xdg/waybar/style.css".source
    ];
    # Keep system commands available to the panel and its modules.
    path = [ "/run/current-system/sw" ];
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    serviceConfig = {
      Type = "exec";
      ExecStart = "${pkgs.waybar}/bin/waybar";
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
