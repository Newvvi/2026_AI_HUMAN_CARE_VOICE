#!/bin/bash
# 새 SD 카드로 처음 부팅한 파이 4·5(64비트)를 음성 파이로 만드는 기본 세팅 (여러 번 실행해도 안전)
# 사용: bash setup_new_pi.sh [--hostname 이름] [voice_kit.zip 경로]
#   - 시간대(Asia/Seoul)·시간 동기화, 와이파이 절전 끄기, 로그를 재부팅 뒤에도 남기기, 기본 도구 설치
#   - zip 경로를 주면 풀어서 키트 설치(install.sh)까지 이어서 해요
# 시험용:  DRY=1 FORCE=1 bash setup_new_pi.sh   (아무것도 바꾸지 않고 할 일만 보여 줌)
run() { if [ -n "$DRY" ]; then echo "  [하지 않고 보기만] $*"; else "$@"; fi; }
ok()   { echo -e "\033[32m  ✓ $*\033[0m"; }
warn() { echo -e "\033[33m  ! $*\033[0m"; }
HOSTN=""; ZIP=""
while [ $# -gt 0 ]; do case "$1" in --hostname) HOSTN=$2; shift 2;; *) ZIP=$1; shift;; esac; done
[ "$(uname -m)" = aarch64 ] || [ -n "$FORCE" ] || { echo "64비트 Raspberry Pi OS(aarch64)가 필요해요. 지금: $(uname -m)"; exit 1; }
[ "$(id -u)" != 0 ] || { echo "root가 아닌 일반 사용자로 실행하세요 (필요할 때 sudo를 써요)"; exit 1; }

echo "== 1/6 이름·시간"
[ -z "$HOSTN" ] || { run sudo hostnamectl set-hostname "$HOSTN" && ok "호스트 이름: $HOSTN"; }
run sudo timedatectl set-timezone Asia/Seoul && ok "시간대 Asia/Seoul"
run sudo timedatectl set-ntp true && ok "시간 자동 동기화 켬 (앱이 알림 시각으로 사고를 묶어요)"

echo "== 2/6 와이파이 절전 끄기 (오래 켜 두면 연결을 놓칠 수 있어요: 11/18 실제 발생)"
if command -v nmcli >/dev/null 2>&1; then
  nmcli -t -f NAME,TYPE connection show 2>/dev/null | grep ':802-11-wireless$' | cut -d: -f1 | while IFS= read -r c; do
    run sudo nmcli connection modify "$c" 802-11-wireless.powersave 2 && ok "절전 끔: $c"
  done
  run sudo iw wlan0 set power_save off 2>/dev/null || true
else warn "nmcli가 없어요 (NetworkManager 기반이 아닌 OS). 와이파이 절전은 직접 끄세요"; fi

echo "== 3/6 로그를 재부팅 뒤에도 남기기 (현장 시험 때 서비스 로그가 남지 않아 분석이 어려웠어요)"
run sudo mkdir -p /var/log/journal /etc/systemd/journald.conf.d
if [ -n "$DRY" ]; then echo "  [하지 않고 보기만] journald 설정: Storage=persistent, SystemMaxUse=200M"
else printf '[Journal]\nStorage=persistent\nSystemMaxUse=200M\n' | sudo tee /etc/systemd/journald.conf.d/voice.conf >/dev/null; fi
run sudo systemctl restart systemd-journald && ok "journal 영구 저장 (최대 200MB)"

echo "== 4/6 기본 도구"
run sudo apt-get update -qq
run sudo apt-get install -y -qq git unzip alsa-utils i2c-tools python3-venv network-manager >/dev/null && ok "git, unzip, alsa-utils, i2c-tools, python3-venv"

echo "== 5/6 프로젝트 저장소 (코드·문서는 여기서 받기만 해요)"
if [ -d ~/AI_HUMAN_CARE/.git ]; then ok "~/AI_HUMAN_CARE 있음"; else
  run git clone -q https://github.com/Newvvi/2026_AI_HUMAN_CARE_VOICE.git ~/AI_HUMAN_CARE && ok "저장소를 받았어요"; fi

echo "== 6/6 음성 키트"
if [ -n "$ZIP" ] && [ -f "$ZIP" ]; then
  run unzip -q -o "$ZIP" -d ~ && ok "키트를 풀었어요: ~/voice_kit"
  [ -n "$DRY" ] && { echo "  [하지 않고 보기만] cd ~/voice_kit && KIT_YES=1 bash install.sh"; } || { cd ~/voice_kit && KIT_YES=1 bash install.sh; }
else
  warn "voice_kit.zip이 없어요. 드라이브에서 받아 ~에 올린 뒤:  unzip voice_kit.zip && cd voice_kit && bash install.sh"
fi
echo; echo "끝. 다음: 재부팅이 필요하다고 나왔다면 sudo reboot 후  cd ~/voice_kit && bash setup_mic.sh → bash check_mic.sh → bash service.sh install"
echo "끌 때는 'sudo poweroff'로 끈 뒤 전원을 뽑으세요 (바로 뽑으면 카드가 손상될 수 있어요)."
