#!/bin/bash
# 팬 시험: 부하(기본 180초) → 식히기(기본 180초), 5초마다 온도·팬 출력·팬 속도·클럭·전원 상태를 CSV로 저장
# 사용: bash fan_test.sh [부하초, 기본 180] [식히기초, 기본 180]   (stress-ng 필요: sudo apt install stress-ng)
export LC_ALL=C
LOAD=${1:-180}; COOL=${2:-180}
mkdir -p ~/perf_logs
OUT=~/perf_logs/$(date +%Y%m%d_%H%M)_B_fan.csv
echo "time,phase,temp_c,pwm1,fan_rpm,arm_mhz,throttled" > "$OUT"
stress-ng --cpu 4 --timeout ${LOAD}s >/dev/null 2>&1 &
SP=$!
trap 'kill $SP 2>/dev/null' EXIT INT
echo "기록 시작: $OUT (부하 ${LOAD}초 + 식히기 ${COOL}초). 멈추기: Ctrl+C"
END=$((SECONDS + LOAD + COOL))
while [ $SECONDS -lt $END ]; do
  kill -0 $SP 2>/dev/null && PH=load || PH=cool
  TEMP=$(vcgencmd measure_temp | tr -dc '0-9.')
  PWM=$(cat /sys/devices/platform/cooling_fan/hwmon/*/pwm1 2>/dev/null)
  RPM=$(cat /sys/devices/platform/cooling_fan/hwmon/*/fan1_input 2>/dev/null)
  CLK=$(vcgencmd measure_clock arm | awk -F= '{printf "%.0f", $2/1000000}')
  THR=$(vcgencmd get_throttled | cut -d= -f2)
  L="$(date +%H:%M:%S),$PH,$TEMP,$PWM,$RPM,$CLK,$THR"
  echo "$L" >> "$OUT"; echo "$L"
  sleep 5
done
echo "--- 요약 ($OUT)"
awk -F, 'NR>1 {if($3>tmax)tmax=$3; if($4>pmax)pmax=$4; if($5>rmax)rmax=$5; if($4>0 && !f){f=1; ft=$1; ftemp=$3}} END{printf "최고 온도 %.1f℃ | 팬 최대 출력 %d/255 | 팬 최대 속도 %d RPM | ", tmax, pmax, rmax; if(f) printf "팬이 처음 켜진 때 %s (%.1f℃)\n", ft, ftemp; else printf "팬이 켜지지 않음\n"}' "$OUT"
echo "throttled 값별 횟수:"; cut -d, -f7 "$OUT" | tail -n +2 | sort | uniq -c
