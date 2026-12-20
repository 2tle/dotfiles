{ config, lib, pkgs, ... }:

let
  hyprland = config.programs.hyprland.package;
  appMenu = if lib.versionAtLeast hyprland.version "0.57"
    then lib.escapeShellArg ''hl.dsp.exec_cmd("/etc/xdg/wofi/app-menu")''
    else "exec /etc/xdg/wofi/app-menu";
  battery = config.stringju.waybar.battery.enable;
  trayFilter = lib.versionAtLeast pkgs.waybar.version "0.16";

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

    # Keep navigation and status separate, leaving the center free for Bongo Cat.
    environment.etc."xdg/waybar/config".text = builtins.toJSON ({
      layer = "top";
      position = "top";
      height = 48;
      fixed-center = false;
      spacing = 2;
      modules-left = [ "custom/appmenu" "hyprland/workspaces" ];
      modules-right = [ "tray" "custom/top-cpu" "custom/top-memory" "network" "pulseaudio" ]
        ++ lib.optional battery "battery"
        ++ [ "custom/ime" "custom/settings" "clock" ];

      "custom/appmenu" = {
        format = " ";
        tooltip-format = "앱 목록 열기  Super+D";
        on-click = "${hyprland}/bin/hyprctl dispatch ${appMenu}";
      };
      "hyprland/workspaces" = {
        disable-scroll = true;
        all-outputs = true;
        format = "{name}";
        persistent-workspaces."*" = 5;
      };
      "custom/top-cpu" = {
        exec = "/etc/xdg/waybar/top-usage cpu";
        return-type = "json";
        format = "{}";
        interval = 5;
        on-click = "${pkgs.kitty}/bin/kitty ${pkgs.procps}/bin/top -o %CPU";
      };
      "custom/top-memory" = {
        exec = "/etc/xdg/waybar/top-usage memory";
        return-type = "json";
        format = "{}";
        interval = 5;
        on-click = "${pkgs.kitty}/bin/kitty ${pkgs.procps}/bin/top -o %MEM";
      };
      tray = {
        icon-size = 17;
        spacing = 9;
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
        format = "{volume}%";
        format-muted = " ";
        scroll-step = 2;
        tooltip-format = "{desc}\n클릭으로 음량 조절, 휠로 2%씩 변경\n가운데 버튼으로 음소거 전환\n오른쪽 버튼으로 출력 장치 설정";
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
      "custom/settings" = {
        format = " ";
        tooltip-format = "환경설정 열기  Super+I";
        on-click = "/run/current-system/sw/bin/desktop-settings";
      };
      clock = {
        locale = "ko_KR.UTF-8";
        format = "{:%m/%d (%a)  %H:%M}";
        tooltip-format = "<b>{:%Y년 %m월}</b>\n<tt>{calendar}</tt>";
      };
    } // lib.optionalAttrs battery {
      battery = {
        format = "{capacity}%";
        format-charging = "{capacity}%";
        format-full = "{capacity}%";
        states = { warning = 30; critical = 15; };
        tooltip-format = "배터리 잔량 {capacity}%\n{timeTo}";
      };
    });

    environment.etc."xdg/waybar/style.css".text = ''
      @import url("file:///etc/xdg/stringju/controls.css");
      * {
        font-size: 13px;
        font-weight: 500;
        min-height: 0;
      }
      window#waybar { background: transparent; color: @ink; }
      .modules-left, .modules-right {
        margin: 6px 12px 4px;
        padding: 3px 5px;
        border-radius: 24px;
      }
      #tray, #clock { padding: 0 8px; }
      #workspaces button {
        min-width: 29px;
        border: none;
        padding: 0;
        margin: 0 1px;
        background: transparent;
        color: @secondary;
        box-shadow: none;
        text-shadow: none;
        border-radius: 16px;
      }
      #workspaces button, #custom-appmenu, #custom-top-cpu, #custom-top-memory,
      #network, #pulseaudio, #custom-ime, #custom-settings {
        transition: background-color 140ms ease-out, color 140ms ease-out;
      }
      #workspaces button.empty { color: #506177; }
      #workspaces button.active {
        background: @selected;
        color: #053e83;
        font-weight: 700;
      }
      #workspaces button.urgent { background: #a43736; color: white; }
      #custom-appmenu, #custom-settings, #custom-top-cpu, #custom-top-memory,
      #network, #pulseaudio, #battery {
        padding: 0 8px 0 29px;
        background-size: 16px 16px;
        background-position: 7px center;
        background-repeat: no-repeat;
        border-radius: 16px;
      }
      #custom-appmenu, #custom-settings, #pulseaudio.muted {
        min-width: 32px;
        padding: 0;
        background-position: center;
        background-size: 18px 18px;
      }
      #clock { font-weight: 600; padding: 0 10px 0 6px; }
      #custom-appmenu { background-image: url("/etc/xdg/waybar/icons/appmenu.svg"); }
      #custom-settings { background-image: url("/etc/xdg/waybar/icons/settings.svg"); }
      #custom-top-cpu, #custom-top-memory { color: @secondary; }
      #custom-top-cpu { background-image: url("/etc/xdg/waybar/icons/cpu.svg"); }
      #custom-top-memory { background-image: url("/etc/xdg/waybar/icons/memory.svg"); }
      #network {
        min-width: 26px;
        padding: 0 3px;
        background-size: 20px 20px;
        background-position: center;
        background-image: url("/etc/xdg/waybar/icons/wifi.svg");
      }
      #network.ethernet { background-image: url("/etc/xdg/waybar/icons/ethernet.svg"); }
      #network.disconnected, #network.disabled, #network.linked {
        background-image: url("/etc/xdg/waybar/icons/offline.svg");
      }
      #custom-ime {
        min-width: 21px;
        padding: 0 4px;
        color: #202b3a;
        font-size: 12px;
        font-weight: 700;
        border-radius: 16px;
      }
      #custom-ime.offline { color: #8793a3; }
      #pulseaudio { background-image: url("/etc/xdg/waybar/icons/volume.svg"); }
      #pulseaudio.muted { background-image: url("/etc/xdg/waybar/icons/muted.svg"); }
      ${lib.optionalString battery ''
      #battery { background-image: url("/etc/xdg/waybar/icons/battery.svg"); }
      #battery.charging {
        background-image: url("/etc/xdg/waybar/icons/battery-charging.svg");
        color: #21634c;
      }
      #battery.warning:not(.charging) { color: #8a5000; }
      #battery.critical:not(.charging) { color: #a43736; }
      ''}
      #workspaces button:hover, #custom-appmenu:hover, #custom-settings:hover,
      #custom-top-cpu:hover, #custom-top-memory:hover,
      #network:hover, #pulseaudio:hover, #custom-ime:hover {
        background-color: @hover;
        color: #153d68;
      }
      #workspaces button.active:hover { background-color: rgba(30, 117, 224, 0.26); }
      #workspaces button:active, #custom-appmenu:active, #custom-settings:active {
        background-color: rgba(30, 117, 224, 0.30);
      }
      tooltip {
        background: rgba(24, 36, 52, 0.96);
        border: 1px solid rgba(255, 255, 255, 0.24);
        border-radius: 14px;
      }
      tooltip label { color: #f5f8fc; padding: 6px 8px; }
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
