#!/bin/bash
# 마이크 입력 설정(증폭 PGA, 고역 필터 HPF)을 R1과 같게 맞추기
# 사용: bash mic_mixer.sh apply | show
#   mic/seeed2micvoicec.state 가 있으면(R1에서 담아 온 전체 입력 설정) 그대로 적용하고, 없으면 PGA 24 + HPF 0.0045xFs 를 설정해요.
#   증폭을 바꿔 보고 싶으면:  echo 30 > mic/pga.txt  후  bash mic_mixer.sh apply  (지우면 기본값)
cd "$(dirname "$0")"
CARD=seeed2micvoicec
show() {
  local g h
  g=$(amixer -c $CARD sget PGA 2>/dev/null | grep -m1 'Front Left:' | sed -E 's/.*Capture ([0-9]+).*/\1/')
  h=$(amixer -c $CARD sget 'ADC HPF Cut-off' 2>/dev/null | grep -m1 'Item0' | sed 's/.*Item0: //')
  echo "  입력 증폭(PGA): ${g:-?}   (R1 기준 24) | 고역 필터(HPF): ${h:-?}   (R1 기준 '0.0045xFs')"
}
case "${1:-apply}" in
  show) show ;;
  apply)
    arecord -l 2>/dev/null | grep -q $CARD || { echo "  마이크 카드($CARD)가 없어요. 먼저 bash setup_mic.sh"; exit 1; }
    if [ -f mic/$CARD.state ]; then
      alsactl restore -f mic/$CARD.state $CARD 2>/dev/null || sudo alsactl restore -f mic/$CARD.state $CARD 2>/dev/null \
        && echo "  ✓ R1의 입력 설정을 그대로 적용했어요" || echo "  ! 입력 설정 적용에 실패해서 기본값으로 설정해요"
    fi
    if [ ! -f mic/$CARD.state ] || [ -f mic/pga.txt ]; then
      PGA=24; [ -f mic/pga.txt ] && PGA=$(tr -dc '0-9' < mic/pga.txt)
      amixer -c $CARD sset PGA "${PGA:-24}" >/dev/null 2>&1 || echo "  ! PGA를 설정하지 못했어요 (amixer -c $CARD scontrols 로 이름 확인)"
      [ -f mic/$CARD.state ] || amixer -c $CARD sset 'ADC HPF Cut-off' '0.0045xFs' >/dev/null 2>&1 || true
    fi
    show ;;
  *) echo "사용: bash mic_mixer.sh apply | show"; exit 1 ;;
esac
