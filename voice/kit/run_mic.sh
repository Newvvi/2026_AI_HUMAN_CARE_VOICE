#!/bin/bash
# 마이크로 실제 감지: 위급 말 → 클립 저장 → JSON을 MQTT(home/alert/audio)로 전송
# 사용: bash run_mic.sh     (멈추기: Ctrl+C) / 장치 지정: MIC_DEVICE=plughw:1,0 bash run_mic.sh
# 옵션은 그대로 넘어가요:  bash run_mic.sh --thr 0.8 --scores ~/scores.csv
cd "$(dirname "$0")"
[ -x .venv/bin/python ] || { echo "먼저 bash install.sh 를 실행하세요."; exit 1; }
if [ -z "$KIT_SERVICE" ]; then     # 자동 실행(서비스)이 아닌, 사람이 직접 켠 경우: 이미 돌고 있으면 겹치지 않게 막음
  if systemctl is-active --quiet kws 2>/dev/null; then
    echo "자동 실행(kws)이 이미 마이크를 쓰고 있어요. 같은 프로그램을 또 켜면 마이크·8080 포트가 겹쳐 멈춰요."
    echo "  기록 보기:   bash service.sh logs"
    echo "  직접 켜기:   bash service.sh stop  →  bash run_mic.sh   (끝나면 bash service.sh start)"
    exit 1
  fi
  if pgrep -f "[k]ws_service.py" >/dev/null; then
    echo "kws_service가 이미 실행 중이에요 (다른 창에서 켜 둔 것). 그 창을 Ctrl+C로 끄거나 pkill -f kws_service.py"; exit 1
  fi
fi
source ./mic_device.sh
DEV=$(pick_mic) || { echo "마이크 없이 시험하려면: bash run_test.sh"; exit 1; }
echo "마이크: $DEV"
bash mic_mixer.sh apply 2>/dev/null | tail -1
exec .venv/bin/python kws_service.py --cfg kws_service.json --device "$DEV" "$@"
