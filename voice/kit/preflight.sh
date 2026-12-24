#!/bin/bash
# 현장 가기 전·도착 직후 점검: 한 번에 확인하고 ✓(정상) / !(주의) / ✗(고쳐야 함)로 보여 준다
# 사용: bash preflight.sh      ✗가 하나라도 있으면 종료 코드 1
cd "$(dirname "$0")"
source ./mqtt_pw.sh
OK=0; WARN=0; BAD=0
ok()   { echo -e "\033[32m ✓ $*\033[0m"; OK=$((OK+1)); }
warn() { echo -e "\033[33m ! $*\033[0m"; WARN=$((WARN+1)); }
bad()  { echo -e "\033[31m ✗ $*\033[0m"; BAD=$((BAD+1)); }

echo "== 기기·시간"
M=$(cat /proc/device-tree/model 2>/dev/null | tr -d '\0'); A=$(uname -m)
[ "$A" = aarch64 ] && ok "기기: ${M:-?} ($A)" || bad "64비트가 아니에요: $A"
TZN=$(timedatectl 2>/dev/null | awk -F': ' '/Time zone/{print $2}' | awk '{print $1}')
SYN=$(timedatectl 2>/dev/null | awk -F': ' '/synchronized/{print $2}')
[ "$TZN" = Asia/Seoul ] && ok "시간대 Asia/Seoul" || warn "시간대가 ${TZN:-?} (앱이 알림 시각으로 영상·음성을 묶어요)"
[ "$SYN" = yes ] && ok "시간 동기화됨" || warn "시간 동기화 안 됨 (인터넷에 연결되면 맞춰져요)"

echo "== 네트워크"
SSID=$(LANGUAGE=C LC_ALL=C nmcli -t -f ACTIVE,SSID dev wifi 2>/dev/null | awk -F: '$1=="yes"{print $2; exit}')
IP=$(hostname -I | awk '{print $1}')
[ -n "$IP" ] && ok "연결: ${SSID:-유선} / IP $IP" || bad "IP가 없어요 (네트워크 연결 확인)"
if nmcli -t -f NAME connection show 2>/dev/null | grep -qx hotspot; then
  ok "핫스팟 등록됨 (우선순위 $(nmcli -g connection.autoconnect-priority connection show hotspot 2>/dev/null))"
else warn "hotspot 연결이 등록돼 있지 않아요"; fi
PS=$(PATH="$PATH:/usr/sbin:/sbin" iw wlan0 get power_save 2>/dev/null | awk '{print $3}')
[ "$PS" = off ] && ok "와이파이 절전 꺼짐" || warn "와이파이 절전이 꺼져 있지 않아요 (${PS:-확인 불가})"

echo "== 마이크"
if arecord -l 2>/dev/null | grep -q seeed2micvoicec; then
  ok "마이크 카드: seeed2micvoicec"
  MX=$(bash mic_mixer.sh show 2>/dev/null)
  if echo "$MX" | grep -q "PGA): 24" && echo "$MX" | grep -q "HPF): '0.0045xFs'"; then ok "입력 설정: PGA 24, 고역 필터 0.0045xFs (R1과 같음)"
  else warn "입력 설정이 R1 기준(PGA 24, 0.0045xFs)과 달라요: $(echo $MX)"; fi
else bad "reSpeaker 마이크 카드가 안 보여요 (bash setup_mic.sh → 재부팅)"; fi

echo "== MQTT·감지 서비스"
systemctl is-active --quiet mosquitto && ok "MQTT 서버 켜짐" || bad "MQTT 서버(mosquitto)가 꺼져 있어요"
ST=$(mosquitto_sub -h localhost -u app -P "$(mqtt_pw)" -t home/status/audio -C 1 -W 3 2>/dev/null)
case "$ST" in
  online)  ok "음성 상태: online (app 계정으로 받음)";;
  offline) warn "음성 상태가 offline (감지 서비스가 꺼져 있어요)";;
  "")      warn "음성 상태 기록이 없어요 (서비스가 아직 안 켜졌거나 계정 문제)";;
  *)       warn "음성 상태: $ST";;
esac
if systemctl is-active --quiet kws 2>/dev/null; then ok "자동 실행(kws) 켜짐"
elif pgrep -f "[k]ws_service.py" >/dev/null; then ok "감지 프로그램 실행 중 (직접 실행)"
else warn "감지 프로그램이 꺼져 있어요 (bash service.sh install 또는 bash run_mic.sh)"; fi
systemctl is-enabled --quiet kws 2>/dev/null && ok "전원을 켜면 자동 시작 (enabled)" || warn "자동 시작이 꺼져 있어요 (bash service.sh install)"

echo "== 코드·모델"
grep -q "open_record" kws_service.py 2>/dev/null && ok "시험 기록 기능 있음 (--record)" || bad "kws_service.py가 예전 버전이에요 (PC에서 scp로 다시 올리기)"
grep -q "self.dc" kws_service.py 2>/dev/null && ok "DC 제거 있음" || bad "DC 제거가 없는 예전 버전이에요"
[ -f field_test.sh ] && ok "field_test.sh 있음" || bad "field_test.sh가 없어요"
ls model/r3_tcresnet.onnx model/mel_fb.npy model/r3_tcresnet_config.json >/dev/null 2>&1 && ok "모델 파일 있음" || bad "모델 파일이 빠졌어요"

echo "== 저장 공간·전원"
FREE=$(df -BG ~ | awk 'NR==2{gsub("G","",$4); print $4}')
[ "${FREE:-0}" -ge 5 ] && ok "디스크 여유 ${FREE}GB" || warn "디스크 여유가 ${FREE:-?}GB로 적어요"
[ -d /var/log/journal ] && ok "서비스 로그 영구 저장" || warn "서비스 로그가 재부팅하면 사라져요 (journal 영구 저장 설정 필요)"
N=$(ls -d ~/field_tests/*/ 2>/dev/null | wc -l); [ "$N" -gt 0 ] && warn "이전 시험 폴더가 ${N}개 있어요 (필요 없으면 지우기: ls ~/field_tests)"
T=$(vcgencmd get_throttled 2>/dev/null | cut -d= -f2); TC=$(vcgencmd measure_temp 2>/dev/null | grep -o '[0-9.]*' | head -1)
[ "$T" = "0x0" ] && ok "전원 정상 (throttled 0x0)" || warn "throttled ${T:-확인 불가} (과거 또는 지금의 전원·온도 문제)"
if [ -z "$TC" ]; then warn "온도를 읽지 못했어요"
elif awk -v t="$TC" 'BEGIN{exit !(t>=75)}'; then warn "온도 ${TC}℃ (높음)"; else ok "온도 ${TC}℃"; fi

echo; echo "== 결과: ✓ $OK  ! $WARN  ✗ $BAD"
[ $BAD -eq 0 ] && echo "고쳐야 할 항목(✗)은 없어요." || echo "✗ 항목부터 고치세요."
[ $BAD -eq 0 ]
