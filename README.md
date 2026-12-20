# stringju의 NixOS 설정

두 기기 모두 NixOS 26.11과 Hyprland의 Lua 설정을 사용합니다.

| 호스트 | 네트워크 | 기기별 설정 |
| --- | --- | --- |
| `stringju-node1` | Cloudflare Mesh 독립 노드 | 화면 없이 등록할 수 있는 WARP 패키지 |
| `stringju-book3` | Cloudflare WARP 그래픽 클라이언트 | Samsung 730QFG, 배터리 표시, 펜과 드로잉 도구, 인쇄 |

## 구성

- `flake.nix`에서 호스트 이름으로 출력 이름과 설정 경로를 결정합니다. `flake.lock`은 두 기기의 패키지 버전을 고정합니다.
- `modules/nixos/common.nix`에서 부팅, 사용자, 한글 입력, Hyprland, WARP 서비스와 공통 패키지(Git, GitHub CLI, Codex 등)를 관리합니다.
- `modules/nixos/desktop-appearance.nix`, `waybar-*.nix`, `sddm.nix`에서 상단바, 배경화면과 로그인 화면을 설정합니다.
- `hosts/<hostname>/configuration.nix`에는 기기별 설정과 최초 설치 버전을 둡니다. 같은 디렉터리의 `hardware-configuration.nix`는 해당 기기의 디스크 UUID와 커널 모듈을 담고 있습니다.

## 빌드와 적용

저장소 경로는 두 기기 모두 `/home/stringju/dotfiles`입니다. 호스트 이름이 이미 설정된 경우 `nh`가 현재 기기에 맞는 구성을 선택합니다.

```bash
cd ~/dotfiles
nix flake check --no-build
nh os build
nh os switch
```

처음 적용할 때는 해당 기기의 명령만 실행하세요. 디스크를 교체하거나 다시 설치했다면 먼저 해당 기기의 하드웨어 설정과 실제 UUID를 대조하세요.

### stringju-book3

```bash
cd ~/dotfiles
sudo nixos-rebuild boot --flake .#stringju-book3
```

재부팅 후 WARP 클라이언트에서 브라우저로 조직에 등록합니다. 터미널에서는 `warp-cli registration new stringju`로 인증한 다음 `warp-cli connect`를 실행합니다. 노트북에는 Mesh 토큰을 사용하지 않습니다. Waybar와 로그인 화면은 모두 `BAT1`의 잔량을 표시합니다.

### stringju-node1

아직 `nh`가 없거나 flakes가 비활성화된 경우 임시 셸에서 호스트를 지정합니다.

```bash
cd ~/dotfiles
NIX_CONFIG='experimental-features = nix-command flakes' nix-shell -p nh --run 'nh os switch -H stringju-node1 .'
```

### Cloudflare Mesh 최초 등록 (stringju-node1 전용)

[Cloudflare의 Linux Mesh 안내](https://developers.cloudflare.com/mesh/guides/run-mesh-on-linux/)에 따라 `stringju-node1` 전용 노드를 생성하고 MASQUE 프로필과 노드 토큰을 준비하세요. 다른 노드의 토큰을 재사용하면 그 노드의 복제본으로 등록됩니다. 이 PC 자체에만 접속하므로 서브넷 경로, IP 포워딩, NAT를 설정하거나 방화벽 포트를 추가하지 않습니다.

로컬 콘솔의 Bash에서 한 번만 실행하세요. 토큰을 Nix 파일이나 명령 기록에 남기지 마세요.

```bash
sudo -v
read -rsp 'Mesh node token: ' mesh_token
echo
sudo warp-cli connector new "$mesh_token" && sudo warp-cli connect
unset mesh_token
warp-cli status
```

Cloudflare 대시보드에서 노드가 온라인인지 확인하세요. 등록 상태는 `/var/lib/cloudflare-warp`에 보관됩니다.

## 공통 데스크톱과 상단바

SDDM은 로그인할 때마다 `background/`의 이미지 네 장에서 배경과 프로필 사진을 각각 무작위로 선택합니다. 기본 세션은 **Hyprland (uwsm-managed)**입니다. F2 또는 오른쪽 위 키보드 아이콘으로 사용자와 세션을 선택할 수 있습니다. 로그인 후 `hyprpaper`가 60초마다 배경화면을 교체합니다.

GitHub CLI는 `gh auth login`, Codex는 `codex login`으로 각 기기에서 인증합니다. 비밀번호, 토큰, 개인 키는 저장소에 커밋하지 마세요.

[Mac의 메뉴 막대](https://support.apple.com/ko-kr/guide/mac-help/mchlp1446/27/mac/27)를 참고해 Waybar를 28px 높이의 투명한 메뉴 막대로 구성했습니다. 밝은 배경에 맞춰 글자와 아이콘은 검은색으로 표시합니다. Kitty의 배경 투명도는 50%입니다.

- 왼쪽 Apple 메뉴에서 시스템 정보, 환경설정, 앱 목록과 전원 메뉴를 엽니다. 재시동과 시스템 종료는 확인을 거칩니다.
- Apple 메뉴의 ‘응용 프로그램…’, 오른쪽 돋보기, `Super+D`로 같은 전체 화면 런치패드를 엽니다. 앱 이름을 입력하면 아이콘 목록이 바로 좁혀집니다. 아이콘을 클릭하거나 방향키로 고른 뒤 `Enter`로 실행하고, `Esc`로 닫습니다.
- 굵은 글씨는 활성 앱 이름입니다. 창이 없으면 Finder로 표시합니다. 메뉴는 Hyprland 공통 명령과 앱 단축키를 사용합니다. 각 앱의 고유 메뉴를 가져오지는 않습니다.
- ‘파일’에서 파일 관리자와 터미널을 엽니다. ‘편집’의 복사와 붙여넣기는 터미널에서 Ctrl+Shift+C/V, 일반 앱에서 Ctrl+C/V를 보냅니다.
- ‘보기’에서 창 확대와 플로팅을 전환하고 ‘이동’에서 작업 공간 1~5를 선택합니다. ‘윈도우’에서 창을 숨기거나 복원할 수 있습니다.
- 오른쪽 스피커를 클릭해 음량을 선택하거나 휠로 조절합니다. 가운데 버튼은 음소거를 전환하고 오른쪽 버튼은 출력 장치 설정을 엽니다.
- 입력 소스 표시(`A` 영문, `한` 한글)를 클릭하거나 오른쪽 Alt 또는 Ctrl+Space로 한/영을 전환합니다. 우클릭하면 입력기 설정이 열립니다.
- 네트워크 아이콘은 Wi-Fi, 유선, 오프라인 상태에 따라 바뀝니다. 배터리 잔량은 노트북에서만 표시합니다.
- 제어 센터에 마우스를 올리면 CPU와 메모리 사용량이 높은 프로세스가 보입니다. 클릭하면 네트워크, 디스플레이, 사운드 설정이나 사용량 순으로 정렬한 `top`을 열 수 있습니다. 시계에 마우스를 올리면 달력이 보이고 클릭하면 최근 알림이 다시 표시됩니다.
- `Super+I`는 환경설정, `Super+Enter`는 터미널, `Super+E`는 파일 관리자, `Super+M`은 창 숨기기와 다시 보기, `Super+Q`는 창 닫기입니다.
- NixOS 시스템 설정 자체는 이 저장소의 `.nix` 파일을 수정한 뒤 `nh os switch`로 적용합니다(최초 설치 전에는 `sudo nixos-rebuild switch --flake .#<hostname>`).

로그인하면 Bongo Cat이 메뉴 막대 가운데의 빈 공간에서 활성 창을 따라다니며 키 입력에 맞춰 움직입니다. 키보드는 자동으로 감지합니다. 처음 적용한 뒤에는 로그아웃하고 다시 로그인해 `input` 그룹 권한을 적용하세요. 이 그룹은 키보드 입력 장치에 접근할 수 있으므로 신뢰하는 사용자에게만 부여하세요. 문제가 있으면 `id -nG`와 `systemctl --user status wayland-bongocat-follow-focus`로 확인합니다.
