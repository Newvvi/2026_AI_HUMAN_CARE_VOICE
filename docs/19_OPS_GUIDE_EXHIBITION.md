# 19. 전시 운영 안내 (음성 파트)

> 독거노인 위험 감지 및 알림 시스템 · 음성 파트(박지원) · 2026-12-04 작성
> 전시: 12/17~18 · 저장소 커밋 기준 `3083e4c`

이 문서는 **지금 쓰는 파이를 그대로 전시에 가져가는 경우**의 운영 방법입니다.
`[PC]`는 노트북 PowerShell, `[파이]`는 SSH로 접속한 파이 창에서 실행합니다.

---

## 0. 기본 정보

| 항목 | 값 |
|---|---|
| 파이 | 라즈베리파이5, 계정 `<사용자>`, reSpeaker 2-Mics HAT |
| 파이 IP | `<파이IP>` — **전시장에서는 현장 네트워크에서 다시 확인** (아래 0-1) |
| 키트 위치 | `~/voice_kit` (감지 서비스가 이 폴더에서 실행됨, **지우거나 덮어쓰지 말 것**) |
| 감지 서비스 | `kws` (전원을 켜면 자동 시작, 멈추면 5초 뒤 재시작) |
| 설정 | 기준 0.95, 게이트 `gate_rel_db 10` (D52), 절대 -65 dBFS |
| MQTT | 브로커는 음성 파이, 알림 `home/alert/audio`, 상태 `home/status/audio`, 계정 audio / vision / app |
| 클립 서버 | `http://<파이IP>:8080/clips/` |

### 0-1. 전시장에서 파이 IP 찾기

파이에 모니터·키보드를 연결하거나, 공유기 관리 화면에서 파이 이름을 찾습니다. 파이에서:

```bash
hostname -I
```

> IP가 바뀌면 앱(받는 쪽)의 브로커 주소도 바뀌어야 합니다. **전시장 네트워크와 앱 설정은 팀과 미리 맞춰 둘 것.**
> 노트북의 SSH 끊김 방지 설정(`~/.ssh/config`: `ServerAliveInterval 30`, `ServerAliveCountMax 6`)은 이 PC에만 있습니다. 다른 노트북을 쓰면 같은 설정을 넣으세요.

---

## 1. 시연 전 3분 점검 (매일 시작할 때)

```bash
cd ~/voice_kit
bash preflight.sh        # ✗가 하나도 없어야 함 (기기·시간·네트워크·마이크·MQTT·서비스·코드·전원)
bash check_mic.sh        # "✓ 마이크 정상" 확인. 직류(DC) 경고·"바닥 소리가 커요"가 있으면 먼저 해결
```

그다음 마이크에서 1m, 평소 목소리로 **"도와주세요" 3번** → 아래 시연 화면에서 `[감지]` 3번 확인.

안 되면: `bash diagnose.sh`, 그리고 `bash run_mic.sh --scores ~/scores.csv` 로 기록을 남긴다.

---

## 2. 현장 시연: 실시간 감지 → JSON → MQTT → 앱

노트북에서 PowerShell 창 2개를 엽니다.

| 창 | 명령 | 보이는 것 |
|---|---|---|
| 창 1 `[PC]→[파이]` | `ssh <사용자>@<파이IP>` → `cd ~/voice_kit && bash service.sh logs` | 감지 → JSON → `MQTT: 전송` |
| 창 2 `[PC]→[파이]` | `ssh <사용자>@<파이IP>` → `cd ~/voice_kit && bash watch.sh` | 브로커에 도착한 JSON (앱과 같은 방식, 읽기 전용) |
| 브라우저 | 창 2의 `clip_url` 붙여 넣기 | 감지된 순간의 소리 재생 |

**시연 순서:** 말하기("도와주세요") → 창 1에 `[감지]`와 JSON → 창 2에 같은 JSON 도착 → 앱 알림 → `clip_url` 재생

보내는 JSON 예:

```json
{"incident_id": "A_261201143012", "confidence": 0.99,
 "occurred_at": "2026-12-01T14:30:12+09:00",
 "clip_url": "http://<파이IP>:8080/clips/A_261201143012.wav"}
```

- `occurred_at`, `incident_id`는 **말을 시작한 시각** 기준 (앱이 영상 알림과 10초 안에 겹치는지로 긴급 판단).
- 창은 `Ctrl+C`로 닫아도 감지 서비스는 계속 돕니다 (logs·watch는 보기만 함).
- **`bash run_mic.sh`를 따로 켜지 말 것.** 서비스와 겹치면 마이크·8080 포트가 충돌합니다 (스크립트가 막아 주지만 시연 중에는 혼란).

### 설명용 결과 (12/4 기준)

| 시험 | 결과 |
|---|---|
| 소음 속(바닥 -63.5 dBFS), 3m 보통 목소리 | 게이트 15: 12회 중 8~11회 → **게이트 10: 12/12** |
| 소음만 10분 | 오경보 0 (모델 점수 0.96~1.00 → 재학습 불필요, D52) |
| 추가 녹음 키트 시험 (조용한 방, 1m·3m 16개) | 16/16 `ok`, 소음 대비 차이 28.9~42.2 dB |

**한계 (질문 받으면 솔직하게):** 한 사람 목소리 중심, 오경보는 10분만 측정, 큰 소음(-45 dBFS) 환경은 미측정.

---

## 3. 비상 시연: 마이크가 안 될 때 (녹음해 둔 샘플로)

`run_test.sh`는 저장된 위급 말 샘플(본인 목소리 8개 + 배경)을 흘려 보내 **실제와 똑같이** 감지 → 클립 저장 → MQTT 전송을 합니다.

> ⚠ `run_test.sh`는 서비스와 **같은 8080 포트와 같은 MQTT 이름(voice-pi)** 을 씁니다. 서비스가 켜져 있으면 충돌하므로 **반드시 서비스를 먼저 멈추고**, 끝나면 다시 켭니다.

```bash
cd ~/voice_kit
bash service.sh stop          # 1) 서비스 멈춤
bash run_test.sh              # 2) 엔터마다 샘플 하나 / 번호+엔터 / q+엔터 = 끝
                              #    자동: bash run_test.sh --auto 60  (60초마다)
bash service.sh start         # 3) 끝나면 반드시 다시 켜기
systemctl is-active kws       # 4) active 확인
```

창 2의 `watch.sh`는 그대로 두면 됩니다.

---

## 4. 추가 목소리 녹음 (다른 사람이 필요할 때)

**녹음 전 반드시:** 동의서([14](14_RECORDING_CONSENT_TEMPLATE.md)) 서명. 만 18세 미만은 보호자 동의도 함께. 이름은 **가명** 사용.

```bash
cd ~/voice_kit
bash voice_record.sh 화자2      # 이름(가명)을 주면 바로 시작, 안 주면 물어봄
```

- 감지 서비스는 **자동으로 잠시 멈췄다가** 끝나면 다시 켜집니다 (끝난 뒤 `systemctl is-active kws`로 `active` 확인).
- 순서: 연습 2번(저장 안 함) → 1m에서 8번 → 3m에서 8번 (4가지 말 × 2번씩), 약 3분.
- "3, 2, 1" 뒤 초록색 **"지금 말하세요!"** 가 나오면 4초 안에 한 번 말합니다.
- 조용한 환경에서 합니다 (소음을 틀면 `above_quiet_db`가 낮아져 판정이 어려움).
- 결과: `~/voice_rec/<날짜시간>_<이름>/` 에 파일 16개 + `labels.csv`.

결과 확인 `[파이]`:

```bash
cat ~/voice_rec/<폴더>/labels.csv     # ok=1, above_quiet_db 대부분 30 이상이면 합격
```

PC로 가져오기 `[PC]`:

```powershell
scp -r <사용자>@<파이IP>:~/voice_rec/<폴더> "$HOME\Desktop\"
```

- 소리 파일은 **GitHub·메신저·클라우드에 올리지 않음.** 동의서의 보관 장소·기간을 따름.
- PC로 옮긴 뒤 파이의 원본은 지웁니다: `rm -rf ~/voice_rec/<폴더>`

---

## 5. 백업 키트 `voice_kit_1204.zip` (파이가 고장 났을 때만)

- 내용: 감지 서비스·모델·스크립트·안내서·MQTT 설정·마이크 보드 설정 + 비상 시연 샘플 (파일 36개, 1.7MB)
- 빠진 것: `.venv`(설치 때 다시 만듦), `data`(감지 기록·클립), `.bak`
- 보관: PC와 전시용 저장장치에만. **외부에 올리지 않음** (본인 목소리 샘플, MQTT 비밀번호 포함)

> ⚠ **지금 쓰는 파이에서는 풀지 마세요.** 운영 중인 `~/voice_kit`를 덮어씁니다. 새 파이에서만 씁니다.
> ⚠ 저장소의 `build_kit.sh`는 실행하지 마세요. 시작할 때 `~/voice_kit`를 통째로 지웁니다.

새 파이에 설치 `[파이]`:

```bash
cd ~ && unzip voice_kit_1204.zip && cd voice_kit     # unzip이 없으면: python3 -m zipfile -e voice_kit_1204.zip .
bash install.sh          # 2~5분. "재부팅"이 나오면 sudo reboot 후 bash setup_mic.sh
bash check_mic.sh        # 마이크 확인
bash service.sh install  # 자동 실행 등록
bash watch.sh            # 받는 쪽 화면 (다른 창)
```

---

## 6. 자주 쓰는 명령

| 하고 싶은 것 | 명령 `[파이]` |
|---|---|
| 서비스 상태 | `systemctl is-active kws` 또는 `bash service.sh status` |
| 감지 기록 실시간 | `bash service.sh logs` |
| 서비스 멈춤 / 켜기 / 재시작 | `bash service.sh stop` / `start` / `restart` |
| 감지 내역 파일 | `~/voice_kit/data/events.csv` |
| 1분마다 판단 시간·온도 | `~/voice_kit/data/stats.csv` |
| 클립 | `~/voice_kit/data/www/clips/` |

모든 `.sh`는 `bash 파일명`으로 실행합니다 (실행 권한이 없어도 됨).

---

### 6-1. 알아 둘 점 (12/4 밤 점검)

| 주제 | 내용 |
|---|---|
| 전원을 켠 직후 시계 | 파이 5에는 시계 배터리가 없어, 켠 직후에는 마지막으로 저장된 시각으로 시작하고 인터넷이 연결되면 맞춰집니다. 감지 시각 계산은 이를 견디도록 고쳤지만(D54), 인터넷이 없으면 시계가 틀린 채라 영상 파이·앱과 시각이 어긋날 수 있습니다. 시작할 때 `date`와 `timedatectl`(`System clock synchronized: yes`)을 확인하세요. |
| 알림이 늦게 오는 경우 | 감지 서비스는 말이 끝난 뒤(0.6초 조용 + 1초) 또는 감지 후 최대 8초에 알림을 보냅니다. 길게 말하면 말 시작부터 앱 도착까지 최대 약 10초가 걸립니다. 시연은 "도와주세요"를 한 번 짧게 말하세요(1~3초). |
| 팬 | 약 50℃에서 켜져 약 46~47℃에서 꺼집니다(출력 75/255, 약 2,000 RPM). 평소 감지만 돌릴 때는 42~48℃라 대부분 꺼져 있습니다. 팬이 돌아도 마이크 바닥 소리는 올라가지 않았습니다(E-321). |
| 접속 | SSH와 VNC를 모두 씁니다. VNC는 뷰어(TigerVNC 등)에서 파이 IP로 접속하고 파이 계정으로 인증합니다. 모니터·키보드를 연결해도 화면이 뜹니다. 불특정 다수가 쓰는 전시장 Wi-Fi에서는 VNC를 끄는 것을 검토하세요(`sudo raspi-config nonint do_vnc 1`, 다시 켜기는 `… do_vnc 0`). |
| 자동 업데이트 | 타이머를 껐습니다. 패키지 업그레이드(`full-upgrade`)는 하지 마세요. |
| 끄기 | SSH에서 `sudo shutdown -h now` 후 초록 불이 꺼지면 전원을 뽑는 것이 가장 안전합니다. 전원 버튼의 동작(한 번·두 번·길게)은 OS 종류에 따라 다르고 이 파이에서는 확인하지 못했습니다. |
| 성능 확인 | 감지 서비스가 켜진 상태에서 `bash perf_log.sh 10 이름표`(저장소 `voice/tools/`), 팬은 `bash fan_test.sh`. 결과는 `~/perf_logs/`에 CSV로 저장됩니다. |

## 7. 남은 일 (12/4 기준)

- [x] 시연 리허설 (12/4, 집): 4번 말해 4번 도착, `clip_url` 재생 확인 (E-316)
- [ ] 파이 시험 파일 정리 — `~/field_tests/*_<이름>`(다른 사람 녹음은 동의서 기준), `~/voice_rec/<날짜>_시험`, near_miss 클립, 임시 폴더 `~/kit_build`. **`~/voice_kit/kws_service.json.bak`은 지우지 않는다** (게이트를 되돌릴 때 사용, D52)
- [ ] 다음 주: 팀 전체 최종 테스트 (전시장 네트워크·앱 브로커 주소 확인)
- 마이크는 전시까지 본인 보관, 모든 시험은 10~30분 단위

참고: [키트 전체 안내 voice/kit/README](../voice/kit/README.md), [14 동의서](14_RECORDING_CONSENT_TEMPLATE.md), [17 인계 요약](17_HANDOFF_SUMMARY.md), [D52 게이트 10](02_DECISIONS.md), [D53 운영 방식](02_DECISIONS.md)
