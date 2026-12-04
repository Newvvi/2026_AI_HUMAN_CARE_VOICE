#!/bin/bash
# 추가 목소리 녹음 키트: 처음 하는 사람도 화면 안내만 따라 하면 16번(약 3분)으로 끝난다.
# 사용: bash voice_record.sh 화자1        (화자는 가명)
# 연습 2번(저장 안 함) → 1m 8번 → 3m 8번. 말마다 파일이 따로 저장되고 정답표(labels.csv)가 만들어진다.
# 결과: ~/voice_rec/<날짜>_<화자>/   → 학습에 쓸 수 있는 같은 형식. 동의를 받은 사람만, 끝나면 안내대로 옮기고 지운다.
cd "$(dirname "$0")"
WHO=${1:?사용: bash voice_record.sh 화자1}
SEC=${REC_SEC:-4}; WAITS=${REC_WAIT:-3}
DEV=${REC_DEV:-plughw:CARD=seeed2micvoicec,DEV=0}
ARECORD=${ARECORD:-arecord}
PY=./.venv/bin/python; [ -x "$PY" ] || PY=python3
OUT=$HOME/voice_rec/$(date +%Y%m%d_%H%M)_$WHO
PHR=("도와주세요" "살려주세요" "사람 살려" "119 불러주세요")
SVC=0; systemctl is-active --quiet kws 2>/dev/null && SVC=1
cleanup() { [ $SVC = 1 ] && sudo systemctl start kws >/dev/null 2>&1; echo; echo "끝났습니다."; exit 0; }
trap cleanup INT TERM
[ $SVC = 1 ] && { echo "감지 서비스를 잠시 멈춥니다(마이크를 같이 쓸 수 없어서)"; sudo systemctl stop kws; }
level() { "$PY" -c '
import sys,wave,numpy as np
w=wave.open(sys.argv[1]); x=np.frombuffer(w.readframes(w.getnframes()),dtype="<i2").astype(float)/32768
print("%.1f"%(20*np.log10(np.sqrt((x**2).mean())+1e-9)), "%.1f"%(20*np.log10(np.abs(x).max()+1e-9)))' "$1"; }
rec1() {   # 파일 문구 거리 번호
  local f=$1 tries=0
  while :; do
    printf '\n  \033[1;33m▶ [%s %s]  "%s"\033[0m\n' "$3" "$4" "$2"
    for s in 3 2 1; do printf '    %s... ' "$s"; sleep 1; done; printf '\n    \033[1;32m지금 말하세요!\033[0m\n'; printf '\a'
    "$ARECORD" -q -D "$DEV" -f S16_LE -r 16000 -c 1 -d "$SEC" "$f" 2>/dev/null
    read -r rms peak <<<"$(level "$f")"
    if awk "BEGIN{exit !($peak < -45)}"; then
      echo "    소리가 너무 작거나 안 들렸어요 (최대 ${peak} dB). 한 번 더 하겠습니다 (마이크 쪽으로, 또렷하게)"
      tries=$((tries+1)); [ $tries -ge 3 ] && { echo "    3번 해도 작아서 넘어갑니다(기록에 표시)"; return 2; }
    else echo "    OK (소리 크기 ${rms} dB)"; return 0; fi
  done
}
echo "== 화자: $WHO  — 4가지 말을 거리마다 2번씩, 모두 16번 (약 3분)"
echo "   말: ${PHR[*]}"
echo "   \"3, 2, 1\" 뒤 초록색 '지금 말하세요!'가 나오면 4초 안에 한 번 말하세요. 평소 목소리로 실제 도움을 청하듯이."
read -r -p "   녹음 동의를 받았고 준비되면 엔터 " _
echo; echo "[연습 2번: 저장 안 됩니다]"
for i in 0 1; do t=$(mktemp); rec1 "$t" "${PHR[$i]}" 연습 $((i+1))/2; rm -f "$t"; done
mkdir -p "$OUT"; echo "file,speaker,dist,phrase,rms_db,peak_db,ok" > "$OUT/labels.csv"
for D in 1m 3m; do
  echo; echo "=== $D 거리 ==="; read -r -p "  마이크에서 $D 떨어진 곳에 서서 엔터 " _
  n=0
  for rep in 1 2; do for p in "${PHR[@]}"; do
    n=$((n+1)); f="$OUT/${WHO}_${D}_$(printf %02d $n).wav"
    rec1 "$f" "$p" "$D" "$n/8"; ok=$?
    read -r rms peak <<<"$(level "$f")"
    echo "$(basename "$f"),$WHO,$D,$p,$rms,$peak,$([ $ok = 0 ] && echo 1 || echo 0)" >> "$OUT/labels.csv"
  done; done
done
echo; echo "완료: $OUT  ($(ls "$OUT"/*.wav | wc -l)개)"
echo "가져오기(PC):  scp -r user01@<파이IP>:$OUT \"\$HOME\\Desktop\\\""
echo "※ 소리 파일은 GitHub·외부 서비스에 올리지 않습니다. 동의서의 보관 장소·기간을 따르세요."
cleanup
