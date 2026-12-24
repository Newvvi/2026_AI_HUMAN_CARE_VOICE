# archive: 이전에 시도한 방식 (11/01~11/08)

최종 결과에는 쓰지 않은 방식의 문서와 코드입니다. **왜 방향을 바꿨는지**가 이 프로젝트의 중요한 과정이라 지우지 않고 남겼습니다. 최종 결과는 [voice/README.md](../voice/README.md)에 있습니다.

| 갈래 | 한 일 | 그만둔 이유 | 문서 | 코드 |
|---|---|---|---|---|
| 소리 분류 CNN | AI Hub 데이터로 "위급 말소리 / 정상 소리"를 나누는 6만 매개변수 모델 | 연속 소리에서 오경보를 줄이면 감지율이 0.40~0.48로 떨어짐 | [03](docs/03_DATA.md), [04](docs/04_MODEL_EXPERIMENTS.md), [06](docs/06_COLAB_RUNBOOK.md) | [colab](code/colab), [scripts](code/scripts) |
| YAMNet | 미리 학습된 소리 모델 + 작은 분류기 | 일상 소리 3시간에서 재현율 85%일 때 오경보 시간당 92번 | [10](docs/10_YAMNET_TRACK.md) | [yamnet_track](code/yamnet_track/README.md) |
| Whisper + 단어 규칙 | 말을 글자로 바꿔 위급 단어를 찾음 | 성능은 좋았지만 직접 만든다는 취지, 파이 발열·속도 때문에 최종에서 제외 | [11](docs/11_VOICE_ASR_TRACK.md), [13](docs/13_MIC_DAY_RUNBOOK.md), [15](docs/15_PI5_TEMP_SESSION.md) | [voice_pi](code/voice_pi/README.md), [own_recording_eval](code/own_recording_eval/README.md) |

그 밖의 문서

| 문서 | 내용 |
|---|---|
| [05 라즈베리파이](docs/05_RASPBERRY_PI.md) | 11/08까지의 파이 4 환경과 속도, SSH 사용법 |
| [07 로드맵](docs/07_ROADMAP.md) | 11/08까지의 계획과 점검표 |
| [08 팀 공유](docs/08_TEAM_SHARING.md) | 팀 협의 내용과 합의 기록 (11/06~11/23) |
| [12 팀 데이터 협약안 v0.5](docs/12_TEAM_AGREEMENT_V05.md) | 11/08의 메시지 형식과 판단 규칙 (이후 바뀜) |
| [12/19 모순 점검 결과](docs/REVIEW_2026-12-19.md) | 커밋 62e8bfb를 점검해 찾은 모순 12건과 확인 필요 5개 (처리 결과는 타임라인 P43) |

방향을 바꾼 판단은 [결정 기록 D25, D31](../docs/record/02_DECISIONS.md), 날짜별 과정은 [타임라인 P0~P23](../docs/record/01_TIMELINE.md)에 있습니다. 코드 전체 안내는 [code/README.md](code/README.md)에 있습니다.
