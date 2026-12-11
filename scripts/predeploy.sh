#!/bin/sh
# 배포 전 게이트 — 여기서 실패하면 DeployBar 가 아카이브를 만들지 않는다.
#
# 사용법:
#   sh scripts/predeploy.sh
#
# 다국어(.xcstrings) 검사는 DeployBar 에 내장돼 있으므로 여기서 다시 하지 않는다.
# 이 스크립트는 "이 앱만의" 검사 — 테스트, 금지 패턴 검사 등 — 를 담는다.
#
# ⚠️ CODE_SIGNING_ALLOWED=NO 로 테스트를 빠르게 만들지 말 것.
#    entitlements 가 빠지면 CloudKit 등 실제 배포 경로에서만 터지는 문제를 놓친다.
set -e
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

SCHEME="Jomul"
PROJECT_FLAG="-project"
PROJECT="Jomul.xcodeproj"

# 시뮬레이터는 **가장 최신 iOS 런타임의 iPhone** 으로 고른다.
# `grep iPhone | head -1` 로 고르면 구버전 런타임 기기가 먼저 잡혀
# "Unable to find a destination matching..." (exit 70) 로 죽는다.
DEST_ID="$(xcrun simctl list devices available --json | python3 -c '
import json, re, sys
best = None
for runtime, devices in json.load(sys.stdin)["devices"].items():
    m = re.search(r"iOS-(\d+)-(\d+)", runtime)
    if not m:
        continue
    version = (int(m.group(1)), int(m.group(2)))
    for d in devices:
        if d.get("isAvailable") and "iPhone" in d.get("name", ""):
            if best is None or version > best[0]:
                best = (version, d["udid"])
print(best[1] if best else "")
')"
if [ -z "$DEST_ID" ]; then
  echo "❌ 사용 가능한 iPhone 시뮬레이터가 없습니다"
  xcrun simctl list devices available | head -30
  exit 1
fi
DEST="platform=iOS Simulator,id=$DEST_ID"

# 이 앱에는 테스트 타겟이 없다. 워닝까지 오류로 보고 빌드가 깨끗한지만 확인한다.
echo "🔨 빌드 확인 ($SCHEME)"
# 명령줄의 SWIFT_TREAT_WARNINGS_AS_ERRORS 는 패키지(LeeoKit)에도 걸려, Xcode 가 패키지에 주는
# -suppress-warnings 와 부딪혀 빌드가 깨진다. 그래서 빌드는 그대로 하고, 이 레포 파일의 워닝만 실패로 본다.
BUILD_LOG="$(mktemp)"
xcodebuild build \
  "$PROJECT_FLAG" "$PROJECT" \
  -scheme "$SCHEME" \
  -destination "$DEST" \
  -quiet 2>&1 | tee "$BUILD_LOG"
if grep -q '\*\* BUILD FAILED \*\*\|: error:' "$BUILD_LOG"; then
  echo "❌ 빌드 실패"; exit 1
fi
OWN_WARNINGS="$(grep -E "^$ROOT/.*: warning:" "$BUILD_LOG" | grep -v '/SourcePackages/' | sort -u)"
if [ -n "$OWN_WARNINGS" ]; then
  echo "$OWN_WARNINGS"
  echo "❌ 이 앱 코드에 워닝이 있습니다 — 고친 뒤 배포하세요"; exit 1
fi

echo ""
echo "✅ 게이트 통과 — 배포 가능"
