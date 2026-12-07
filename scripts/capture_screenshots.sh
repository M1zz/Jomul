#!/bin/sh
# 앱스토어 스크린샷 원본을 시뮬레이터에서 찍는다.
#
#   sh scripts/capture_screenshots.sh <시뮬레이터 UDID> <언어 ko|en> <저장 폴더> [장면 이름 ...]
#
# 앱은 미리 그 시뮬레이터에 깔려 있어야 한다(Release 빌드). 장면은 README 의 확인용 환경 변수로 바로 연다.
# 못 찍은 장면은 끝에 모아 알리고 끝 코드 1 로 끝낸다 — 옛 그림이 남아 "됐다" 로 보이지 않게.
set -u
UDID="$1"; LANG_CODE="$2"; OUT="$3"; shift 3
ONLY="$*"
BUNDLE=com.leeo.jomul
case "$LANG_CODE" in
  ko) LOCALE=ko_KR ;;
  *)  LOCALE=en_US ;;
esac

# 이름|환경 변수(공백으로 나눔). 모두 세상이 다 열린 상태(JOMUL_STAGE=3)에서 찍는다.
SCENES='
01-village|JOMUL_STAGE=3
02-toyroom|JOMUL_STAGE=3 JOMUL_VILLAGE=0
03-doctor|JOMUL_STAGE=3 JOMUL_PLAY=doctor JOMUL_DEMO=1
04-pizza|JOMUL_STAGE=3 JOMUL_PLAY=pizza JOMUL_DEMO=1
05-home|JOMUL_STAGE=3 JOMUL_TOY=home JOMUL_HOME=0
06-castle|JOMUL_STAGE=3 JOMUL_TOY=castle
07-fishing|JOMUL_STAGE=3 JOMUL_PLAY=fishing JOMUL_DEMO=1
08-farm|JOMUL_STAGE=3 JOMUL_TOY=farm JOMUL_FARM=0 JOMUL_FARM_EAT=2
09-xylophone|JOMUL_STAGE=3 JOMUL_TOY=wood
10-pretend|JOMUL_STAGE=3 JOMUL_VILLAGE=8
'

mkdir -p "$OUT"
xcrun simctl bootstatus "$UDID" -b >/dev/null 2>&1
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 >/dev/null 2>&1

FAILED=""
echo "$SCENES" | while IFS='|' read -r NAME ENVS; do
  [ -z "$NAME" ] && continue
  if [ -n "$ONLY" ]; then
    case " $ONLY " in *" $NAME "*) ;; *) continue ;; esac
  fi
  echo "── $NAME ($LANG_CODE)"
  xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1
  PREFIXED=""
  for KV in $ENVS; do PREFIXED="$PREFIXED SIMCTL_CHILD_$KV"; done
  # shellcheck disable=SC2086
  if ! env $PREFIXED xcrun simctl launch "$UDID" "$BUNDLE" -AppleLanguages "($LANG_CODE)" -AppleLocale "$LOCALE" >/dev/null 2>&1; then
    echo "$NAME" >> "$OUT/.failed"; continue
  fi
  sleep 5
  rm -f "$OUT/$NAME.png"
  xcrun simctl io "$UDID" screenshot "$OUT/$NAME.png" >/dev/null 2>&1
  # 아직 그려지지 않은 빈 화면은 파일이 아주 작다 — 못 찍은 것으로 친다.
  SIZE=$(wc -c < "$OUT/$NAME.png" 2>/dev/null || echo 0)
  [ "$SIZE" -gt 100000 ] || echo "$NAME" >> "$OUT/.failed"
done
xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1

if [ -s "$OUT/.failed" ]; then
  echo "❌ 못 찍은 장면: $(tr '\n' ' ' < "$OUT/.failed")"
  rm -f "$OUT/.failed"
  exit 1
fi
echo "✅ 다 찍음 → $OUT"
