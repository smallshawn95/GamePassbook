#!/usr/bin/env bash
# 在 Windows（Git Bash）開發、透過 SSH 到 Mac 編譯的輔助腳本。
#
# 用法：scripts/remote-build.sh [generate|build|test|ui [測試名稱]]   （預設 build）
#   generate：只執行 xcodegen generate，並把 GamePassbook.xcodeproj 傳回本機
#   build   ：generate ＋ xcodebuild build
#   test    ：generate ＋ xcodebuild test（單元測試）
#   ui      ：執行 GamePassbookScreenshots 的 UI 測試，截圖存到 .screenshots/
#
# 可用環境變數覆寫：
#   REMOTE_HOST   SSH 主機別名（預設 mac-mini）
#   REMOTE_DIR    Mac 上的工作資料夾（預設 ~/GamePassbookBuild）
#   SIM_DEST      xcodebuild 的 -destination（預設 iPhone 17、iOS 27.2）
set -euo pipefail

ACTION="${1:-build}"
UI_FILTER="${2:-}"
REMOTE_HOST="${REMOTE_HOST:-mac-mini}"
REMOTE_DIR="${REMOTE_DIR:-GamePassbookBuild}"
SIM_DEST="${SIM_DEST:-platform=iOS Simulator,name=iPhone 17,OS=27.2}"

cd "$(dirname "$0")/.."

echo "==> 傳送原始碼到 $REMOTE_HOST:~/$REMOTE_DIR/src"
# 只傳 git 會追蹤的檔案（含尚未 commit、但沒有被 .gitignore 排除的檔案），
# 另外補上本機的 Secrets.xcconfig 和 GoogleService-Info.plist（如果有的話）。
FILES=$(mktemp)
# xcodeproj 也一起傳，讓 Package.resolved 固定套件版本；xcodegen 會重新產生 project.pbxproj
git ls-files --cached --others --exclude-standard -z | tr '\0' '\n' > "$FILES"
for extra in Configs/Secrets.xcconfig GamePassbook/Resources/GoogleService-Info.plist; do
  [ -f "$extra" ] && echo "$extra" >> "$FILES"
done
tar -cf - -T "$FILES" | ssh "$REMOTE_HOST" "rm -rf ~/$REMOTE_DIR/src && mkdir -p ~/$REMOTE_DIR/src && tar -xf - -C ~/$REMOTE_DIR/src"
rm -f "$FILES"

SCHEME="GamePassbook"
case "$ACTION" in
  generate) XCB="" ;;
  build)    XCB="build" ;;
  test)     XCB="test" ;;
  ui)       XCB="test"; SCHEME="GamePassbookScreenshots" ;;
  *) echo "未知的動作：$ACTION"; exit 2 ;;
esac

echo "==> 在 Mac 上執行 xcodegen generate ${XCB:+和 xcodebuild $XCB}"
set +e
# ssh 會把參數再交給遠端 shell 拆字，所以先用 printf %q 加上跳脫
ssh "$REMOTE_HOST" bash -s -- "$(printf '%q' "$REMOTE_DIR")" "$(printf '%q' "$XCB")" "$(printf '%q' "$SIM_DEST")" "$(printf '%q' "$SCHEME")" "$(printf '%q' "$UI_FILTER")" <<'REMOTE'
set -o pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
DIR="$HOME/$1"; XCB="$2"; DEST="$3"; SCHEME="$4"; FILTER="$5"
cd "$DIR/src"
xcodegen generate --quiet || exit 1
[ -z "$XCB" ] && exit 0
LOG="$DIR/last-$XCB.log"
EXTRA=()
if [ "$SCHEME" = "GamePassbookScreenshots" ]; then
  rm -rf /tmp/gp-shots && mkdir -p /tmp/gp-shots
  [ -n "$FILTER" ] && EXTRA=(-only-testing "GamePassbookUITests/ScreenshotTests/$FILTER")
fi
xcodebuild -project GamePassbook.xcodeproj -scheme "$SCHEME" \
  -destination "$DEST" \
  -derivedDataPath "$DIR/DerivedData" \
  -clonedSourcePackagesDirPath "$DIR/SourcePackages" \
  "${EXTRA[@]}" "$XCB" > "$LOG" 2>&1
STATUS=$?
# 只印出重要的行，完整 log 留在 Mac 上
grep -E "error:|warning: .*(deprecated|Sendable|concurrency)|\*\* (BUILD|TEST)|Test Case .* failed|Executed [0-9]+ test|✘|✔ Test run|Test run with" "$LOG" | sort -u | head -120
echo "（完整 log：$LOG）"
exit $STATUS
REMOTE
STATUS=$?
set -e

# xcodegen 產生的檔案也要 commit，讓沒有 XcodeGen 的人能直接開啟專案
GENERATED="GamePassbook.xcodeproj GamePassbook/Info.plist GamePassbook/GamePassbook.entitlements"
echo "==> 取回 XcodeGen 產生的檔案"
if ssh "$REMOTE_HOST" "test -d ~/$REMOTE_DIR/src/GamePassbook.xcodeproj"; then
  rm -rf GamePassbook.xcodeproj
  ssh "$REMOTE_HOST" "cd ~/$REMOTE_DIR/src && COPYFILE_DISABLE=1 tar --no-xattrs -cf - $GENERATED 2>/dev/null" | tar -xf -
fi

if [ "$ACTION" = "ui" ]; then
  rm -rf .screenshots && mkdir -p .screenshots
  ssh "$REMOTE_HOST" "cd /tmp/gp-shots && COPYFILE_DISABLE=1 tar --no-xattrs -cf - ." | tar -xf - -C .screenshots
  echo "==> 截圖：$(ls .screenshots | tr '\n' ' ')"
fi

if [ $STATUS -eq 0 ]; then echo "==> 成功（$ACTION）"; else echo "==> 失敗（$ACTION，exit $STATUS）"; fi
exit $STATUS
