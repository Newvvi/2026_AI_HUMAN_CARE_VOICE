# 음성 위급 감지 키트 (voice_kit)

> 독거노인 위험 감지 시스템 · 음성 파트(박지원) · 최종판 2026-12-24 (라즈베리파이 4·5에서 사용)
> **라즈베리파이에 reSpeaker 마이크 보드(또는 USB 마이크)만 있으면, 이 키트를 풀어서 바로 "음성 파이"로 쓸 수 있습니다.**
> 위급한 말("도와주세요", "살려주세요", "사람 살려", "119 불러주세요")을 들으면 그 순간의 소리를 저장하고, JSON 알림을 MQTT로 보냅니다.

### 급할 때 (순서대로)

`voice_kit.zip`은 저장소에 없습니다. 저장소를 받은 파이에서 먼저 만듭니다(비밀번호는 직접 정합니다).

```bash
MQTT_PW='정한 비밀번호' bash ~/AI_HUMAN_CARE/voice/kit/build_kit.sh     # 0) ~/voice_kit.zip 만들기
cd ~ && unzip voice_kit.zip && cd voice_kit
bash install.sh        # 1) 설치 (2~5분). 마지막에 마이크 보드까지 확인해요. "재부팅"이 나오면 sudo reboot 후 bash setup_mic.sh
bash check_mic.sh      # 2) 마이크 확인 (조용히 2초 + 말하기 4초)
bash service.sh install   # 3) 전원만 켜면 자동으로 감지 시작 (또는 bash run_mic.sh 로 직접 실행)
bash watch.sh          # 받는 쪽 화면 (다른 창에서)
```

---

## 0. 새 파이에서 막히기 쉬운 4가지와 키트의 처리

실제 현장 시험(11/27)에서 겪은 문제를 키트가 알아서 처리합니다.

| 겪은 문제 | 원인 | 키트의 처리 |
|---|---|---|
| 녹음값이 전부 0 (-120 dBFS) | 파이가 마이크 보드를 **다른 보드(구글 AIY 보이스 HAT)로 알고 있어** 소리 칩이 켜지지 않음 | `setup_mic.sh`가 구글 보드 설정을 끄고 reSpeaker V2.0 설정을 넣음 (설치 마지막에 자동 실행, 재부팅 1번 필요) |
| `Device or resource busy`, `Address already in use` (8080) | **같은 프로그램이 두 번 실행** (자동 실행 + 직접 `run_mic.sh`) | `run_mic.sh`가 이미 돌고 있으면 시작하지 않고 안내. `check_mic.sh`는 서비스를 잠시 멈췄다가 자동으로 다시 켬 |
| **말해도 반응이 거의 없음 (게이트가 안 열림)** | 신호에 직류(DC)가 섞이면 감지 문턱이 비정상적으로 높아짐 (11/27 현장에서 -17 dBFS) | 서비스가 DC를 스스로 뺌(12/1). `check_mic.sh`가 `직류(DC) 성분이 커요`라고 알려 줌. 고역 필터는 `bash mic_mixer.sh apply` |
| 소리가 너무 크거나 작음 | 새 파이는 **입력 증폭(PGA)·고역 필터가 R1과 다를 수 있음** (11/27에 말소리가 -5.9 dBFS로 찌그러짐 직전이었는데, 원인이 이것인지는 확인 전) | `mic_mixer.sh`가 R1과 같게(PGA 24, HPF 0.0045xFs, 또는 R1에서 담아 온 전체 설정) 맞춰서 실행 때마다 적용 |

## 0-1. 현장에서 시험하기 전 3분 체크

1. `bash preflight.sh` → ✗가 하나도 없는지 본다 (기기·시간·네트워크·마이크·MQTT·서비스·코드·전원을 한 번에 점검).
2. `bash check_mic.sh` → `✓ 마이크 정상`인지 보고, **`직류(DC)` 경고나 `바닥 소리가 커요`가 있으면 그 내용을 먼저 해결**한다 (11/27 현장에서는 이 점검이 없었다).
3. 마이크에서 1m, 평소 목소리로 **"도와주세요" 3번** → `[감지]`가 3번 나오는지 본다 (집 R1에서는 1m에서 12/12, 3m에서 10/12였다).
4. 안 되면 `bash diagnose.sh`, 그리고 `bash run_mic.sh --scores ~/scores.csv`로 기록을 남겨 알려 준다 (5장).
5. 시험한 **횟수·거리·소음 상황**을 적어 두면 나중에 감지율을 계산할 수 있다 (`field_test.sh`, 아래 5-1).

## 1. 이 키트가 하는 일

```
 마이크 ─▶ 감지 모델 ─▶ 위급 말이면 ─┬─▶ 소리 클립 저장 (http://<파이IP>:8080/clips/…)
                                    └─▶ JSON 알림 ─▶ MQTT 브로커(이 파이, 1883) ─▶ 받는 쪽 (watch.sh, 앱)
```

- **감지 모델**: 직접 설계·학습한 작은 모델(TC-ResNet, 1.2MB). 외부 음성 인식은 쓰지 않습니다. 0.25초마다 최근 3.5초를 보고 판단합니다.
- **MQTT 브로커**: 이 파이가 서버 역할도 합니다(통신 기준 v1.1.0: 계정 audio·vision·app, 브리지 없음).
- **클립**: 말 시작 10초 전부터 말 끝 1초 후까지 저장하고, **저장을 마친 뒤** 알림을 보냅니다. `clip_url`을 브라우저로 열면 들을 수 있습니다.

## 2. 준비물

| 항목 | 조건 |
|---|---|
| 라즈베리파이 | **64비트** Raspberry Pi OS, Lite도 됨 (`uname -m` → `aarch64`). 파이 4와 파이 5에서 시험함 |
| 마이크 | **reSpeaker 2-Mics HAT V2.0**(40핀에 단단히 꽂기) 또는 USB 마이크 |
| 인터넷 | 설치할 때만 필요 (휴대폰 핫스팟 가능) |
| 네트워크 | 받는 쪽 노트북·휴대폰과 **같은 와이파이** |
| 주의 | **영상 파이에는 설치하지 마세요.** 그 파이를 MQTT 브로커로 만듭니다 |

## 3. 설치부터 실행까지

### ① 압축 풀기 → 설치

```bash
cd ~ && unzip voice_kit.zip && cd voice_kit      # unzip이 없으면 python3 -m zipfile -e voice_kit.zip .
bash install.sh
```

여섯 단계가 진행됩니다: 기기 확인 → 프로그램 설치 → 파이썬 환경 → MQTT 계정·권한 → MQTT 시험 → **마이크 보드 확인**.

- 마지막에 `✓ MQTT 보내기·받기 성공`과 이 파이 주소가 나오면 MQTT는 끝입니다.
- 6단계에서 **`마이크 설정을 바꿨어요`**가 나오면: `sudo reboot` → 다시 접속해서 `bash setup_mic.sh` 로 `✓ reSpeaker 드라이버 정상`을 확인합니다.
- 이미 MQTT 설정이 있는 파이면 백업 후 바꿀지 묻습니다. 이 파이를 음성 파이로 쓸 때만 `y`.

### ② 마이크 확인

```bash
bash check_mic.sh
```

"조용히 2초" 동안 말하지 말고, 이어서 "도와주세요"라고 말합니다. 결과 해석:

| 출력 | 뜻 |
|---|---|
| `✓ 마이크 정상` | 다음 단계로 |
| `✗ 소리가 전혀 안 들어와요 (값이 전부 0)` | 마이크 보드 드라이버 문제 → `bash setup_mic.sh` |
| `말소리가 바닥보다 10dB 이상 커야` | 소리가 작음 → 더 가까이, 또는 입력 증폭 올리기 (아래) |
| `감지는 시작되지만 여유가 적어요` | 바닥보다 10~15dB만 큼. 감지는 되지만 작게 말하면 놓칠 수 있음 |
| `찌그러지고 있어요` | 소리가 너무 큼 → 떨어지거나 입력 증폭 낮추기 |
| `바닥 소리가 커요` | 시끄러운 곳이거나 입력 증폭이 높음 |

참고: 조용한 방의 R1은 바닥 약 -71, 1m 말소리 약 -38~-46 dBFS입니다.

### ③ 실행 — 둘 중 하나만 (둘 다 켜면 안 됩니다)

**A. 전원만 켜면 자동 실행 (권장)**
```bash
bash service.sh install        # 한 번만. 이후 전원을 켜면 자동 시작, 멈추면 5초 뒤 재시작
bash service.sh logs           # 감지 기록 보기
```
**B. 직접 실행 (시험용)**
```bash
bash run_mic.sh                # 멈추기 Ctrl+C
```
A를 켜 둔 상태에서 `run_mic.sh`를 실행하면 겹치지 않도록 막고 안내합니다.

1m 거리에서 **"도와주세요"**를 말하면 1~2초 뒤 이렇게 나옵니다.
```
[감지] A_261201143012  말 5.1~6.3초  클립 7.3초  점수 0.99  (감지 후 1.2초 뒤 전송)
  {"incident_id": "A_261201143012", "confidence": 0.99, "occurred_at": "2026-12-01T14:30:12+09:00", "clip_url": "http://192.168.x.x:8080/clips/A_261201143012.wav"}
  MQTT: 전송
```

### ④ 받는 쪽 확인

```bash
cd ~/voice_kit && bash watch.sh            # 다른 창에서. 다른 파이의 브로커는: bash watch.sh <그 파이 IP>
```
`clip_url`을 같은 와이파이의 노트북·휴대폰 브라우저에 붙여 넣으면 소리가 재생됩니다.

### ⑤ 시연: 노트북 PowerShell 창 2개

| 창 | 명령 | 보이는 것 |
|---|---|---|
| 창 1 | `ssh <사용자>@<파이IP>` → `bash service.sh logs` (직접 실행이면 `bash run_mic.sh`) | 감지 → JSON → `MQTT: 전송` |
| 창 2 | `ssh <사용자>@<파이IP>` → `cd ~/voice_kit && bash watch.sh` | 브로커에 도착한 JSON |
| 브라우저 | 창 2의 `clip_url` | 그 순간의 소리 |

## 4. 마이크 없이 시험

```bash
bash run_test.sh            # 엔터마다 녹음해 둔 위급 말 샘플 하나 / 번호+엔터 / q+엔터 = 끝
bash run_test.sh --auto 60  # 60초마다 자동
```

## 5. 감지가 잘 안 될 때: 원인 찾는 도구

| 하고 싶은 것 | 방법 |
|---|---|
| 마이크 상태를 한 번에 모아 보기 | `bash diagnose.sh` (출력을 그대로 알려 주세요) |
| **판단 과정을 0.25초 단위로 기록** (소리 크기·게이트·점수) | `bash run_mic.sh --scores ~/scores.csv` → 말해 보고 Ctrl+C → 파일을 보내 주세요 |
| 알림 기준을 임시로 낮춰 보기 | `bash run_mic.sh --thr 0.8` (기본 0.95, 낮을수록 잘 잡히고 오경보가 늘어요) |
| **놓칠 뻔한 소리 듣기** | `data/near_miss/` — 점수가 0.30 이상 올랐지만 알림 기준엔 못 미친 소리가 저장돼요 (`near_miss.csv`에 최고 점수). 놓친 말이 있다면 여기서 찾아 들어 보세요 |
| 입력 증폭 바꿔 보기 | `echo 30 > mic/pga.txt` → `bash mic_mixer.sh apply` (지우면 기본 24) |

`scores.csv` 열: `time_s, level_db(그 순간 소리 크기), floor_db(바닥 소음), gate_thr_db(게이트 기준), gate_open(0/1), score(모델 점수), avg3(3번 평균)`. 게이트가 안 열리면 소리가 작은 것, 열리는데 점수가 낮으면 모델이 못 알아듣는 것입니다.

## 5-1. 현장 시험 (다른 사람 목소리): 시험 전체 기록

```bash
bash field_test.sh start 현장1      # 자동 실행(kws)을 잠시 멈추고, 감지 + 판단 기록 + 시험 소리 전체를 백그라운드로 저장 (SSH가 끊겨도 계속)
bash field_test.sh note "화자1 1m 도와주세요 3번"   # 누가 무엇을 몇 m에서 말하는지 적어 두기 (시각 포함)
bash field_test.sh status           # 감지 수와 파일 크기
bash field_test.sh stop             # 끝내고 자동 실행을 다시 켬, 가져올 파일 안내
```
- 결과는 `~/field_tests/<날짜_이름>/`에 쌓인다: `session.wav`(시험 소리 전체), `scores.csv`(0.25초마다 소리 크기·게이트·점수), `run.log`(감지 내역), `notes.txt`(메모).
- **동의를 받은 사람의 목소리만** 녹음한다. `session.wav`에는 시험 중의 모든 소리가 들어가므로 필요 없어지면 지운다. 소리 저장은 1시간에 약 115MB.
- 가져오기: `scp -r <사용자>@<파이IP>:~/field_tests/<폴더> "$HOME\Desktop\"`
- 같은 소리로 모델 설정을 바꿔 다시 계산할 수 있어서, 감지가 아쉬울 때 "무엇이 원인인지" 현장에서 추측하지 않고 나중에 확인할 수 있다.
- **말할 순서를 안내받으며 하려면** `field_session.sh`를 쓴다(내부에서 `field_test.sh`를 부름). 화자마다 폴더가 따로 생기고, 말 하나마다 시각이 `notes.txt`에 자동으로 적힌다.
  ```bash
  bash field_session.sh 화자1          # 블록 A B C D 전부 (약 5분): 20초 조용히 → A(1m 12말) → B(3m 12말) → C(3m 약하게 4말) → D(자유 3말)
  bash field_session.sh 화자2 A B      # 필요한 블록만
  DRY=1 BASE=2 CUE_GAP=1 bash field_session.sh 연습 A   # 안내만 미리 보기(기록 없음)
  ```
  말 사이 간격은 `CUE_GAP`(기본 7초), 처음 조용히 하는 시간은 `BASE`(기본 20초). Ctrl+C로 중간에 끝내도 시험이 정상 종료되어 기록이 저장된다.
- 감지만 실시간으로 보려면 두 번째 SSH 창에서 `bash watch.sh`(app 계정, `home/alert/#` 구독). 앱으로 넘어가는 **원본 JSON**, 음성·영상 알림 종류별 누계, 기기 상태(online/offline)가 보인다.

### 5-2. 추가 목소리 녹음 (처음 하는 사람용, 16번 약 3분)

```bash
bash voice_record.sh        # 시작하면 이름을 물어봄(바로 `bash voice_record.sh 화자2`도 됨, 이름은 가명). 감지 서비스는 자동으로 잠시 멈췄다가 끝나면 다시 켜진다
```
- 화면 안내만 따라 한다: 연습 2번(저장 안 함) → 1m에서 8번 → 3m에서 8번 (4가지 말 × 2번씩). "3, 2, 1" 뒤 초록색 "지금 말하세요!"가 나오면 4초 안에 한 번 말한다.
- 소리가 안 들리면 그 자리에서 다시 하게 하고(최대 3번), 말마다 파일과 정답표(`labels.csv`)가 `~/voice_rec/<날짜_화자>/`에 쌓인다.
- 동의를 받은 사람만 한다. 소리 파일은 저장소·외부 서비스에 올리지 않고, 동의서의 보관 장소·기간을 따른다([14](../../docs/operation/14_RECORDING_CONSENT_TEMPLATE.md)).
- 가져오기: `scp -r <사용자>@<파이IP>:~/voice_rec/<폴더> "$HOME\Desktop\"`

## 6. 보내는 메시지

| 토픽 | 내용 |
|---|---|
| `home/alert/audio` | 감지 JSON 4필드 (QoS 1) |
| `home/status/audio` | `online` / `offline` (retain). 실행하면 `online`, 정상 종료하면 `offline`, 갑자기 꺼지면 브로커가 대신 `offline`(LWT) |

```json
{"incident_id": "A_261201143012", "confidence": 0.99, "occurred_at": "2026-12-01T14:30:12+09:00", "clip_url": "http://192.168.x.x:8080/clips/A_261201143012.wav"}
```

| 필드 | 뜻 |
|---|---|
| `incident_id` | `A_` + 소리가 난 시각(연월일시분초). 같은 초에 두 번이면 `_2`, `_3` |
| `confidence` | 알림 점수. 기준 0.95를 넘을 때만 보내므로 0.95~1.00 |
| `occurred_at` | **실제로 말을 시작한 순간**(판정을 끝낸 시각이 아님), 한국 시간 |
| `clip_url` | 말 시작 10초 전 ~ 말 끝 1초 후 소리 (16kHz wav) |

보내기에 실패하면 파일에 쌓아 두었다가 연결되면 10초마다 다시 보냅니다.

## 7. MQTT 계정

| 계정 | 할 수 있는 것 |
|---|---|
| `audio` | 음성 알림·상태 보내기 (이 키트가 사용) |
| `vision` | 영상 알림·상태 보내기 |
| `app` | 알림·상태 받기만 (`watch.sh`, 앱) |

비밀번호는 세 계정이 같고, 키트를 만들 때(`MQTT_PW`) 정한 값이 `kws_service.json`의 `mqtt.password`에 들어갑니다. **저장소에는 올리지 않습니다.** 바꾸려면 `MQTT_PW='새 비밀번호' bash install.sh --mqtt-only` 뒤 `bash service.sh restart`, 그리고 영상 파이와 앱에도 같은 값을 넣습니다.

포트 1883, TLS 없음, 익명 접속 금지. 권한 파일은 `mqtt/acl`(키트를 만들 때 실제 음성 파이 설정을 그대로 담음).

## 8. 폴더 구성

```
voice_kit/
├── README.md        이 안내서
├── install.sh       설치 (mosquitto, 계정·권한, 파이썬 환경, 마이크 보드 확인)
├── setup_mic.sh     마이크 보드(reSpeaker V2.0) 드라이버 설정
├── mic_mixer.sh     마이크 입력 설정(증폭 PGA, 고역 필터)을 R1과 같게
├── check_mic.sh     마이크 확인 (조용히 2초 + 말하기 4초)
├── preflight.sh     시작 전 점검 (기기·시간·네트워크·마이크·MQTT·서비스·전원)
├── diagnose.sh      마이크가 안 될 때 상태 한 번에 모으기
├── run_mic.sh       직접 실행 (자동 실행이 켜져 있으면 막음)
├── service.sh       자동 실행 설치·삭제·기록 (install | uninstall | start | stop | restart | status | logs)
├── watch.sh         받는 쪽 화면
├── run_test.sh      마이크 없이 샘플로 시험
├── field_test.sh / field_session.sh   현장 시험 전체 기록 / 말할 순서 안내
├── voice_record.sh  추가 목소리 녹음
├── mic_device.sh / mqtt_pw.sh   다른 스크립트가 부르는 도우미 (마이크 고르기 / 비밀번호 읽기)
├── kws_service.py   감지 서비스      kws_service.json  설정
├── model/           감지 모델 (ONNX)
├── samples/         시험용 위급 말 + 배경 소리
├── mic/             R1에서 담아 온 마이크 보드 설정 (overlay, config_lines.txt, 입력 설정)
└── mqtt/            MQTT 브로커 설정 (conf, acl)
```

실행 기록: `data/events.csv`(감지 내역), `data/stats.csv`(1분마다 판단 시간·온도), 클립 `data/www/clips/`, 놓칠 뻔한 소리 `data/near_miss/`.

---

## 9. 문제 해결

| 증상 | 해결 |
|---|---|
| `64비트 Raspberry Pi OS가 필요해요` | 32비트 OS에서는 모델 실행 도구가 설치되지 않습니다 |
| 녹음값이 전부 0 / 녹음 장치 없음 / 카드 이름이 seeed2micvoicec가 아님 | `bash setup_mic.sh` → 재부팅 → 다시. 그래도 안 되면 HAT를 다시 꽂고 `bash diagnose.sh` |
| `Device or resource busy` / `Address already in use` | 같은 프로그램이 이미 실행 중. 자동 실행(`bash service.sh status`)이나 다른 창의 `run_mic.sh`를 확인. 하나만 켜기 |
| 마이크 점검·직접 실행을 하고 싶은데 자동 실행이 켜져 있음 | `bash service.sh stop` → 작업 → `bash service.sh start` (`check_mic.sh`는 알아서 처리) |
| 말해도 `[감지]`가 안 나옴 (DC 경고가 없는데도) | `check_mic.sh`로 소리 크기 확인 → `--scores`로 기록해서 게이트·점수 확인 (5장). 1m 안에서 또렷하게 |
| 소리가 너무 크거나 작음 | `mic/pga.txt` 로 입력 증폭 조정 (5장) |
| `MQTT: 연결 안 됨` | `systemctl is-active mosquitto`가 `active`인지 확인. 못 보낸 알림은 연결되면 다시 보냄 |
| 클립 주소가 안 열림 | 노트북·휴대폰과 파이가 같은 와이파이인지, 주소의 IP가 지금 `hostname -I`와 같은지 확인 |
| 설치 3단계에서 실패 | 인터넷 연결 확인 후 `bash install.sh` 다시 (다시 해도 안전). MQTT 설정만 다시: `bash install.sh --mqtt-only` |
| 원래 MQTT 설정으로 되돌리기 | 설치 때 표시된 백업 폴더(`/etc/mosquitto/backup_날짜`)의 파일을 원래 자리로 복사 후 `sudo systemctl restart mosquitto` |
| 자동 실행을 없애기 | `bash service.sh uninstall` |

## 10. 알아 둘 점

- 집(조용한 방)에서 잰 오경보는 약 21시간에 3번(TV 뉴스·혼잣말)이었습니다. 이때 게이트 여유는 15dB였고, **지금 값 10dB로는 합쳐서 40분(소음 10분, 방 소리 30분, 둘 다 0번)만 쟀습니다.**
- 감지율은 개발용 녹음에서 약 64%(47/73), 다른 사람 1명에서 실제 알림 75%(18/24)였습니다. 목소리와 환경에 따라 더 낮을 수 있어서 놓친 소리를 모으는 도구(5장)를 넣었습니다.
- 소리 크기 판단은 "주변 바닥 소리 + 10dB, 최소 -65 dBFS" 기준입니다. 중간 소음(바닥 -63.5 dBFS)에서는 3m 12/12였지만, 더 시끄러운 곳에서는 평소 크기의 말이 문턱을 못 넘을 수 있습니다. 오경보가 많으면 `kws_service.json`의 `gate_rel_db`를 12~15로 올리고 `bash service.sh restart`.

자세한 설계·실험 기록: GitHub `Newvvi/2026_AI_HUMAN_CARE_VOICE`의 `voice/README.md`
