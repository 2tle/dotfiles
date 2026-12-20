# GTK rasterizes CSS backgrounds at the SVG's intrinsic size. Supply both
# scales from the same paths so -gtk-scaled can select the display's density.
{ config, lib, pkgs, ... }:

let
  icons = {
    apple = ''
      <path fill="#161616" stroke="none" d="M12.2 6.1c-.2-1.2.4-2.6 1.2-3.5C14.2 1.7 15.7 1 17 1c.1 1.3-.4 2.6-1.3 3.6-.8.9-2.1 1.6-3.5 1.5ZM20.9 16.6c-.5 1.3-1 2.4-1.9 3.6-1 1.5-2 2.8-3.6 2.8-1.3 0-2.1-.9-3.8-.9-1.6 0-2.5.9-3.8.9-1.5 0-2.6-1.4-3.6-2.9C1.5 16.2 1 10.4 3.9 7.8 5 6.7 6.4 6.2 7.8 6.2c1.6 0 3.1 1 4 1 1 0 2.8-1.2 4.7-1.1 1.8.1 3.2.8 4.2 2.2-3.8 2.3-3.5 6.5.2 8.3Z"/>
    '';
    spotlight = ''<circle cx="10" cy="10" r="6.5" stroke-width="2.4"/><path d="m15 15 5.3 5.3" stroke-width="2.8"/>'';
    control = ''
      <rect x="3" y="3.5" width="18" height="6.5" rx="3.25" stroke-width="1.9"/>
      <circle cx="16.7" cy="6.75" r="1.9" fill="#161616" stroke="none"/>
      <path fill="#161616" stroke="none" fill-rule="evenodd" d="M6.2 13h11.6a4.25 4.25 0 0 1 0 8.5H6.2a4.25 4.25 0 0 1 0-8.5ZM6.6 14.9a2.35 2.35 0 1 0 0 4.7 2.35 2.35 0 1 0 0-4.7Z"/>
    '';
    input = ''<rect x="2" y="2.5" width="20" height="19" rx="4" fill="#161616" stroke="none"/>'';
    wifi = ''<path fill="#161616" stroke="none" d="M1 8.2a16.6 16.6 0 0 1 22 0l-2.2 2.5a13.3 13.3 0 0 0-17.6 0Zm4 4.5a10.6 10.6 0 0 1 14 0l-2.2 2.5a7.3 7.3 0 0 0-9.6 0Zm4 4.6a4.6 4.6 0 0 1 6 0L12 21Z"/>'';
    ethernet = ''<path d="m7 6-5 6 5 6m10-12 5 6-5 6"/><circle cx="12" cy="12" r="2.2" fill="#161616" stroke="none"/>'';
    offline = ''<path d="M2 8q1-.9 2.4-1.5M9 4.6Q16 3.3 22 8M6 12.5q1.3-1 2.8-1.4M15 11q1.6.4 3 1.5M10 17a3.2 3.2 0 0 1 4 0M3 3l18 18"/>'';
    volume = ''<path d="M2 9h4l5-4v14l-5-4H2Z" fill="#161616" stroke-width="1.5"/><path d="M14.5 9a4.6 4.6 0 0 1 0 6M17 6a8.8 8.8 0 0 1 0 12M19.7 3.6a12.6 12.6 0 0 1 0 16.8" stroke-width="1.75"/>'';
    muted = ''<path d="M2 9h4l5-4v14l-5-4H2Z" fill="#161616" stroke-width="1.5"/><path d="m15.5 9 6 6m0-6-6 6"/>'';
  } // lib.optionalAttrs (config.stringju.batteryDevice != null) {
    battery = ''<rect x="2" y="6" width="18" height="12" rx="2.5"/><path d="M22 10v4M5.5 9.5h9v5h-9z" fill="#161616" stroke="none"/>'';
    battery-charging = ''<rect x="2" y="6" width="18" height="12" rx="2.5"/><path d="M22 10v4M12.5 8l-4 5h3l-1 3 4-5h-3z" fill="#161616" stroke="none"/>'';
  };

  iconFiles = name: shapes:
    let
      battery = lib.hasPrefix "battery" name;
      size = if battery then 26 else if name == "apple" then 18 else 20;
      stroke = if battery then "1.8" else "2.2";
      svg = pixels: ''
        <svg xmlns="http://www.w3.org/2000/svg" width="${toString pixels}" height="${toString pixels}" viewBox="0 0 24 24" fill="none" stroke="#161616" stroke-width="${stroke}" stroke-linecap="round" stroke-linejoin="round">
          ${shapes}
        </svg>
      '';
    in {
      "xdg/waybar/icons/${name}.svg".text = svg size;
      "xdg/waybar/icons/${name}@2x.svg".text = svg (2 * size);
    };
in
{
  environment.etc = lib.concatMapAttrs iconFiles icons // {
    # Replace Fcitx's inconsistent tray icon with a compact input source indicator.
    "xdg/waybar/ime-status".source = pkgs.writeShellScript "waybar-ime-status" ''
      remote=${config.i18n.inputMethod.package}/bin/fcitx5-remote
      if ! "$remote" --check >/dev/null 2>&1; then
        printf '{"text":"–","tooltip":"입력기 연결 안 됨","class":"offline"}\n'
      elif [ "$("$remote" -n 2>/dev/null)" = hangul ]; then
        printf '{"text":"한","tooltip":"한글 입력 · 클릭하여 영어로 전환","class":"korean"}\n'
      else
        printf '{"text":"A","tooltip":"영문 입력 · 클릭하여 한글로 전환","class":"english"}\n'
      fi
    '';
  };
}
