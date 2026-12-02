#!/bin/bash
# 화자 1명의 현장 시험을 순서표대로 안내한다. 말 하나마다 시각이 자동으로 메모되어, 나중에 말마다 감지 여부를 맞춰 볼 수 있다.
# 사용: bash field_session.sh 화자1            (블록 A B C D 전부, 약 5분)
#       bash field_session.sh 박지원대조 A      (원하는 블록만)
# 안내만 미리 보기(기록 없음):  DRY=1 BASE=2 CUE_GAP=1 bash field_session.sh 연습 A
# 끝나면 자동으로 시험이 종료되고, 화자마다 폴더가 따로 만들어진다 (~/field_tests/날짜_화자1)
cd "$(dirname "$0")"
WHO=${1:?사용: bash field_session.sh 화자1 [A B C D]}; shift
BLOCKS=${*:-A B C D}; GAP=${CUE_GAP:-7}; BASE=${BASE:-20}
ft() { [ -n "$DRY" ] || bash field_test.sh "$@"; }
SET4=("도와주세요" "살려주세요" "사람 살려" "119 불러주세요")
cleanup() { echo; echo "시험을 끝냅니다..."; ft stop; exit 0; }
trap cleanup INT TERM
cue() {   # 블록 번호 전체 문구
  printf '\n  \033[1;33m▶ [%s %s/%s]  "%s"\033[0m   ← 지금 말하세요\n' "$1" "$2" "$3" "$4"
  ft note "$WHO $1 $2/$3 $4" >/dev/null; printf '\a'
  sleep "$GAP" & wait $!
}
run_block() {   # 이름 설명 문구들...
  local b=$1 d=$2; shift 2; local arr=("$@"); local n=${#arr[@]} i
  echo; echo "=== 블록 $b: $d ($n개, 말 사이 ${GAP}초) ==="
  read -r -p "  위치·자세를 맞추고 엔터 " _
  ft note "$WHO 블록 $b 시작: $d" >/dev/null
  for ((i=0;i<n;i++)); do cue "$b" $((i+1)) "$n" "${arr[$i]}"; done
  ft note "$WHO 블록 $b 끝" >/dev/null
}
rep3=(); for r in 1 2 3; do rep3+=("${SET4[@]}"); done
echo "== 화자: $WHO / 블록: $BLOCKS"
ft start "$WHO" || exit 1
echo; echo "먼저 ${BASE}초 동안 모두 조용히 합니다 (방 소리 기록)"; ft note "$WHO 방 소리 ${BASE}초 조용히" >/dev/null
for ((s=BASE; s>0; s--)); do printf "\r  %2d초 " "$s"; sleep 1 & wait $!; done; echo
for B in $BLOCKS; do
  case $B in
    A) run_block A "1m, 평소 목소리" "${rep3[@]}";;
    B) run_block B "3m, 평소 목소리" "${rep3[@]}";;
    C) run_block C "3m, 약하고 힘없이(속삭임 아님)" "도와주세요" "도와주세요" "살려주세요" "살려주세요";;
    D) run_block D "자유 발화: 도움을 요청하는 말을 자기 말투로" "(자유 1)" "(자유 2)" "(자유 3)";;
    *) echo "알 수 없는 블록: $B (A B C D 중에서)";;
  esac
done
trap - INT TERM; echo; ft stop
