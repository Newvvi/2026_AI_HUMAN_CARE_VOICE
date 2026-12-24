# MQTT 비밀번호 읽기 (다른 스크립트가 source 해서 씀, 키트 폴더에서 실행)
# 순서: 환경변수 MQTT_PW → 이 키트의 설정 파일 kws_service.json 의 mqtt.password
# 비밀번호는 저장소에 두지 않는다. build_kit.sh가 키트를 만들 때 설정 파일에 넣는다.
mqtt_pw() {
  if [ -n "$MQTT_PW" ]; then printf %s "$MQTT_PW"; return 0; fi
  python3 -c 'import json; print(json.load(open("kws_service.json", encoding="utf-8"))["mqtt"]["password"], end="")' 2>/dev/null
}
