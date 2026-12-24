#!/bin/bash
# 현장 시험 도우미: 시험 전체를 기록한다 (감지 서비스 + 판단 기록 CSV + 시험 소리 전체 + 메모)
# 사용: bash field_test.sh start [이름]     자동 실행(kws)을 잠시 멈추고 백그라운드로 시작. 끊겨도 계속 돌아요
#       bash field_test.sh note "메모"      누가 무엇을 몇 m에서 말하는지 적어 두기 (시각이 같이 저장됨)
#       bash field_test.sh status           지금 상태 (감지 수, 파일 크기)
#       bash field_test.sh stop             끝내고 자동 실행(kws)을 다시 켬, 가져올 파일 안내
# 동의를 받은 사람의 목소리만 녹음하세요. session.wav에는 시험 중의 모든 소리가 들어갑니다.
cd "$(dirname "$0")"
BASE=~/field_tests; STATE=$BASE/.current
IP=$(hostname -I | awk '{print $1}')
running() { pgrep -f "[k]ws_service.py" >/dev/null; }
case "$1" in
  start)
    if [ -f "$STATE" ] && running; then echo "이미 시험이 진행 중이에요: $(cat $STATE)   (끝내려면: bash field_test.sh stop)"; exit 1; fi
    NAME=${2:-session}; OUT=$BASE/$(date +%Y%m%d_%H%M)_$NAME; mkdir -p "$OUT"
    SVC=0; if systemctl is-active --quiet kws 2>/dev/null; then SVC=1; echo "자동 실행(kws)을 잠시 멈춥니다 (끝나면 다시 켭니다)"; sudo systemctl stop kws; sleep 1; fi
    echo $SVC > "$OUT/.svc_was_active"; echo "$OUT" > "$STATE"; date '+%F %T' > "$OUT/start_time.txt"
    nohup ${FIELD_CMD:-bash run_mic.sh} --scores "$OUT/scores.csv" --record "$OUT/session.wav" > "$OUT/run.log" 2>&1 &
    for i in $(seq 1 25); do grep -q "시험 소리 전체 저장 중" "$OUT/run.log" 2>/dev/null && break; sleep 1; done
    if grep -q "시험 소리 전체 저장 중" "$OUT/run.log"; then
      echo "✓ 시험을 시작했어요: $OUT"
      echo "  메모:  bash field_test.sh note \"화자1 1m 도와주세요 3번\""
      echo "  상태:  bash field_test.sh status      끝내기:  bash field_test.sh stop"
      echo "  (SSH가 끊겨도 계속 기록돼요. 디스크 여유: $(df -h ~ | tail -1 | awk '{print $4}'), 소리 저장은 1시간에 약 115MB)"
    else
      echo "✗ 시작하지 못했어요. 기록:"; tail -8 "$OUT/run.log"; rm -f "$STATE"
      [ $SVC = 1 ] && sudo systemctl start kws; exit 1
    fi ;;
  note)
    [ -f "$STATE" ] || { echo "진행 중인 시험이 없어요 (먼저 bash field_test.sh start)"; exit 1; }
    shift; OUT=$(cat "$STATE"); printf '%s\t%s\t%s\n' "$(date +%s.%N)" "$(date +%H:%M:%S)" "$*" >> "$OUT/notes.txt"
    echo "메모 저장: $(date +%H:%M:%S)  $*" ;;
  status)
    [ -f "$STATE" ] || { echo "진행 중인 시험이 없어요"; exit 0; }
    OUT=$(cat "$STATE"); echo "시험 폴더: $OUT (시작 $(cat "$OUT/start_time.txt"))"
    running && echo "감지 프로그램: 실행 중" || echo "감지 프로그램: 멈춰 있음 ← 확인 필요 (tail $OUT/run.log)"
    echo "감지 $(grep -c '^\[감지\]' "$OUT/run.log")번 | 메모 $(grep -c . "$OUT/notes.txt" 2>/dev/null || echo 0)줄 | 파일: $(du -sh "$OUT" | cut -f1)"
    tail -2 "$OUT/run.log" ;;
  stop)
    [ -f "$STATE" ] || { echo "진행 중인 시험이 없어요"; exit 1; }
    OUT=$(cat "$STATE"); pkill -INT -f "kws_service.py"
    for i in $(seq 1 20); do running || break; sleep 1; done; running && { pkill -TERM -f "kws_service.py"; sleep 2; }
    [ "$(cat "$OUT/.svc_was_active" 2>/dev/null)" = 1 ] && { sudo systemctl start kws && echo "자동 실행(kws)을 다시 켰어요"; }
    rm -f "$STATE"
    echo "== 시험 끝: $OUT"; echo "  감지 $(grep -c '^\[감지\]' "$OUT/run.log")번 | 메모 $(grep -c . "$OUT/notes.txt" 2>/dev/null || echo 0)줄"; ls -la "$OUT" | awk 'NR>1 && $9!="." && $9!=".." {print "  "$5" 바이트  "$9}'
    echo "  가져오기(PC PowerShell):  scp -r $(id -un)@$IP:$OUT \"\$HOME\\Desktop\\\"" ;;
  *) echo "사용: bash field_test.sh start [이름] | note \"메모\" | status | stop"; exit 1 ;;
esac
