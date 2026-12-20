{ config, lib, pkgs, ... }:

let
  theme = pkgs.runCommand "golden-gate-sddm" { } ''
    dir="$out/share/sddm/themes/golden-gate"
    mkdir -p "$dir"
    cp ${./sddm}/* "$dir/"
    index=0
    shopt -s failglob
    for file in ${../../background}/*.png; do
      ln -s "$file" "$dir/background-$index.png"
      # All four illustrations place the face slightly left and below center.
      ${pkgs.imagemagick}/bin/magick "$file" -resize 300x300^ -gravity center \
        -crop 129x129-30+33 +repage \
        \( -size 129x129 xc:black -fill white -draw 'circle 64,64 64,0' -alpha off \) \
        -compose CopyOpacity -composite -strip "$dir/avatar-$index.png"
      index=$((index + 1))
    done
    cat > "$dir/theme.conf" <<EOF
    [General]
    BackgroundCount=$index
    Battery=${lib.boolToString config.stringju.waybar.battery.enable}
    EOF
  '';
in
{
  services.displayManager.sddm = {
    enable = true;
    wayland.enable = true;
    theme = "golden-gate";
    extraPackages = [ pkgs.qt6.qtsvg ];
  };
  environment.systemPackages = [ theme ];
}
