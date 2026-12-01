#!/bin/bash
# 마이크가 안 될 때 상태를 한 번에 모아 보여 준다 (이 출력을 그대로 복사해서 알려 주세요)
cd "$(dirname "$0")"
CARD=seeed2micvoicec
CFG=/boot/firmware/config.txt; [ -f $CFG ] || CFG=/boot/config.txt
echo "== 1. 기기";        uname -m; cat /proc/device-tree/model 2>/dev/null | tr -d '\0'; echo
echo "== 2. 마이크 설정 줄 ($CFG)"; grep -nE '^[[:space:]]*(dtoverlay|dtparam)' $CFG
echo "== 3. 녹음 장치";    arecord -l 2>/dev/null | grep -E '^(card|카드)' || echo "(없음)"
echo "== 4. 커널 기록 (마이크 칩·I2S)"; dmesg 2>/dev/null | grep -iE "tlv320|aic3|voicehat|seeed|i2s" | tail -8
echo "== 5. 실행 중인 감지 프로그램";   ps aux | grep -E "[k]ws_service|[a]record" || echo "(없음)"; systemctl is-active kws 2>/dev/null
echo "== 6. 입력 설정";    bash mic_mixer.sh show 2>/dev/null
if arecord -l 2>/dev/null | grep -q $CARD; then
  echo "== 7. 소리 값 확인 (2초 녹음, 감지 서비스를 잠시 멈춥니다)"
  W=0; systemctl is-active --quiet kws 2>/dev/null && { W=1; sudo systemctl stop kws; }
  arecord -q -D plughw:CARD=$CARD,DEV=0 -f S16_LE -r 16000 -c 2 -d 2 /tmp/kit_diag.wav 2>&1 | head -2
  PY=python3; [ -x .venv/bin/python ] && PY=.venv/bin/python
  $PY -c "
import wave,numpy as n
w=wave.open('/tmp/kit_diag.wav');x=n.frombuffer(w.readframes(w.getnframes()),'<i2')
print('  샘플 %d개 | 0이 아닌 샘플 %d개 | 최대 %d' % (len(x),(x!=0).sum(),abs(x).max()))
print('  → 0이 아닌 샘플이 0개면 칩이 꺼져 있는 것: 마이크 보드 드라이버(bash setup_mic.sh)' if (x!=0).sum()==0 else '  → 소리 값은 들어오고 있어요')" 2>&1
  [ $W = 1 ] && sudo systemctl start kws
fi
