#!/bin/bash
# 마이크 확인: 장치를 찾고, 조용히 2초 + 말하기 4초를 녹음해서 감지에 충분한지 알려 준다
# 사용: bash check_mic.sh        (MIC_DEVICE=plughw:1,0 bash check_mic.sh 로 장치 지정 가능)
cd "$(dirname "$0")"
source ./mic_device.sh
if systemctl is-active --quiet kws 2>/dev/null; then
  echo "== 자동 실행(kws)이 마이크를 쓰고 있어서 잠시 멈춥니다 (끝나면 자동으로 다시 켭니다)"
  sudo systemctl stop kws; trap 'sudo systemctl start kws' EXIT; sleep 1
fi
echo "== 녹음 장치 목록"
arecord -l 2>/dev/null | grep -E '^(card|카드)' || { echo "  녹음 장치가 없어요. HAT 연결을 확인하고 bash setup_mic.sh 를 실행하세요."; exit 1; }
DEV=$(pick_mic) || exit 1
echo "== 사용할 장치: $DEV"
bash mic_mixer.sh show 2>/dev/null
echo "== 1/2  조용히 2초 (말하지 마세요)"
arecord -q -D "$DEV" -f S16_LE -r 16000 -c 2 -d 2 /tmp/kit_quiet.wav || { echo "  녹음 실패: 다른 프로그램이 마이크를 쓰는 중일 수 있어요 (bash diagnose.sh)"; exit 1; }
echo "== 2/2  지금 평소 목소리로 말하세요: \"도와주세요\" (4초)"
arecord -q -D "$DEV" -f S16_LE -r 16000 -c 2 -d 4 /tmp/kit_speech.wav || { echo "  녹음 실패"; exit 1; }
PY=python3; [ -x .venv/bin/python ] && PY=.venv/bin/python
$PY - <<'PYEOF'
import wave, json, numpy as np, sys
def load(p):
    w = wave.open(p); x = np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, w.getnchannels())[:, 0]
    return x
def frames_db(x):
    f = x[: len(x) // 320 * 320].astype(np.float64).reshape(-1, 320) / 32768.0
    return 10 * np.log10((f ** 2).mean(1) + 1e-12)
q, s = load("/tmp/kit_quiet.wav"), load("/tmp/kit_speech.wav")
if (q != 0).sum() == 0 and (s != 0).sum() == 0:
    print("  ✗ 소리가 전혀 안 들어와요 (값이 전부 0). 마이크 보드의 소리 칩이 꺼져 있는 상태예요.")
    print("    → 마이크 보드 드라이버를 맞추세요:  bash setup_mic.sh   (자세히: bash diagnose.sh)"); sys.exit(2)
dc = float(q.astype(np.float64).mean() / 32768.0)
dc_db = 20 * np.log10(abs(dc) + 1e-12)
q = q.astype(np.float64) - q.astype(np.float64).mean()      # DC를 뺀 뒤의 바닥 소리를 잰다 (서비스도 DC를 빼고 판단함)
s = s.astype(np.float64) - s.astype(np.float64).mean()
floor = float(np.median(frames_db(q))); peak = float(frames_db(s).max())
clip = float((np.abs(s) >= 32000).mean())
print("  조용할 때 바닥 %.1f dBFS | 말소리 최대 %.1f dBFS | 차이 %.0f dB" % (floor, peak, peak - floor))
print("  (참고: 조용한 방의 R1은 바닥 약 -71, 1m 말소리 약 -38~-46 dBFS)")
try:
    gate = float(json.load(open("kws_service.json", encoding="utf-8"))["gate_rel_db"])      # 서비스와 같은 기준 (12/4부터 10dB, D52)
except Exception:
    gate = 10.0
bad = False
if dc_db > -50:
    print("  ! 신호에 직류(DC) 성분이 커요 (%.1f dBFS). 마이크 칩의 고역 필터(HPF)가 꺼져 있을 가능성이 커요 → bash mic_mixer.sh apply  (서비스는 소프트웨어로도 제거해서 감지에는 영향이 없어요)" % dc_db)
if peak - floor < gate:
    print("  ! 말소리가 바닥보다 %.0fdB 이상 커야 감지가 시작돼요. 마이크에 더 가까이, 또렷하게 말하거나 입력 증폭을 올리세요 (README 문제 해결)." % gate); bad = True
elif peak - floor < gate + 5:
    print("  - 감지는 시작되지만 여유가 적어요 (바닥보다 %.0fdB, 기준 %.0fdB). 작게 말하면 놓칠 수 있어요." % (peak - floor, gate))
if clip > 0.001 or peak > -3:
    print("  ! 소리가 너무 커서 찌그러지고 있어요 (%.2f%%). 조금 떨어져서 말하거나 입력 증폭을 낮추세요." % (clip * 100)); bad = True
if floor > -45:
    print("  ! 조용할 때의 바닥 소리가 커요. 시끄러운 곳이거나 입력 증폭이 너무 높아요. 이러면 평소 크기의 말은 감지가 시작되지 않을 수 있어요."); bad = True
if not bad:
    print("  ✓ 마이크 정상. 다음: bash run_mic.sh  (또는 자동 실행: bash service.sh install)")
sys.exit(1 if bad else 0)
PYEOF
