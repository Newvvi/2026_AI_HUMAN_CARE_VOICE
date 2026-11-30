#!/bin/bash
# (R1에서, build_kit.sh가 부름) 마이크가 동작하는 파이의 설정을 키트용으로 모은다
#  - 마이크 보드 설정 파일(.dtbo)과 config.txt 줄  - 입력 설정 전체(마이크가 꽂혀 있을 때)
# 사용: bash collect_mic.sh <저장 폴더>
OUT=${1:?저장 폴더}
CARD=seeed2micvoicec
if [ -n "$CONFIG_TXT" ]; then CFG=$CONFIG_TXT; OVL=${OVERLAY_DST:-$(dirname "$CFG")/overlays}
elif [ -f /boot/firmware/config.txt ]; then CFG=/boot/firmware/config.txt; OVL=/boot/firmware/overlays
else CFG=/boot/config.txt; OVL=/boot/overlays; fi
mkdir -p "$OUT/overlay"; : > "$OUT/config_lines.txt"
grep -E '^[[:space:]]*dtparam=(i2s|i2c_arm|i2c1)=' "$CFG" 2>/dev/null | sed -E 's/^[[:space:]]*//' >> "$OUT/config_lines.txt"
grep -E '^[[:space:]]*dtoverlay=' "$CFG" 2>/dev/null | sed -E 's/^[[:space:]]*//' | grep -iE 'respeaker|seeed|2mic|aic3|tlv320' | while IFS= read -r line; do
  name=${line#dtoverlay=}; name=${name%%,*}
  if [ -f "$OVL/$name.dtbo" ]; then cp "$OVL/$name.dtbo" "$OUT/overlay/"; echo "$line" >> "$OUT/config_lines.txt"; echo "  ✓ 마이크 보드 설정: $line"
  else echo "  ! $name.dtbo 를 $OVL 에서 찾지 못했어요"; fi
done
if ls "$OUT"/overlay/*.dtbo >/dev/null 2>&1; then :; else echo "  ! 이 파이의 설정에서 reSpeaker 줄을 찾지 못했어요 → 키트는 Seeed 공식 저장소 방식으로 대신해요"; rm -f "$OUT/config_lines.txt"; fi
if arecord -l 2>/dev/null | grep -q $CARD; then
  (alsactl store -f "$OUT/$CARD.state" $CARD 2>/dev/null || sudo alsactl store -f "$OUT/$CARD.state" $CARD 2>/dev/null) && echo "  ✓ 입력 설정 전체를 담았어요 ($CARD.state)"
  amixer -c $CARD contents > "$OUT/mixer_contents.txt" 2>/dev/null
else
  echo "  ! 지금 이 파이에 마이크가 없어서 입력 설정은 PGA 24 + HPF 0.0045xFs 로 대신해요 (마이크를 꽂은 뒤 build_kit.sh를 다시 하면 전체가 담겨요)"
fi
