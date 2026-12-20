# dotfiles

NixOS 설정을 기기별로 관리하기 위한 dotfiles 저장소입니다.

- 공통 개인 설정: `modules/nixos/common.nix`
- 기기별 설정: `hosts/<hostname>/configuration.nix`
- 하드웨어 설정: `hosts/<hostname>/hardware-configuration.nix`

현재 등록된 기기:

- `thinkpad-t14-gen2`
- `stringju-work` (KVM 가상머신 호스트)
- `stringju-node1` (Hyprland, Cloudflare Mesh 독립 노드)

## 구조

```text
.
├── flake.nix
├── modules/
│   └── nixos/
│       ├── common.nix
│       ├── sddm.nix
│       ├── sddm/
│       ├── desktop-appearance.nix
│       ├── waybar-icons.nix
│       ├── waybar-menubar.patch
│       ├── waybar-menus.nix
│       └── waybar-top-usage.py
└── hosts/
    ├── stringju-node1/
    │   ├── configuration.nix
    │   └── hardware-configuration.nix
    ├── stringju-work/
    └── thinkpad-t14-gen2/
        ├── configuration.nix
        └── hardware-configuration.nix
```

## stringju-node1

세 기기 모두 `common.nix`에서 Hyprland를 설정합니다. `stringju-node1`은 NixOS 26.11과 Hyprland 0.57용 Lua 설정을 사용하고, 나머지 두 기기는 26.05와 기존 설정 형식을 사용합니다. 단축키와 창 모양은 같은 값에서 생성합니다. `flake.nix`의 `workstation` 모듈은 노트북과 작업용 PC에만 추가합니다.

처음 설치할 때 호스트 이름이 `nixos`라면 `-H stringju-node1`을 지정합니다. 디스크 UUID는 이 PC의 `/etc/nixos/hardware-configuration.nix`에서 가져왔습니다. 아직 `nh`가 없거나 flakes가 비활성화된 경우 아래처럼 임시 셸을 사용하세요.

```bash
cd /home/stringju/dotfiles
NIX_CONFIG='experimental-features = nix-command flakes' nix-shell -p nh --run 'nh os switch -H stringju-node1 .'
```

적용 후 다시 로그인하면 `NH_FLAKE=/home/stringju/dotfiles`가 설정됩니다. 이후에는 어느 디렉터리에서든 아래 명령을 사용할 수 있습니다.

```bash
nh os build
nh os switch
```

세 기기 모두 Git을 설치하고 SDDM에 Golden Gate 테마를 사용합니다. 화면 배치는 [Apple의 macOS 27 한국어 로그인 화면](https://support.apple.com/ko-kr/102633)을 기준으로 삼았습니다. 빌드할 때 `background/`의 PNG 네 장에서 얼굴 부분을 원형으로 잘라 프로필 이미지를 만듭니다. 로그인 화면을 열 때마다 배경과 프로필 이미지를 각각 무작위로 선택합니다.

이 기기의 기본 세션은 **Hyprland (uwsm-managed)**입니다. 암호를 입력하고 Enter를 누르세요. F2 또는 오른쪽 위 키보드 아이콘으로 사용자와 세션을 선택하고, 전원 아이콘으로 잠자기·재시동·종료 메뉴를 엽니다.

로그인 후 오른쪽 Alt 또는 Ctrl+Space로 한/영을 전환합니다. `hyprpaper`가 `background/`의 이미지를 파일명 순으로 60초마다 바꿉니다. 원본 비율을 유지하고 여백은 흰색으로 채웁니다.

Google Chrome은 앱 메뉴에서 실행하거나 `google-chrome`으로 엽니다. 터미널에서 `codex login`을 실행하고 Discord는 앱 메뉴에서 로그인하세요.

### Cloudflare Mesh 최초 등록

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

## 새 기기에 적용하기

> 아래 명령의 `thinkpad-t14-gen2` 부분은 적용하려는 기기의 hostname으로 바꿉니다.

### 1. 저장소 클론

```bash
mkdir -p ~/nix
git clone https://github.com/<your-github-username>/dotfiles.git ~/nix/dotfiles
cd ~/nix/dotfiles
```

### 2. 기기별 디렉터리 준비

이미 저장소에 해당 기기가 있으면 이 단계는 건너뜁니다.

```bash
HOST=<new-hostname>
mkdir -p hosts/$HOST
sudo nixos-generate-config --show-hardware-config > hosts/$HOST/hardware-configuration.nix
cp hosts/thinkpad-t14-gen2/configuration.nix hosts/$HOST/configuration.nix
```

그리고 `hosts/$HOST/configuration.nix`에서 hostname을 수정합니다.

```nix
networking.hostName = "<new-hostname>";
```

필요하면 bootloader, GPU, 디스크, 노트북 전용 설정 등 device-specific 설정도 이 파일에 둡니다.

### 3. flake에 기기 추가

`flake.nix`의 `nixosConfigurations`에 새 host를 추가합니다.

```nix
<new-hostname> = nixpkgs.lib.nixosSystem {
  inherit system;
  modules = [
    ./hosts/<new-hostname>/configuration.nix
  ];
};
```

### 4. 적용

먼저 빌드만 확인합니다.

```bash
sudo nixos-rebuild build --flake .#thinkpad-t14-gen2
```

문제가 없으면 적용합니다. 최초 적용에는 아직 `nh`가 없으므로 `nixos-rebuild`를 사용합니다.

```bash
sudo nixos-rebuild switch --flake .#thinkpad-t14-gen2
```

이후 새 셸에서는 공통 설정으로 설치된 `nh`를 사용할 수 있습니다. `NH_FLAKE`는 `/home/stringju/nix/dotfiles`로 설정되며 현재 기기의 hostname에 맞춰 빌드·적용합니다. 자동 정리(GC)는 켜지지 않습니다.

```bash
nh os build
nh os switch
```

## 현재 기기에서 바로 적용하기

이 저장소는 현재 `/etc/nixos/configuration.nix`를 기준으로 다음 설정을 분리했습니다.

- 공통 설정: locale, Fcitx5, SDDM, Hyprland, PipeWire, 사용자, 폰트, 공통 패키지
- `thinkpad-t14-gen2` 전용 설정: hostname, bootloader, hardware configuration

적용:

```bash
cd ~/nix/dotfiles
sudo nixos-rebuild switch --flake .#thinkpad-t14-gen2
```

## 설정 변경 workflow

```bash
cd ~/nix/dotfiles
$EDITOR modules/nixos/common.nix              # 모든 기기에 적용할 개인 설정
$EDITOR hosts/thinkpad-t14-gen2/configuration.nix  # 이 기기에만 적용할 설정
nh os switch
git status
git add .
git commit -m "Update nixos configuration"
git push
```

## Pi에서 RTK 사용하기

공통 `modules/nixos/pi.nix`는 RTK 바이너리를 설치합니다. `.pi/agent/extensions/rtk.ts`는 기존 `~/.pi` 오버레이를 통해 Pi의 전역 확장으로 로드되어, 지원되는 `bash` 명령만 `rtk rewrite`로 변환합니다. RTK가 명령을 지원하지 않거나 실행에 실패하면 원래 명령을 사용합니다.

```bash
nh os switch                 # RTK 설치 (최초 적용은 sudo nixos-rebuild switch --flake .#<hostname>)
rtk --version
rtk gain --history          # Pi에서 명령을 실행한 뒤 절감 기록 확인
RTK_DISABLED=1 pi           # 필요한 경우 변환을 일시 중지
```

기존에 마운트된 `~/.pi` 오버레이는 새 하위 파일을 재마운트 전까지 표시하지 않을 수 있습니다. 시스템 적용 후 재부팅하고 Pi를 다시 시작하세요. 재부팅 전 바로 사용하려면 `mkdir -p ~/.pi/agent/extensions && ln -s ~/nix/dotfiles/.pi/agent/extensions/rtk.ts ~/.pi/agent/extensions/rtk.ts`를 한 번 실행합니다(이미 파일이 있으면 생략).

## `stringju-work` 준비 및 적용

다른 PC에 이 호스트 설정을 적용한다면 먼저 하드웨어와 네트워크 설정을 확인하세요.

1. `hosts/stringju-work/hardware-configuration.nix`의 디스크 UUID를 대상 PC에서 확인합니다. 다른 디스크라면 `nixos-generate-config --show-hardware-config`로 새 하드웨어 설정을 생성하거나 올바른 `/etc/nixos/hardware-configuration.nix`를 복사합니다.
2. 이 호스트의 부트로더는 UEFI용 systemd-boot입니다. 대상 PC의 부팅 방식과 기존 `system.stateVersion`도 확인하세요(공통 기본값: 26.05).
3. `ip -br link`로 유선 인터페이스를 확인합니다. 현재 고정 IP 프로필은 이름을 모르므로 **모든 이더넷 인터페이스에 매칭**됩니다. NIC가 둘 이상이면 `connection."interface-name" = "enp...";`를 `hosts/stringju-work/configuration.nix`의 `stringju-work-wired.connection`에 추가하세요. 같은 LAN에서 `115.145.150.233`이 이 PC에 할당됐는지도 먼저 확인하세요. 잘못된 네트워크에서 적용하면 접속이 끊길 수 있으므로 원격 접속으로 바로 `switch`하지 마세요.
4. 배경 이미지를 `background/`에 넣고 git에 추가합니다(PNG/JPG/JPEG/BMP/WebP/SVG). 빌드 시 파일이 Nix store에 복사되므로, 이미지를 바꾸면 다시 빌드해야 합니다. 이미지들은 **파일 이름 순서로 1분마다 순환**합니다. `hyprpaper` 자체의 디렉터리·타이머 기능을 사용하므로 런타임 셸이나 `sleep` 루프는 없습니다. `contain` 모드로 화면 비율을 유지하고, 1024×1024 이미지 밖의 남는 화면은 흰색이 되도록 공통 `hyprpaper` 설정에서 배경 캔버스를 패치했습니다.
5. Bongo Cat이 키 입력에 반응하지 않으면 아래 공통 데스크톱 항목의 그룹 권한과 서비스 상태를 확인하세요.
6. OMP는 설치되지만 서비스 계정 인증은 포함되지 않습니다. 대상 PC에서 `omp` 실행 후 `/login openai-codex`, `/login opencode-go`를 각각 진행하세요. 인증 정보/API 키는 **공개 저장소에 커밋하지 마세요**.
7. Cloudflare WARP 클라이언트와 데몬은 설치·활성화됩니다. 현재 미니 PC처럼 Zero Trust 조직 `stringju`에 연결하려면 대상 PC에서 `warp-cli registration new stringju`로 브라우저 인증을 마친 뒤 `warp-cli connect`를 실행하세요. 기기 등록 정보는 `/var/lib/cloudflare-warp`에 로컬로 저장되며 공개 dotfiles에 포함되지 않습니다. 조직 정책이 Always On이면 이후 연결 상태는 정책에 따릅니다.
8. 한글 입력기는 공통 Fcitx5 설치를 사용하고, 이 호스트에서 영문(US)·한글을 기본 입력 그룹에 등록해 로그인 시 시작합니다. `Ctrl+Space`로 한/영 입력을 전환하세요. 기존 `~/.config/fcitx5/profile`이 있다면 사용자 설정이 시스템 기본값보다 우선하므로 Fcitx5 설정 도구에서 한글 입력기를 추가하거나 기존 프로필을 정리하세요.

적용 전/후 확인(대상 PC에서 실행):

```bash
cd ~/nix/dotfiles
git add background hosts/stringju-work flake.nix flake.lock
sudo nixos-rebuild build --flake .#stringju-work
sudo nixos-rebuild switch --flake .#stringju-work
ip -4 addr; ip -4 route; resolvectl status
systemctl --user status fcitx5 stringju-wallpaper wayland-bongocat-follow-focus
systemctl status cloudflare-warp
warp-cli status
omp --version
```

설정한 IPv4는 `115.145.150.233/24`, 기본 경로는 `115.145.150.1`(on-link), DNS는 `8.8.8.8`입니다. 이 네트워크는 접속 중일 때만 적용되며 Wi-Fi/VPN이나 다른 연결이 DNS·경로 우선순위를 변경할 수 있습니다. 특히 현재 `stringju` WARP 조직 정책은 WARP+DoH 모드이므로 **WARP 연결 중 실제 DNS는 Cloudflare Gateway 정책을 따르고 8.8.8.8이 아닙니다**. WARP 연결이 끊긴 기본 유선 프로필에서는 8.8.8.8을 사용합니다. 공인 IP는 다른 기기에서 동시에 쓰지 마세요.

패키지는 `flake.lock`에 고정됩니다. 최신 26.05 안정판 패키지로 갱신하려면 `nix flake update` 후 빌드와 검증을 거쳐 적용하세요. 무조건 최상류 최신 Hyprland/Nix를 설치하는 방식은 아닙니다.

## `stringju-work`에서 가상머신 실행

`stringju-work`에만 KVM/QEMU, libvirt, virt-manager를 설치합니다. 게스트는 `default` NAT 네트워크를 사용할 수 있으며 외부에 포트를 공개하지 않습니다. UEFI 펌웨어와 가상 TPM도 사용할 수 있습니다.

방화벽이 함께 갱신되므로 로컬 콘솔에서 적용하세요.

```bash
cd ~/nix/dotfiles
sudo nixos-rebuild switch --flake .#stringju-work
```

적용 뒤 로그아웃하고 다시 로그인해 `libvirtd` 그룹 권한을 받으세요. `libvirtd` 그룹은 시스템 VM을 관리할 수 있으므로 신뢰하는 계정에만 부여합니다.

```bash
virsh -c qemu:///system net-list --all  # default가 active, autostart인지 확인
virt-manager -c qemu:///system
```

virt-manager에서 **새 가상 머신** → **로컬 설치 미디어(ISO)**를 선택하고 설치할 OS의 ISO를 지정하세요. ISO 경로에 권한 오류가 나면 `/var/lib/libvirt/images/`에 QEMU가 읽을 수 있는 권한으로 복사한 뒤 다시 선택하세요.

## Cloudflare WARP 버전

`stringju-node1`은 nixpkgs 26.11의 WARP 패키지를 `headless = true`로 사용합니다. 나머지 두 호스트의 WARP는 `modules/nixos/cloudflare-packages.nix`에서 upstream 안정판 **2026.8.2115.0**으로 고정합니다(2026-10-20 출시, 2026-10-23 확인). `warp-cli`, `warp-svc`, `warp-diag`, `warp-dex`, `warp-taskbar`가 함께 갱신됩니다. 확인 당시 고정된 nixpkgs/26.05는 2026.3.846.0, nixpkgs unstable도 2026.8.2110.0으로 upstream보다 뒤처져 있어 별도 overlay를 사용합니다. `cloudflared`, Wrangler, workerd 등 사용하지 않는 제품을 새로 설치하지는 않습니다.

- 최신 버전 확인: [Cloudflare Linux 안정판](https://developers.cloudflare.com/cloudflare-one/team-and-resources/devices/cloudflare-one-client/download/), [공식 amd64 패키지·SHA256](https://pkg.cloudflareclient.com/dists/noble/main/binary-amd64/Packages), [arm64](https://pkg.cloudflareclient.com/dists/noble/main/binary-arm64/Packages).
- 다음 갱신 시 모듈의 버전과 두 아키텍처의 SHA256을 함께 변경하고 빌드하세요. `nix flake update`만으로 이 고정 버전이 바뀌지는 않습니다.
- 적용: `sudo nixos-rebuild switch --flake .#<hostname>`. **WARP를 통한 SSH 세션은 데몬 재시작 때 끊길 수 있으므로 로컬 콘솔이나 별도 복구 경로를 확보하세요.** 등록 정보는 그대로 유지하며 다시 등록할 필요가 없습니다.
- 적용 후 `warp-cli --version`, `warp-cli status`, `systemctl status cloudflare-warp`로 확인하세요.

## 공통 데스크톱과 상단바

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

세 기기 모두 로그인하면 Bongo Cat이 메뉴 막대 가운데의 빈 공간에서 활성 창을 따라다니며 키 입력에 맞춰 움직입니다. 키보드는 자동으로 감지합니다. 처음 적용한 뒤에는 로그아웃하고 다시 로그인해 `input` 그룹 권한을 적용하세요. 이 그룹은 키보드 입력 장치에 접근할 수 있으므로 신뢰하는 사용자에게만 부여하세요. 문제가 있으면 `id -nG`와 `systemctl --user status wayland-bongocat-follow-focus`로 확인합니다.

## `thinkpad-t14-gen2` 노트북 클라이언트

작업용 PC와 같은 단축키, 로그인 화면, 상단바, 한글 입력기와 배경화면을 사용합니다. 배터리 잔량(%)은 노트북 상단바에만 표시됩니다. Cloudflare WARP는 **클라이언트 전용**이며 미니PC의 포워딩·NAT·고정 IP·방화벽 신뢰 인터페이스나 Orca 서버 서비스를 사용하지 않습니다. Orca ADE는 앱 메뉴에서 실행하는 GUI 클라이언트입니다. AppImage는 첫 실행 전 노트북에서 `sudo systemctl start orca-ade-update.service`로 수동 설치해야 합니다.

```sh
sudo nixos-rebuild build --flake .#thinkpad-t14-gen2
sudo nixos-rebuild switch --flake .#thinkpad-t14-gen2
warp-cli registration new stringju  # 해당 조직에 등록할 때만 (브라우저 인증)
warp-cli connect
```

WARP 조직 등록 정보는 노트북의 로컬 상태에 저장됩니다. 노트북의 `synps/2-synaptics-touchpad`에만 Hyprland 포인터 감도 `0.6`을 적용합니다. 트랙포인트(`tpps/2-elan-trackpoint`)와 외장 마우스 감도는 그대로 유지합니다.

## `stringju-work` Orca 원격 서버

이 호스트에서는 부팅 시 `stringju` 사용자로 `orca serve`가 시작됩니다. WARP 인터페이스의 현재 IPv4를 연결 주소로 사용하며, 포트 6768은 기존 방화벽 설정상 **WARP를 통해서만** 접근할 수 있습니다. 로그인·GUI 창 없이 동작하며 앱 메뉴의 Orca 항목은 설치하지 않습니다. AppImage의 FHS 셸이 붙이는 `appimage-run-fhsenv:` 프롬프트 접두사도 제거해 원격 터미널에 `stringju@stringju-work`가 표시되도록 했습니다. `git`, `gh`, `ps`, `Xvfb`를 Orca AppImage 실행 환경에 포함해 프로젝트 탐색 및 헤드리스 시작 오류를 방지합니다. 자동 최신 버전 다운로드 타이머는 예기치 않은 버전·프로토콜 변경을 막기 위해 제거했습니다.

같은 사용자 프로필을 사용하는 GUI와 `orca serve`를 동시에 실행하지 마세요. 원격 터미널은 서버 재시작 후 새 셸을 열어야 변경된 프롬프트가 보입니다.

```bash
cd ~/nix/dotfiles
sudo nixos-rebuild switch --flake .#stringju-work
systemctl status orca-serve --no-pager
journalctl -u orca-serve -b --no-pager -n 80
```

서버 로그의 **새 페어링 URL은 비밀이므로 공유하지 마세요.** MacBook Orca의 Settings → Remote Orca Servers에서 새 서버를 등록하거나 기존 연결을 확인하세요. MacBook에서도 WARP를 켜고, 연결이 안 되면 `nc -vz <로그에 표시된 WARP IP> 6768`로 도달 여부를 검사하세요. 해당 조직의 사설망 라우팅 정책이 이 장치 간 통신을 허용해야 합니다. 기존 GUI가 사용한 주소/연결 토큰은 서버 모드 전환 후 다시 페어링해야 할 수 있습니다.

업데이트는 수동으로만 실행합니다. 먼저 서버를 중지하고 백업을 확인한 뒤 `sudo systemctl start orca-ade-update.service`, `sudo systemctl start orca-serve.service` 순서로 진행하세요.

## 규칙

- 여러 기기에 공통으로 쓰는 설정은 `modules/nixos/common.nix`에 둡니다.
- hostname, hardware, bootloader, GPU, 디스크, 기기별 패키지는 `hosts/<hostname>/configuration.nix`에 둡니다.
- `/etc/nixos/hardware-configuration.nix`는 기기마다 다르므로 반드시 host 디렉터리에 따로 보관합니다.
- 비밀번호, 토큰, 개인 키 같은 비밀정보는 git에 커밋하지 않습니다.
