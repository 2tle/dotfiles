{ config, lib, pkgs, ... }:

let
  hyprland = config.programs.hyprland.package;
  lua = lib.versionAtLeast hyprland.version "0.57";
  ctl = "${hyprland}/bin/hyprctl";
  dispatch = modern: legacy:
    "${ctl} dispatch " + (if lua then lib.escapeShellArg "hl.dsp.${modern}" else legacy);
  launch = cmd: dispatch "exec_cmd(${builtins.toJSON cmd})" "exec ${lib.escapeShellArg cmd}";
  apps = launch "/etc/xdg/rofi/launchpad";
  settings = "/run/current-system/sw/bin/desktop-settings";
  terminal = "${pkgs.kitty}/bin/kitty";
  files = launch "${terminal} -e ${pkgs.mc}/bin/mc";
  network = "${pkgs.networkmanagerapplet}/bin/nm-connection-editor";
  sound = "${pkgs.pavucontrol}/bin/pavucontrol";
  display = "${pkgs.wdisplays}/bin/wdisplays";
  close = dispatch "window.close()" "killactive";
  minimize = "/etc/xdg/waybar/minimize";
  confirmPower = label: action: ''
    ${pkgs.zenity}/bin/zenity --question --default-cancel --title="${label}" \
      --text="지금 컴퓨터를 ${label}하시겠습니까?" --ok-label="${label}" --cancel-label="취소" \
      && ${pkgs.systemd}/bin/systemctl ${action}
  '';

  # Ctrl+C interrupts a shell. Use terminal bindings for clipboard operations.
  shortcut = mods: key: dispatch
    ''send_shortcut({ mods = "${mods}", key = "${key}" })''
    "sendshortcut ${lib.escapeShellArg "${mods},${key},activewindow"}";
  clipboard = key: ''
    case "$(${ctl} -j activewindow | ${pkgs.jq}/bin/jq -r '.class // empty')" in
      "") exit 0 ;;
      kitty|Alacritty|foot|org.gnome.Terminal|org.wezfurlong.wezterm)
        ${shortcut "CTRL SHIFT" key} ;;
      *) ${shortcut "CTRL" key} ;;
    esac
  '';

  # Generate the GtkBuilder rows and their Waybar action IDs together.
  item = label: command: { inherit label command; };
  menu = name: format: entries:
    let
      rows = lib.imap0 (i: row: if row == null then null else row // { id = "row${toString i}"; }) entries;
      xml = row: if row == null then
        ''<child><object class="GtkSeparatorMenuItem"/></child>''
      else ''
        <child>
          <object class="GtkMenuItem" id="${row.id}">
            <property name="label">${lib.escapeXML row.label}</property>
          </object>
        </child>
      '';
    in {
      inherit format;
      tooltip = false;
      menu = "on-click";
      menu-file = pkgs.writeText "waybar-${name}.xml" ''
        <interface>
          <object class="GtkMenu" id="menu">
            <property name="reserve-toggle-size">False</property>
            ${lib.concatMapStringsSep "\n" xml rows}
          </object>
        </interface>
      '';
      menu-actions = builtins.listToAttrs (map (row: lib.nameValuePair row.id row.command)
        (builtins.filter (row: row != null) rows));
    };
in
{
  "custom/apple" = menu "apple" " " [
    (item "이 컴퓨터에 관하여" (launch "${terminal} --hold ${pkgs.systemd}/bin/hostnamectl"))
    null
    (item "시스템 설정…" settings)
    (item "응용 프로그램…" apps)
    null
    (item "잠자기" "${pkgs.systemd}/bin/systemctl suspend")
    (item "재시동…" (confirmPower "재시동" "reboot"))
    (item "시스템 종료…" (confirmPower "종료" "poweroff"))
  ] // { on-click-right = apps; };

  "hyprland/window" = menu "application" "{class}" [
    (item "응용 프로그램…" apps)
    (item "가리기 / 다시 보기" minimize)
    null
    (item "윈도우 닫기" close)
  ] // {
    max-length = 16;
    rewrite = {
      "^$" = "Finder";
      "^kitty$" = "터미널";
      "^google-chrome(-stable)?$" = "Chrome";
      "^firefox$" = "Firefox";
      "^discord$" = "Discord";
      "^([Cc]ode|code-url-handler)$" = "Visual Studio Code";
      "^org[.]gnome[.]Nautilus$" = "Finder";
    };
  };
  "custom/file" = menu "file" "파일" [
    (item "새 Finder 윈도우" files)
    (item "새 터미널 윈도우" (launch terminal))
    (item "응용 프로그램 열기…" apps)
    null
    (item "윈도우 닫기" close)
  ];
  "custom/edit" = menu "edit" "편집" [
    (item "복사하기" (clipboard "c"))
    (item "붙여넣기" (clipboard "v"))
    null
    (item "입력 소스 설정…" "${config.i18n.inputMethod.package}/bin/fcitx5-configtool")
  ];
  "custom/view" = menu "view" "보기" [
    (item "윈도우 확대/축소" (dispatch ''window.fullscreen({ mode = "maximized" })'' "fullscreen 1"))
    (item "플로팅 전환" (dispatch "window.float()" "togglefloating"))
    null
    (item "디스플레이 설정…" display)
    (item "외관 설정…" "${pkgs.nwg-look}/bin/nwg-look")
  ];
  "custom/go" = menu "go" "이동" ([
    (item "홈" files)
    (item "응용 프로그램" apps)
    null
  ] ++ map (i: item "작업 공간 ${i}" (dispatch ''focus({ workspace = "${i}" })'' "workspace ${i}"))
    [ "1" "2" "3" "4" "5" ]);
  "custom/window" = menu "window" "윈도우" [
    (item "최소화 / 복원" minimize)
    (item "다음 윈도우" (dispatch "window.cycle_next()" "cyclenext"))
    null
    (item "윈도우 닫기" close)
  ];
  "custom/help" = menu "help" "도움말" [
    (item "데스크톱 사용 설명서" (launch "${terminal} ${pkgs.less}/bin/less ${../../README.md}"))
    (item "Hyprland 단축키" (launch "${terminal} --hold ${ctl} binds"))
  ];
  "custom/spotlight" = {
    format = " ";
    tooltip-format = "검색  Super+D";
    on-click = apps;
  };
  "custom/control" = menu "control" " " [
    (item "네트워크…" network)
    (item "디스플레이…" display)
    (item "사운드…" sound)
    null
    (item "CPU 사용률" (launch "${terminal} ${pkgs.procps}/bin/top -o %CPU"))
    (item "메모리 사용량" (launch "${terminal} ${pkgs.procps}/bin/top -o %MEM"))
    null
    (item "시스템 설정…" settings)
  ] // {
    tooltip = true;
    exec = "/etc/xdg/waybar/top-usage summary";
    return-type = "json";
    interval = 5;
    on-click-right = settings;
  };
}
