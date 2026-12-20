{ config, lib, pkgs, ... }:

let
  bongocatFollowFocus = import ./bongocat-follow-focus.nix {
    inherit pkgs;
    bongocatPackage = config.programs.wayland-bongocat.package;
  };
  # Hyprland 0.57 only reads Lua. Keep the same settings on the 26.05 hosts.
  useLua = lib.versionAtLeast config.programs.hyprland.package.version "0.57";
  hyprSettings = {
    "input:kb_options" = "korean:ralt_hangul";
    "misc:focus_on_activate" = true;
    "general:border_size" = 1;
    "general:gaps_in" = 7;
    "general:gaps_out" = 14;
    "general:col.active_border" = "rgba(8aa8ccff)";
    "general:col.inactive_border" = "rgba(cbd5e1bb)";
    "decoration:rounding" = 14;
    "decoration:blur:enabled" = true;
    "decoration:blur:size" = 6;
    "decoration:blur:passes" = 3;
    "decoration:blur:vibrancy" = 0.16;
    "decoration:shadow:enabled" = true;
    "decoration:shadow:range" = 12;
    "decoration:shadow:render_power" = 2;
    "decoration:shadow:color" = "rgba(202b3a24)";
  };
  launchers = {
    Return = "kitty";
    E = "kitty -e mc";
    D = "/etc/xdg/rofi/launchpad";
    I = "desktop-settings";
  };
  # Rofi adds its own share directory to XDG_DATA_DIRS. Don't list its
  # private helper entries, which refer to binaries outside the user's PATH.
  launchpadRofi = pkgs.rofi.overrideAttrs (old: {
    buildCommand = old.buildCommand + ''
      rm "$out/share/applications/rofi.desktop" "$out/share/applications/rofi-theme-selector.desktop"
    '';
  });
  cozyPawsCursors = pkgs.runCommand "cozypaws-cursors" { nativeBuildInputs = [ pkgs.unzip ]; } ''
    unzip -q ${../../resources/CozyPaws-Hyprland-Full-PureSVG.zip} -d unpacked
    mkdir -p $out/share/icons
    cp -r unpacked/CozyPaws-Cursors/CozyPaws \
      unpacked/CozyPaws-Cursors/CozyPaws-XCursor $out/share/icons/
  '';
  desktopSettings = pkgs.writeShellScriptBin "desktop-settings" ''
    set -euo pipefail
    choice="$(${pkgs.coreutils}/bin/printf '%s\n' \
      '네트워크' '소리 및 출력 장치' '디스플레이' '외관' '키보드 및 한글 입력' \
      | ${pkgs.wofi}/bin/wofi --show dmenu --prompt '환경설정' --width 400 --height 330 --style /etc/xdg/wofi/style.css)" || exit 0
    case "$choice" in
      '네트워크') exec ${pkgs.networkmanagerapplet}/bin/nm-connection-editor ;;
      '소리 및 출력 장치') exec ${pkgs.pavucontrol}/bin/pavucontrol ;;
      '디스플레이') exec ${pkgs.wdisplays}/bin/wdisplays ;;
      '외관') exec ${pkgs.nwg-look}/bin/nwg-look ;;
      '키보드 및 한글 입력') exec ${config.i18n.inputMethod.package}/bin/fcitx5-configtool ;;
    esac
  '';
  minimizeLua = ''
    local hidden = hl.get_workspace("special:minimized")
    if hidden and hidden.windows > 0 then
      hl.dispatch(hl.dsp.workspace.toggle_special("minimized"))
    else
      hl.dispatch(hl.dsp.window.move({ workspace = "special:minimized", follow = false }))
    end
  '';
  desktopMinimize = if useLua then pkgs.writeShellScript "desktop-minimize" ''
    exec ${config.programs.hyprland.package}/bin/hyprctl eval ${lib.escapeShellArg minimizeLua}
  '' else pkgs.writeScript "desktop-minimize" ''
    #!${pkgs.python3}/bin/python3
    import json
    import subprocess

    hyprctl = "${pkgs.hyprland}/bin/hyprctl"
    clients = json.loads(subprocess.check_output([hyprctl, "clients", "-j"]))
    if any(client.get("workspace", {}).get("name") == "special:minimized" for client in clients):
        subprocess.run([hyprctl, "dispatch", "togglespecialworkspace", "minimized"], check=True)
    else:
        subprocess.run([hyprctl, "dispatch", "movetoworkspacesilent", "special:minimized"], check=True)
  '';
  desktopVolume = pkgs.writeShellScriptBin "desktop-volume" ''
    set -euo pipefail
    volume="$(${pkgs.wireplumber}/bin/wpctl get-volume @DEFAULT_AUDIO_SINK@)"
    choice="$(${pkgs.coreutils}/bin/printf '%s\n' \
      "현재: $volume" '음소거 전환' \
      '0%' '10%' '20%' '30%' '40%' '50%' '60%' '70%' '80%' '90%' '100%' \
      '소리 및 출력 장치 설정' \
      | ${pkgs.wofi}/bin/wofi --show dmenu --prompt '소리 조절' --width 320 --height 420 --style /etc/xdg/wofi/style.css)" || exit 0
    case "$choice" in
      '음소거 전환') ${pkgs.wireplumber}/bin/wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle ;;
      '소리 및 출력 장치 설정') exec ${pkgs.pavucontrol}/bin/pavucontrol ;;
      [0-9]*%) ${pkgs.wireplumber}/bin/wpctl set-volume --limit 1.0 @DEFAULT_AUDIO_SINK@ "$choice" ;;
    esac
  '';
  waybarTopUsage = pkgs.writeScript "waybar-top-usage" ''
    #!${pkgs.python3}/bin/python3
    ${builtins.readFile ./waybar-top-usage.py}
  '';
  settingsLauncher = pkgs.makeDesktopItem {
    name = "desktop-settings";
    desktopName = "환경설정";
    comment = "네트워크, 소리, 디스플레이, 외관 및 입력기";
    exec = "${desktopSettings}/bin/desktop-settings";
    icon = "preferences-system";
    categories = [ "Settings" ];
  };
in
{
  imports = [
    ./desktop-appearance.nix
    ./sddm.nix
    ./waybar-icons.nix
  ];

  # Networking
  networking.networkmanager.enable = true;

  # Time zone
  time.timeZone = "Asia/Seoul";

  # Locale
  i18n.defaultLocale = "en_US.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "ko_KR.UTF-8";
    LC_IDENTIFICATION = "ko_KR.UTF-8";
    LC_MEASUREMENT = "ko_KR.UTF-8";
    LC_MONETARY = "ko_KR.UTF-8";
    LC_NAME = "ko_KR.UTF-8";
    LC_NUMERIC = "ko_KR.UTF-8";
    LC_PAPER = "ko_KR.UTF-8";
    LC_TELEPHONE = "ko_KR.UTF-8";
    LC_TIME = "ko_KR.UTF-8";
  };

  # Korean input with Fcitx5
  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";

    fcitx5 = {
      waylandFrontend = true;
      addons = with pkgs; [
        fcitx5-hangul
      ];
    };
  };

  i18n.inputMethod.fcitx5.settings.globalOptions = {
    "Hotkey/TriggerKeys" = {
      "0" = "Control+space";
      "1" = "Hangul";
    };
    Behavior = {
      OverrideXkbOption = "True";
      CustomXkbOption = "korean:ralt_hangul";
    };
  };

  # Hyprland
  programs.hyprland = {
    enable = true;
    withUWSM = true;
  };

  # Follow the focused window across displays instead of
  # pinning the cat to the display selected at startup.
  programs.wayland-bongocat = {
    enable = true;
    autostart = false;
    inputDevices = [ ];
    # The focus-following wrapper detects all keyboards by key capabilities.
    inputDeviceNames = [ ];
  };
  systemd.user.services.wayland-bongocat-follow-focus = {
    description = "Wayland Bongo Cat Overlay following the focused Hyprland window";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    serviceConfig = {
      Type = "exec";
      ExecStart = bongocatFollowFocus;
      Restart = "on-failure";
      RestartSec = 2;
    };
  };

  environment.etc."xdg/waybar/minimize".source = desktopMinimize;
  environment.etc."xdg/waybar/top-usage".source = waybarTopUsage;

  environment.etc."xdg/hypr/hyprland.${if useLua then "lua" else "conf"}".text =
    if !useLua then ''
      ${lib.concatStringsSep "\n" (lib.mapAttrsToList
        (key: value: "${key} = ${if builtins.isBool value then lib.boolToString value else toString value}")
        hyprSettings)}
      ${lib.concatStringsSep "\n" (lib.mapAttrsToList
        (key: cmd: "bind = SUPER, ${key}, exec, ${cmd}") launchers)}
      layerrule = blur on, ignore_alpha 0.20, match:namespace ^(waybar|wofi|rofi)$
      bind = SUPER, Q, killactive,
      bind = SUPER, M, exec, ${desktopMinimize}
      exec-once = hyprctl setcursor CozyPaws 32
    '' else ''
      hl.config(${lib.generators.toLua {} (lib.mapAttrs'
        (key: value: lib.nameValuePair (lib.replaceStrings [ ":" ] [ "." ] key) value)
        hyprSettings)})
      hl.layer_rule({
        match = { namespace = "^(waybar|wofi|rofi)$" },
        blur = true, ignore_alpha = 0.20,
      })
      for key, cmd in pairs(${lib.generators.toLua {} launchers}) do
        hl.bind("SUPER + " .. key, hl.dsp.exec_cmd(cmd))
      end
      hl.bind("SUPER + Q", hl.dsp.window.close())
      hl.bind("SUPER + M", function()
        ${minimizeLua}
      end)
      hl.on("hyprland.start", function() hl.exec_cmd("hyprctl setcursor CozyPaws 32") end)
    '';

  # Keep wallpaper visible behind the terminal without fading the text.
  environment.etc."xdg/kitty/kitty.conf".text = ''
    foreground #202b3a
    background #f7f8fa
    background_opacity 0.50
    selection_foreground #173d69
    selection_background #dce9fa
    cursor #173d69
    cursor_text_color #f7f8fa
    url_color #245c93

    font_size 12.5
    window_padding_width 14

    tab_bar_background #f7f8fa
    active_tab_background #dce9fa
    active_tab_foreground #173d69
    inactive_tab_background #e8eef6
    inactive_tab_foreground #526175

    # ANSI colors tuned for legibility on the light surface.
    color0 #202b3a
    color1 #a53c46
    color2 #356c5a
    color3 #896019
    color4 #245c93
    color5 #775aa3
    color6 #216e80
    color7 #526175
    color8 #66788d
    color9 #b44040
    color10 #2f775c
    color11 #94681b
    color12 #346aa0
    color13 #8867ad
    color14 #28798b
    color15 #202b3a
  '';

  # Prefer native Wayland for Chromium/Electron applications
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    HYPRCURSOR_THEME = "CozyPaws";
    HYPRCURSOR_SIZE = "32";
    XCURSOR_THEME = "CozyPaws-XCursor";
    XCURSOR_SIZE = "32";
  };

  # Use the matching XCursor theme for X11 and GTK apps.
  environment.etc."icons/default/index.theme".text = ''
    [Icon Theme]
    Inherits=CozyPaws-XCursor
  '';
  environment.etc."gtk-3.0/settings.ini".text = ''
    [Settings]
    gtk-cursor-theme-name=CozyPaws-XCursor
    gtk-cursor-theme-size=32
    gtk-font-name=Pretendard JP 11
  '';
  environment.etc."gtk-4.0/settings.ini".text = ''
    [Settings]
    gtk-cursor-theme-name=CozyPaws-XCursor
    gtk-cursor-theme-size=32
    gtk-font-name=Pretendard JP 11
  '';

  # Launch from Hyprland for both Super+D and the Waybar button. The Waybar
  # service doesn't share Hyprland's PATH or XDG desktop entry search paths.
  environment.etc."xdg/rofi/launchpad".source = pkgs.writeShellScript "desktop-launchpad" ''
    # Rofi evaluates media queries before Wayland configures the surface.
    # Use the focused output's logical width, including rotation and scaling.
    columns="$(${config.programs.hyprland.package}/bin/hyprctl -j monitors | ${pkgs.jq}/bin/jq -r '
      .[] | select(.focused) |
      (if .transform % 2 == 1 then .height else .width end) / .scale |
      [7, ([3, (. / 210 | floor)] | max)] | min
    ')"
    exec ${launchpadRofi}/bin/rofi -no-config -show drun -terminal ${pkgs.kitty}/bin/kitty \
      -theme ${./launchpad.rasi} -theme-str "listview { columns: ''${columns:-6}; }"
  '';

  # Shared typography and the Wofi menu surface.
  environment.etc."xdg/stringju/controls.css".text = ''
    @define-color ink #152335;
    @define-color secondary #33475b;
    @define-color accent #075db7;
    @define-color hover rgba(255, 255, 255, 0.55);
    @define-color selected rgba(30, 117, 224, 0.17);

    * { font-family: "Pretendard JP", "Noto Sans CJK KR", sans-serif; }
    #outer-box {
      color: @ink;
      background-color: rgba(244, 248, 253, 0.74);
      background-image: linear-gradient(165deg, rgba(255, 255, 255, 0.32), rgba(255, 255, 255, 0.02));
      border: 1px solid rgba(255, 255, 255, 0.78);
      box-shadow: inset 0 1px rgba(255, 255, 255, 0.52),
                  inset 0 -1px rgba(30, 51, 78, 0.09),
                  0 2px 5px rgba(17, 34, 55, 0.14);
    }
  '';

  # Settings and volume keep the compact Wofi menu.
  environment.etc."xdg/wofi/style.css".text = ''
    @import url("file:///etc/xdg/stringju/controls.css");
    * { font-size: 14px; }
    window { background: transparent; color: @ink; border: none; }
    #outer-box {
      margin: 8px;
      padding: 10px;
      border-radius: 24px;
      background-color: rgba(245, 248, 253, 0.86);
    }
    #input {
      margin: 0 0 8px;
      padding: 10px 14px;
      background: rgba(255, 255, 255, 0.60);
      color: @ink;
      border: 1px solid rgba(32, 55, 82, 0.12);
      border-radius: 14px;
      box-shadow: none;
    }
    #input:focus { border-color: rgba(7, 93, 183, 0.55); }
    #entry {
      padding: 9px 12px;
      border-radius: 14px;
      transition: background-color 140ms ease-out;
    }
    #entry:hover { background-color: @hover; }
    #entry:selected { background-color: @selected; }
    #text { color: @ink; }
    #text:selected { color: #083f7a; font-weight: 600; }
  '';

  # Keep notification text readable over busy wallpaper.
  environment.etc."xdg/dunst/dunstrc".text = ''
    [global]
    font = Pretendard JP 10
    origin = top-right
    offset = (14, 12)
    padding = 14
    horizontal_padding = 16
    frame_width = 1
    corner_radius = 18
    frame_color = "#ffffffcc"

    [urgency_low]
    background = "#f4f8fdf2"
    foreground = "#33475b"

    [urgency_normal]
    background = "#f4f8fdf2"
    foreground = "#152335"

    [urgency_critical]
    background = "#fff6f6fa"
    frame_color = "#ad3434"
    foreground = "#8b2222"
  '';

  # File manager support: trash, mounts, thumbnails, etc.
  services.gvfs.enable = true;
  services.tumbler.enable = true;

  # Audio with PipeWire
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  # User account
  users.users.stringju = {
    isNormalUser = true;
    description = "stringju";
    extraGroups = [
      "input" # Bongo Cat reads keyboard events.
      "networkmanager"
      "wheel"
    ];
  };

  # NixOS rebuild helper on every host. No automatic cleanup or GC.
  programs.nh = {
    enable = true;
    flake = lib.mkDefault "/home/stringju/nix/dotfiles";
  };

  programs.firefox.enable = true;
  programs.git.enable = true;

  # Korean, emoji, and consistent outlined icons for Waybar.
  fonts.fontconfig.defaultFonts.sansSerif = [ "Pretendard JP" "Noto Sans CJK KR" ];
  fonts.packages = with pkgs; [
    pretendard-jp
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
    material-symbols
  ];

  # System packages shared by machines
  environment.systemPackages = with pkgs; [
    cozyPawsCursors

    discord
    google-chrome

    # Basic Hyprland desktop utilities
    kitty
    papirus-icon-theme
    wofi
    desktopSettings
    desktopVolume
    settingsLauncher
    wdisplays
    nwg-look
    dunst
    wl-clipboard
    grim
    slurp
    pavucontrol
    brightnessctl
    playerctl
    networkmanagerapplet

    # Terminal file manager
    mc
  ];

  # Keep this at the release used for the first installation.
  system.stateVersion = lib.mkDefault "26.05";
}
