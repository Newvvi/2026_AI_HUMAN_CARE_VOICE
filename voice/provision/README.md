# 새 SD 카드 세팅 (음성 파이, Raspberry Pi 4·5)

> 지금 쓰는 음성 파이(R1)와 같은 환경을 새 SD 카드에 만드는 방법. 11/30~12/1 현장 시험·카드 오류에서 겪은 문제를 반영했다.
> 사람이 직접 하는 부분과 **Claude Code에 맡기는 부분**(아래 [6장](#6-claude-code용-프롬프트))을 나눴다.

## 1. 방법 고르기

| 방법 | 하는 일 | 쓰기 좋은 때 |
|---|---|---|
| **A. 새로 굽고 스크립트로 세팅 (권장)** | Imager로 Lite OS를 굽고 → 첫 부팅 후 `setup_new_pi.sh` + 키트 설치 | 새 카드, 다른 파이. 깨끗하게 시작하고 싶을 때 |
| B. 이미지 복제 | 잘 돌아가는 카드를 통째로 `.img`로 떠서 다른 카드에 굽기 | 똑같은 파이가 급히 필요할 때. 호스트 이름·SSH 호스트 키가 복제되니 새 카드는 이름을 바꿔야 함 |

이 문서는 A를 설명한다. B는 마지막 [7장](#7-이미지-복제b-참고)에 짧게 적었다.

## 2. Raspberry Pi Imager에 넣을 값

Imager에서 OS를 고른 뒤 **설정 편집**(톱니바퀴)에서 입력한다. R1의 실제 값은 `snapshot_pi.sh`(아래 3장)가 모아 주므로, 그 결과로 빈칸을 채운다.

| 항목 | 값 | 이유 |
|---|---|---|
| 하드웨어 | Raspberry Pi 4 또는 5 | 키트는 두 보드에서 모두 확인함(타임라인 P37·P41). 아래 순서와 스크립트는 파이 4 기준으로 썼음 |
| OS | **Raspberry Pi OS Lite (64-bit)** | 화면이 필요 없는 서비스 파이. 데스크톱을 올리면 메모리·CPU를 쓴다. 현장 시험 파이가 Lite였고, 키트는 64비트(`aarch64`)만 설치됨. R1은 Python 3.13(Debian 13 trixie 계열로 추정) |
| 호스트 이름 | R1은 `r1-audio` → 새 카드는 다른 이름 (예: `r1-audio-b`) | 같은 네트워크에 이름이 겹치면 접속이 헷갈림. `r2`는 영상 파이를 부르는 이름이라 쓰지 않음 |
| 사용자 | R1과 같은 이름 권장 | 아래 명령의 `<사용자>` 자리에 넣음 |
| 비밀번호 | 팀이 아는 값, **직접 입력** (저장소·문서에 쓰지 않음) | |
| SSH | **켜기**. 가능하면 "공개 키만 허용" + PC의 공개 키 붙여 넣기 | 비밀번호 입력 없이 접속, Claude Code가 사용 가능 |
| 와이파이 | 집 공유기 하나 (Imager는 1개만) | 핫스팟은 첫 부팅 뒤 `nmcli`로 추가 |
| 와이파이 국가 | `KR` | 안 넣으면 와이파이가 켜지지 않을 수 있음 |
| 시간대 / 키보드 | `Asia/Seoul` / `kr` | 앱이 알림의 시각(`occurred_at`)으로 영상·음성을 묶음 |

**SSH 키 만들기 (PC, 한 번)** — PowerShell
```powershell
ssh-keygen -t ed25519                       # 이미 있으면 건너뜀. 공개 키: $HOME\.ssh\id_ed25519.pub
Get-Content $HOME\.ssh\id_ed25519.pub       # 이 한 줄을 Imager의 "공개 키" 칸에 붙여 넣기
```
이미 켜진 파이에는 이렇게 넣는다.
```powershell
type $HOME\.ssh\id_ed25519.pub | ssh <사용자>@<파이 IP> "mkdir -p ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 700 ~/.ssh && chmod 600 ~/.ssh/authorized_keys"
```

## 3. 지금 파이(R1)의 설정 가져가기

R1에서 한 번 실행하면 호스트 이름·OS·시간대·SSH·마이크 설정·켜져 있는 서비스·패키지 등을 한 파일로 모은다 (**읽기 전용**, 비밀번호와 와이파이 비밀번호는 담지 않음).
```bash
cd ~/AI_HUMAN_CARE && git pull
bash ~/AI_HUMAN_CARE/voice/provision/snapshot_pi.sh      # → ~/pi_snapshot_<날짜>.txt
```
이 파일의 값으로 2장의 표를 채운다. 새 카드가 R1과 어디가 달라야 하는지(데스크톱 → Lite 등)도 이 파일에서 보인다.

## 4. 굽고 난 직후: bootfs에 마이크 설정 미리 넣기 (선택)

굽고 나면 PC에 `bootfs`(약 512MB) 드라이브가 보인다. 거기에 마이크 보드(reSpeaker V2.0) 설정을 미리 넣어 두면 **첫 부팅부터 마이크가 잡혀서 재부팅이 1번 줄어든다.** (최신 `voice_kit.zip`을 풀어 둔 폴더를 `voice_kit`이라고 하자.)
```powershell
$B = "E:"                                   # bootfs 드라이브 글자 (라벨 bootfs, 약 512MB인지 꼭 확인)
Copy-Item .\voice_kit\mic\overlay\*.dtbo "$B\overlays\"
Get-Content .\voice_kit\mic\config_lines.txt | ForEach-Object { if (-not (Select-String -Path "$B\config.txt" -SimpleMatch -Pattern $_ -Quiet)) { Add-Content "$B\config.txt" $_ } }
Get-Content "$B\config.txt" | Select-String "dtoverlay|dtparam"      # 들어갔는지 확인
```
**R1의 부팅 카드(약 29.7GB)나 다른 드라이브에 쓰면 안 된다.** 드라이브 글자를 반드시 확인한다. 이 단계를 건너뛰어도 `install.sh`가 마지막에 같은 설정을 넣고 재부팅을 안내한다.

## 5. 첫 부팅 후 (SSH 접속해서)

새 파이에 전원을 넣고 1~2분 뒤 공유기에서 IP를 찾아 접속한다.
```powershell
scp $HOME\Desktop\voice_kit.zip <사용자>@<새 파이 IP>:~/
ssh <사용자>@<새 파이 IP>
```
파이에서:
```bash
git clone https://github.com/Newvvi/2026_AI_HUMAN_CARE_VOICE.git ~/AI_HUMAN_CARE
bash ~/AI_HUMAN_CARE/voice/provision/setup_new_pi.sh --hostname r1-audio-b ~/voice_kit.zip
```
`setup_new_pi.sh`가 하는 일: 시간대(Asia/Seoul)·시간 동기화, **와이파이 절전 끄기**, **로그를 재부팅 뒤에도 남기기**(최대 200MB), 기본 도구 설치, 키트 풀기와 `install.sh`. 여러 번 실행해도 안전하게 만들었지만, **이 스크립트를 실제 파이에서 처음부터 끝까지 돌린 기록은 없다**(키트의 `install.sh`는 파이 4·5에서 확인함). `DRY=1 FORCE=1 bash setup_new_pi.sh` 로 하지 않고 보기만 할 수 있다.

끝나면 재부팅이 필요한지에 따라:
```bash
sudo reboot                                  # "마이크 설정을 바꿨어요"가 나왔을 때만
cd ~/voice_kit && bash setup_mic.sh && bash check_mic.sh
bash service.sh install                      # 전원만 켜면 자동으로 감지 시작
```

**핫스팟 추가 (현장용)**
```bash
sudo nmcli connection add type wifi ifname wlan0 con-name hotspot ssid "<핫스팟 이름>" wifi-sec.key-mgmt wpa-psk wifi-sec.psk "<비밀번호>" connection.autoconnect yes 802-11-wireless.powersave 2
```

## 6. Claude Code용 프롬프트

PC에서 저장소 폴더를 열고 Claude Code를 실행한 뒤 아래를 붙여 넣는다. (`CLAUDE.md`는 Claude Code가 자동으로 읽는다.)

````text
이 저장소(GitHub Newvvi/2026_AI_HUMAN_CARE_VOICE)의 CLAUDE.md를 먼저 읽고 그 규칙을 따라줘. 그다음 voice/provision/README.md도 읽어.

[목표]
새 SD 카드를 지금 쓰는 음성 파이(R1, <사용자>@<R1 IP>)와 같은 환경으로 세팅할 수 있게 준비하고, 첫 부팅 후 세팅까지 같이 진행한다.

[안전 규칙 — 꼭 지켜줘]
1. SD 카드를 굽거나 포맷하는 건 내가 직접 한다(Raspberry Pi Imager). 너는 드라이브를 지우거나 덮어쓰지 않는다. 드라이브에 파일을 쓸 때는 먼저 드라이브 글자·라벨·용량을 보여주고, 내가 "진행"이라고 하면 한다.
2. R1의 부팅 카드(약 29.7GB)는 읽기만 한다. R1에서 poweroff, reboot, 파일 삭제, 서비스 중지는 내가 말하기 전에 하지 않는다.
3. 비밀번호·와이파이 비밀번호·개인키를 파일, 저장소, 답변에 쓰지 않는다. ssh에서 비밀번호 입력이 필요하면 멈추고, 내가 직접 입력할 명령을 알려줘.
4. commit과 push는 내가 "진행"이라고 한 뒤에 한다. 모르는 값은 추측하지 말고 물어봐.

[1단계: 현재 R1 설정 수집]
- ssh로 R1에 접속되는지 확인한다(키 인증이 안 되면 3번 규칙대로 나에게 요청).
- R1에서 git pull이 필요하면 알려주고, `bash ~/AI_HUMAN_CARE/voice/provision/snapshot_pi.sh`를 실행해 결과 파일을 바탕화면 pi_snapshot.txt로 가져와서 읽는다.
- 최신 키트를 R1에서 받아온다: `scp <사용자>@<R1 IP>:~/voice_kit.zip 바탕화면` (수정 날짜가 12/1 이후이고 DC 제거가 들어간 빌드인지 확인).
- 스냅샷을 요약해서 Imager 설정값 표(호스트 이름, 사용자, SSH 방식, 와이파이 국가, 시간대, 키보드, OS 종류)를 만들어 보여줘. 비밀번호 칸은 "직접 입력"으로 비워둔다. R1과 달라져야 하는 점(예: R1이 데스크톱판이면 새 카드는 Lite)도 알려줘.

[2단계: 굽기 전]
- Imager 설정 표를 내가 확인하게 한다. 굽는 건 내가 한다(Raspberry Pi OS Lite 64-bit).

[3단계: bootfs 사전 투입 — 내가 "구웠어"라고 한 뒤]
- 라벨 bootfs, 약 512MB 드라이브를 찾아 글자·용량을 보여준다.
- 내가 "진행"하면: voice_kit.zip 안의 mic/overlay/*.dtbo를 bootfs\overlays\ 에 복사하고, mic/config_lines.txt의 줄을 bootfs\config.txt 맨 아래에 추가한다(이미 있는 줄은 빼고, 줄바꿈은 LF 유지). 추가 전후의 dtoverlay/dtparam 줄을 보여줘.

[4단계: 첫 부팅 후 — 내가 새 파이 IP를 알려준 뒤]
- ssh 접속을 확인하고, voice_kit.zip을 scp로 올린 뒤 파이에서 저장소를 받고 `bash ~/AI_HUMAN_CARE/voice/provision/setup_new_pi.sh --hostname <이름> ~/voice_kit.zip` 를 실행한다. 오류가 나면 멈추고 출력 요약과 원인 추정을 보고해.
- 재부팅이 필요하다고 나오면 내게 확인받고 `sudo reboot` 한 뒤 다시 접속한다.

[5단계: 검증 — 표로 보고]
시간대 Asia/Seoul·NTP 동기화 / 와이파이 절전 off / journal 영구 저장 / arecord -l 의 seeed2micvoicec / `bash check_mic.sh` 결과(바닥·말소리·DC) / mosquitto 계정 audio·vision·app / 새 파이 IP / `bash service.sh install` 뒤 kws 상태.

[보고 형식]
단계마다 "한 일 / 결과(숫자·출력 일부) / 막힌 것 / 다음에 내가 할 일"을 짧게. 추정은 (추정)으로 표시해줘.
````

## 7. 이미지 복제(B, 참고)

잘 돌아가는 카드를 PC에서 통째로 떠 두면, 같은 파이를 10분 안에 다시 만들 수 있다.

1. 파이를 `sudo poweroff`로 끄고 카드를 PC 카드리더에 꽂는다 (Windows가 "포맷하시겠습니까?"를 물으면 **취소**).
2. Win32DiskImager → 파일 이름 `r1_golden.img` → **Read**.
3. 새 카드에 같은 프로그램으로 **Write** (카드는 원본과 같거나 큰 용량).
4. 새 카드를 꽂기 전에 bootfs의 `ssh` 설정은 그대로이므로, 부팅 후 **호스트 이름을 바꾼다**: `sudo hostnamectl set-hostname r1-audio-b`, 그리고 SSH 호스트 키를 새로: `sudo rm /etc/ssh/ssh_host_* && sudo dpkg-reconfigure openssh-server`.

이미지에는 파이에 남은 녹음과 기록도 함께 들어간다. 코드는 저장소, 모델과 키트는 드라이브에서 받을 수 있으니 **A 방식이 기본**이다.

## 8. 카드·전원 주의 (12/1 R1 오류에서)

- 끌 때는 **`sudo poweroff`로 끈 뒤 전원을 뽑는다.** 바로 뽑으면 파일 시스템 오류가 날 수 있다.
- 정격 어댑터(파이 4는 5V 3A, 파이 5는 5V 5A)를 쓰고, 마이크 HAT·USB 기기를 같이 꽂을 때 `vcgencmd get_throttled`가 `0x0`인지 확인한다.
- 카드는 정품(SanDisk 등) 32GB 이상, 중요한 녹음은 카드에만 두지 않고 PC에 복사해 둔다.
- 서비스 로그는 `setup_new_pi.sh`가 영구 저장으로 바꿔 주므로, 문제가 생기면 재부팅해도 `journalctl -u kws`로 볼 수 있다.
