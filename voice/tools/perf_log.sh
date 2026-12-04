#!/bin/bash
# 성능 기록: 10초마다 감지 서비스 CPU·메모리, 전체 CPU, 온도, 클럭, 전원 상태, 팬 속도를 CSV로 저장
# 사용: bash perf_log.sh [분, 기본 10] [이름표, 기본 test]   (감지 서비스 kws가 켜져 있어야 함)
# 주의: 매 샘플은 top 2초 구간만 잰다(10초 중 2초). 짧은 급증은 놓칠 수 있다.
export LC_ALL=C
MIN=${1:-10}; TAG=${2:-test}
PID=$(pgrep -f kws_service.py | head -1)
[ -n "$PID" ] || { echo "kws_service가 실행 중이 아닙니다"; exit 1; }
mkdir -p ~/perf_logs
OUT=~/perf_logs/$(date +%Y%m%d_%H%M)_$TAG.csv
echo "time,kws_cpu_pct,kws_rss_mb,sys_cpu_pct,mem_used_mb,temp_c,arm_mhz,throttled,fan_rpm" > "$OUT"
END=$((SECONDS + MIN*60))
echo "기록 시작: $OUT ($MIN분, 10초마다). 멈추기: Ctrl+C"
while [ $SECONDS -lt $END ]; do
  T=$(top -b -n 2 -d 2 -p "$PID")
  KC=$(echo "$T" | awk -v p="$PID" '$1==p {v=$9} END{print v}')
  SC=$(echo "$T" | awk '/^%Cpu/ {for(i=1;i<=NF;i++) if($i=="id,") idle=$(i-1)} END{printf "%.1f", 100-idle}')
  RSS=$(awk '/VmRSS/ {printf "%.0f", $2/1024}' /proc/$PID/status)
  MEM=$(free -m | awk '/^Mem:/ {print $3}')
  TEMP=$(vcgencmd measure_temp | tr -dc '0-9.')
  CLK=$(vcgencmd measure_clock arm | awk -F= '{printf "%.0f", $2/1000000}')
  THR=$(vcgencmd get_throttled | cut -d= -f2)
  FAN=$(cat /sys/devices/platform/cooling_fan/hwmon/*/fan1_input 2>/dev/null)
  echo "$(date +%H:%M:%S),$KC,$RSS,$SC,$MEM,$TEMP,$CLK,$THR,$FAN" >> "$OUT"
  sleep 8
done
echo "--- 요약 ($OUT)"
awk -F, 'NR>1 {n++; kc+=$2; if($2>kmax)kmax=$2; if($3>rmax)rmax=$3; sc+=$4; if($4>smax)smax=$4; if($6>tmax)tmax=$6} END{printf "샘플 %d개 | 감지서비스 CPU 평균 %.1f%% 최대 %.1f%% (코어 1개=100%%) | 메모리 최대 %d MB | 전체 CPU 평균 %.1f%% 최대 %.1f%% | 최고 온도 %.1f℃\n", n, kc/n, kmax, rmax, sc/n, smax, tmax}' "$OUT"
echo "throttled 값별 횟수:"; cut -d, -f8 "$OUT" | tail -n +2 | sort | uniq -c
