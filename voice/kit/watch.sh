#!/bin/bash
# 실시간 확인 창: 브로커에 들어오는 알림(JSON)과 기기 상태를 보여 준다 (계정 app, 읽기 전용, 앱과 같은 방식)
# 음성·영상 알림이 모두 보이고, 넘어가는 원본 JSON도 그대로 나온다.
# 사용: bash watch.sh                 이 파이의 브로커
#       bash watch.sh <파이IP>        다른 파이의 브로커 (비밀번호가 다르면 MQTT_PW='...' bash watch.sh <파이IP>)
cd "$(dirname "$0")"
source ./mqtt_pw.sh
HOST=${1:-localhost}
echo "== $HOST:1883 구독 중 (home/alert/#, home/status/#) — 멈추기: Ctrl+C"
mosquitto_sub -h "$HOST" -u app -P "$(mqtt_pw)" -t 'home/alert/#' -t 'home/status/#' -v | python3 -u -c '
import sys, json, datetime
n = {}
for line in sys.stdin:
    topic, _, body = line.rstrip("\n").partition(" ")
    now = datetime.datetime.now().strftime("%H:%M:%S")
    try:
        m = json.loads(body)
    except ValueError:
        print("[%s] %s = %s" % (now, topic, body), flush=True); continue
    if not isinstance(m, dict) or "incident_id" not in m:
        print("[%s] %s = %s" % (now, topic, body), flush=True); continue
    kind = topic.rsplit("/", 1)[-1]
    n[kind] = n.get(kind, 0) + 1
    print("=" * 60)
    print("[%s 받음] %s   (%s 알림 누계 %d번)" % (now, topic, kind, n[kind]))
    for k in ("incident_id", "confidence", "occurred_at", "clip_url"):
        print("  %-12s %s" % (k, m.get(k)))
    extra = [k for k in m if k not in ("incident_id", "confidence", "occurred_at", "clip_url")]
    if extra:
        print("  그 밖의 항목  %s" % ", ".join("%s=%s" % (k, m[k]) for k in extra))
    print("  원본 JSON    %s" % body, flush=True)
'
