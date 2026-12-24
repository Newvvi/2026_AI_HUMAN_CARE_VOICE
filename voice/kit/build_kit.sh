#!/bin/bash
# 음성 파이(R1)에서 키트 zip 만들기:  bash ~/AI_HUMAN_CARE/voice/kit/build_kit.sh   → ~/voice_kit.zip
# - 감지 서비스·모델·실행 스크립트·안내서 + R1의 실제 MQTT 설정(계정 권한)을 그대로 담는다
# - 만드는 곳은 ~/kit_build. 운영 중인 ~/voice_kit 는 읽기만 하고 건드리지 않는다
# - MQTT 비밀번호: 환경변수 MQTT_PW → 운영 중인 ~/voice_kit/kws_service.json 순서로 찾는다 (저장소에는 없음)
#     처음 만들 때:  MQTT_PW='정한 비밀번호' bash build_kit.sh
set -e
VOICE="$(cd "$(dirname "$0")/.." && pwd)"
NAME=voice_kit
LIVE=~/$NAME
WORK=~/kit_build
OUT=$WORK/$NAME
if [ -z "$MQTT_PW" ] && [ -f "$LIVE/kws_service.json" ]; then
  MQTT_PW=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8"))["mqtt"]["password"], end="")' "$LIVE/kws_service.json")
fi
[ -n "$MQTT_PW" ] || { echo "MQTT 비밀번호가 없어요. 이렇게 정해 주세요:  MQTT_PW='비밀번호' bash $0"; exit 1; }
rm -rf "$OUT" && mkdir -p "$OUT/model" "$OUT/samples" "$OUT/mqtt/conf.d"
cp "$VOICE/pi/kws_service.py" "$OUT/"
cp "$VOICE"/pi/model/* "$OUT/model/"
for f in install.sh setup_mic.sh mic_mixer.sh check_mic.sh diagnose.sh service.sh field_test.sh field_session.sh voice_record.sh preflight.sh mic_device.sh mqtt_pw.sh run_mic.sh run_test.sh watch.sh README.md; do cp "$VOICE/kit/$f" "$OUT/"; done
cp "$VOICE/kit/mqtt/mosquitto.conf" "$VOICE/kit/mqtt/acl" "$OUT/mqtt/"

echo "== MQTT 설정: R1에서 지금 쓰는 설정을 그대로 담기 (sudo 비밀번호를 물을 수 있음)"
ACL_PATH=$(grep -h '^acl_file' /etc/mosquitto/conf.d/*.conf 2>/dev/null | awk '{print $2}' | head -1)
if [ -n "$ACL_PATH" ] && sudo test -r "$ACL_PATH"; then
  sudo cat "$ACL_PATH" > "$OUT/mqtt/acl"
  for f in /etc/mosquitto/conf.d/*.conf; do cp "$f" "$OUT/mqtt/conf.d/"; done
  echo "  ✓ R1 설정 사용: $(ls /etc/mosquitto/conf.d/*.conf | xargs -n1 basename | tr '\n' ' ')+ $ACL_PATH"
else
  cp "$VOICE/kit/mqtt/voice_kit.conf" "$OUT/mqtt/conf.d/"
  echo "  ! R1 설정을 읽지 못해 키트 기본 설정(v1.1.0 형식) 사용"
fi
echo "  계정: $(grep -E '^user ' "$OUT/mqtt/acl" | awk '{print $2}' | tr '\n' ' ')"

echo "== 마이크 설정: 이 파이(R1)의 마이크 보드 설정과 입력 설정을 담기"
bash "$VOICE/kit/collect_mic.sh" "$OUT/mic"

cat > "$OUT/kws_service.json" <<'JSON'
{
 "model_dir": "model", "model": "r3_tcresnet.onnx", "config": "r3_tcresnet_config.json",
 "thr": 0.95, "gate_rel_db": 10.0, "gate_abs_dbfs": -65.0,
 "device": "plughw:CARD=seeed2micvoicec,DEV=0",
 "http_port": 8080, "public_host": "",
 "pre_s": 10.0, "post_s": 1.0, "max_clips": 300,
 "mqtt": {"host": "localhost", "port": 1883, "topic": "home/alert/audio", "username": "audio", "password": "",
          "tls": false, "client_id": "voice-pi", "status_topic": "home/status/audio"},
 "near_miss_thr": 0.30, "near_miss_max": 200,
 "data_dir": "data"
}
JSON
MQTT_PW="$MQTT_PW" python3 - "$OUT/kws_service.json" <<'PY'
import json, os, sys
p = sys.argv[1]
c = json.load(open(p, encoding="utf-8"))
c["mqtt"]["password"] = os.environ["MQTT_PW"]
json.dump(c, open(p, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
PY
echo "== 마이크 없는 시험용 샘플"
if [ -f ~/own_test/labels.csv ]; then                      # 녹음 원본이 있으면 실제 모델로 감지되는 위급 말만 골라 새로 만든다
  PY=python3; [ -x "$LIVE/.venv/bin/python" ] && PY="$LIVE/.venv/bin/python"
  "$PY" "$VOICE/kit/make_samples.py" "$OUT/samples" "$OUT"
elif ls "$LIVE"/samples/*.wav >/dev/null 2>&1; then         # 없으면 운영 중인 키트의 샘플을 그대로 쓴다
  cp "$LIVE"/samples/*.wav "$OUT/samples/"; echo "  ✓ 운영 중인 키트의 샘플 $(ls "$OUT/samples" | wc -l)개를 담았어요"
else
  echo "  ! 샘플이 없어요 (run_test.sh만 쓸 수 없고 나머지는 그대로 동작해요)"
fi
rm -rf "$OUT/data" "$OUT/__pycache__"
chmod +x "$OUT"/*.sh
rm -f ~/$NAME.zip
( cd "$WORK" && python3 -m zipfile -c ~/$NAME.zip $NAME )
echo
echo "✓ ~/$NAME.zip ($(du -h ~/$NAME.zip | cut -f1))"
echo "PC(PowerShell)에서 받기:  scp $(id -un)@$(hostname -I | awk '{print $1}'):~/$NAME.zip \"\$HOME\\Desktop\\\""
