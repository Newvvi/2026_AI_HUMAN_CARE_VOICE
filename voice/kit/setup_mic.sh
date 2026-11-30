#!/bin/bash
# 마이크 보드(reSpeaker 2-Mics HAT V2.0) 드라이버 설정
# 새 파이에서 마이크가 안 잡히거나 녹음값이 전부 0일 때: 파이가 이 보드를 다른 보드로 알고 있는 경우가 대부분이에요.
# 사용: bash setup_mic.sh
# 종료 코드: 0 = 정상 / 10 = 설정을 바꿨으니 재부팅 필요 / 1 = 해결 못 함
cd "$(dirname "$0")"
SUDO=${SUDO-sudo}
CARD=seeed2micvoicec
if [ -n "$CONFIG_TXT" ]; then CFG=$CONFIG_TXT; OVL=${OVERLAY_DST:-$(dirname "$CFG")/overlays}
elif [ -f /boot/firmware/config.txt ]; then CFG=/boot/firmware/config.txt; OVL=/boot/firmware/overlays
else CFG=/boot/config.txt; OVL=/boot/overlays; fi
ok()   { echo -e "\033[32m  ✓ $*\033[0m"; }
warn() { echo -e "\033[33m  ! $*\033[0m"; }
has_card() { arecord -l 2>/dev/null | grep -q "$CARD"; }

echo "== 마이크 보드 확인"
if has_card; then
  ok "reSpeaker 드라이버 정상 ($CARD)"
  bash mic_mixer.sh apply
  exit 0
fi

echo "  reSpeaker 카드($CARD)가 보이지 않아요. 지금 녹음 장치:"
arecord -l 2>/dev/null | grep -E '^(card|카드)' | sed 's/^/    /' || true
[ -n "$(arecord -l 2>/dev/null | grep -E '^(card|카드)')" ] || echo "    (없음)"
[ -f "$CFG" ] || { echo "  설정 파일을 찾지 못했어요: $CFG"; exit 1; }

CHANGED=0; BACKED=0
backup() { [ $BACKED = 1 ] || { $SUDO cp -a "$CFG" "$CFG.bak_$(date +%Y%m%d_%H%M%S)"; BACKED=1; echo "  (원래 설정은 $CFG.bak_* 에 백업)"; }; }
addline() { grep -qxF "$1" "$CFG" || { backup; echo "$1" | $SUDO tee -a "$CFG" >/dev/null; echo "  + $1"; CHANGED=1; }; }

# 1) 충돌하는 다른 보드 설정 끄기 (구글 AIY 보이스 HAT 설정이 있으면 이 보드의 칩이 켜지지 않음)
if grep -qE '^[[:space:]]*dtoverlay=googlevoicehat' "$CFG"; then
  backup
  $SUDO sed -i -E 's/^([[:space:]]*dtoverlay=googlevoicehat)/#\1/' "$CFG"
  ok "구글 보이스 HAT 설정을 껐어요 (이 보드와 맞지 않는 설정)"; CHANGED=1
fi
OTHERS=$(grep -nE '^[[:space:]]*dtoverlay=.*(hifiberry|iqaudio|audioinjector|i-sabre|adau|max98357|pisound|justboom|allo)' "$CFG" || true)
[ -z "$OTHERS" ] || { warn "다른 오디오 보드 설정이 있어요. 이 보드와 같이 쓸 수 없으면 앞에 #을 붙여 끄세요:"; echo "$OTHERS" | sed 's/^/      /'; }

# 2) reSpeaker V2.0 설정 넣기 (키트에 담아 온 R1의 설정을 그대로 사용)
install_from_seeed() {
  warn "키트에 마이크 설정 파일(mic/overlay)이 없어요 → Seeed 공식 저장소에서 만듭니다 (인터넷 필요, 이 방법은 확인되지 않았어요)"
  $SUDO apt-get install -y -qq device-tree-compiler git >/dev/null 2>&1 || return 1
  local D=/tmp/seeed-linux-dtoverlays F N
  rm -rf "$D"; git clone --depth 1 -q https://github.com/Seeed-Studio/seeed-linux-dtoverlays "$D" || return 1
  F=$(ls "$D/overlays/rpi" 2>/dev/null | grep -i "2mic.*v2.*\.dts$" | head -1)
  [ -n "$F" ] || { warn "V2.0용 파일을 못 찾았어요: ls $D/overlays/rpi | grep -i 2mic 결과를 알려 주세요"; return 1; }
  N=${F%.dts}; N=${N%-overlay}
  dtc -@ -I dts -O dtb -o "/tmp/$N.dtbo" "$D/overlays/rpi/$F" 2>/dev/null && $SUDO cp "/tmp/$N.dtbo" "$OVL/" || return 1
  addline "dtoverlay=$N"
}
if ls mic/overlay/*.dtbo >/dev/null 2>&1 && [ -s mic/config_lines.txt ]; then
  for f in mic/overlay/*.dtbo; do $SUDO cp "$f" "$OVL/"; done
  ok "마이크 설정 파일 설치: $(ls mic/overlay | tr '\n' ' ')"
  while IFS= read -r line; do [ -n "$line" ] && addline "$line"; done < mic/config_lines.txt
else
  install_from_seeed || { echo "  마이크 설정을 만들지 못했어요. bash diagnose.sh 결과를 알려 주세요."; exit 1; }
fi
addline "dtparam=i2s=on"
addline "dtparam=i2c_arm=on"

if [ $CHANGED = 1 ]; then
  echo
  warn "마이크 설정을 바꿨어요. 재부팅이 필요해요:  sudo reboot"
  echo "     재부팅 후 다시:  bash setup_mic.sh   →   bash check_mic.sh"
  exit 10
fi
warn "설정은 이미 들어 있는데 카드가 안 보여요. HAT가 40핀에 단단히 꽂혀 있는지 확인하고, 아래를 알려 주세요:"
echo "     bash diagnose.sh"
exit 1
