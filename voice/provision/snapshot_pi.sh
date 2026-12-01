#!/bin/bash
# 지금 파이의 설정을 한 파일로 모은다 (읽기 전용 · 비밀번호와 와이파이 비밀번호는 담지 않음)
# 새 SD 카드를 같은 설정으로 만들 때 기준 자료로 쓴다.
# 사용: bash snapshot_pi.sh      →  ~/pi_snapshot_<날짜>.txt
OUT=~/pi_snapshot_$(date +%Y%m%d).txt
CFG=/boot/firmware/config.txt; [ -f $CFG ] || CFG=/boot/config.txt
sec() { echo; echo "## $*"; }
{
echo "# 파이 설정 스냅샷  $(date '+%F %T')"
sec "기기·OS"
echo "호스트 이름: $(hostname) | 사용자: $(whoami)"
( . /etc/os-release 2>/dev/null; echo "OS: $PRETTY_NAME" )
echo "커널: $(uname -r) | 구조: $(uname -m) | $(cat /proc/device-tree/model 2>/dev/null | tr -d '\0')"
python3 --version 2>&1
sec "시간·언어"
timedatectl 2>/dev/null | grep -E "Time zone|NTP service|synchronized"
echo "LANG=$LANG"; grep -E "XKBLAYOUT" /etc/default/keyboard 2>/dev/null; iw reg get 2>/dev/null | grep -m1 country
sec "네트워크 (연결 이름만, 비밀번호 제외)"
echo "주소: $(hostname -I)"
nmcli -t -f NAME,TYPE,AUTOCONNECT connection show 2>/dev/null
iw wlan0 get power_save 2>/dev/null
sec "SSH"
echo "ssh 서비스: $(systemctl is-enabled ssh 2>/dev/null) / $(systemctl is-active ssh 2>/dev/null)"
[ -f ~/.ssh/authorized_keys ] && echo "authorized_keys: $(grep -c . ~/.ssh/authorized_keys)개 (내용은 담지 않음)" || echo "authorized_keys 없음 (비밀번호 로그인)"
grep -rhE "^(PasswordAuthentication|PubkeyAuthentication|PermitRootLogin)" /etc/ssh/sshd_config /etc/ssh/sshd_config.d/ 2>/dev/null
sec "부팅 설정 ($CFG)"
grep -nE '^[[:space:]]*(dtoverlay|dtparam)' $CFG
echo "마이크 보드 설정 파일: $(ls /boot/firmware/overlays /boot/overlays 2>/dev/null | grep -iE 'respeaker|seeed' | tr '\n' ' ')"
sec "오디오·마이크"
arecord -l 2>/dev/null | grep -E '^(card|카드)'
amixer -c seeed2micvoicec sget PGA 2>/dev/null | grep -m1 "Front Left"
amixer -c seeed2micvoicec sget 'ADC HPF Cut-off' 2>/dev/null | grep -m1 Item0
sec "켜져 있는 서비스"
echo "부팅 모드: $(systemctl get-default 2>/dev/null)"
systemctl list-unit-files --state=enabled --no-pager 2>/dev/null | grep -E "^(ssh|mosquitto|kws|NetworkManager|systemd-timesyncd|bluetooth|lightdm|avahi-daemon|cups)" 
sec "MQTT 브로커"
ls /etc/mosquitto/conf.d/ 2>/dev/null
sudo -n cut -d: -f1 /etc/mosquitto/passwd 2>/dev/null | tr '\n' ' ' || true; echo "(계정 이름만. 안 보이면: sudo cut -d: -f1 /etc/mosquitto/passwd)"
sec "파이썬 환경"
for v in ~/asr ~/voice_kit/.venv; do [ -x $v/bin/pip ] && { echo "$v:"; $v/bin/pip list 2>/dev/null | grep -iE "^(numpy|onnxruntime|paho)"; }; done
sec "저장 공간·로그"
df -h / | tail -1; free -h | grep -E "Mem|Swap"
if [ -d /var/log/journal ]; then echo "journal: 영구 저장 ($(journalctl --disk-usage 2>/dev/null | grep -o '[0-9.]*[KMG]'))"; else echo "journal: 휘발성 — 재부팅하면 로그가 사라짐"; fi
sec "프로젝트"
( cd ~/AI_HUMAN_CARE 2>/dev/null && git log --oneline -1 && git remote -v | head -1 ) || echo "~/AI_HUMAN_CARE 없음"
ls -d ~/voice_kit ~/own_test ~/asr 2>/dev/null
sec "주요 패키지"
for p in git mosquitto mosquitto-clients alsa-utils python3-venv i2c-tools device-tree-compiler network-manager unzip; do dpkg -s $p >/dev/null 2>&1 && echo "  ✓ $p" || echo "  - $p (없음)"; done
sec "홈 폴더에서 큰 것"
du -sh ~/* 2>/dev/null | sort -h | tail -6
} > "$OUT" 2>&1
echo "저장: $OUT"
echo "(비밀번호는 담지 않았지만, 다른 사람에게 보내기 전에 한 번 훑어보세요)"
