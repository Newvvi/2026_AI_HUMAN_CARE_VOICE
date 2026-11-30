#!/bin/bash
# 자동 실행(전원을 켜면 감지 시작, 멈추면 5초 뒤 다시 시작) 관리
# 사용: bash service.sh install | uninstall | start | stop | restart | status | logs
#   예전에 같은 이름(kws)으로 만든 자동 실행이 있으면 이 키트 기준으로 덮어써요.
cd "$(dirname "$0")"; DIR=$(pwd); ME=$(id -un)
case "$1" in
  install)
    [ -x .venv/bin/python ] || { echo "먼저 bash install.sh 를 실행하세요."; exit 1; }
    sudo systemctl stop kws 2>/dev/null; pkill -f kws_service.py 2>/dev/null; sleep 1
    sudo tee /etc/systemd/system/kws.service >/dev/null <<UNIT
[Unit]
Description=voice_kit 위급 음성 감지
After=network-online.target mosquitto.service sound.target
Wants=network-online.target mosquitto.service

[Service]
User=$ME
WorkingDirectory=$DIR
Environment=KIT_SERVICE=1
Environment=PYTHONUNBUFFERED=1
ExecStart=/bin/bash $DIR/run_mic.sh
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT
    sudo systemctl daemon-reload && sudo systemctl enable --now kws
    sleep 3; systemctl is-active kws && echo "✓ 자동 실행을 켰어요. 기록 보기: bash service.sh logs" ;;
  uninstall)
    sudo systemctl stop kws 2>/dev/null; sudo systemctl disable kws 2>/dev/null
    sudo rm -f /etc/systemd/system/kws.service; sudo systemctl daemon-reload; sudo systemctl reset-failed 2>/dev/null
    echo "✓ 자동 실행을 지웠어요. 직접 켜려면: bash run_mic.sh" ;;
  start|stop|restart) sudo systemctl "$1" kws && echo "✓ $1 완료" ;;
  status) systemctl status kws --no-pager | head -12 ;;
  logs) journalctl -u kws -f -o cat ;;
  *) echo "사용: bash service.sh install | uninstall | start | stop | restart | status | logs"; exit 1 ;;
esac
