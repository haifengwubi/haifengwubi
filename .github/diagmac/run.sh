#!/bin/bash
# 临时：装上要测的 macOS 安装包，在真的程序里打字
set -uo pipefail
sw_vers | paste -sd' ' -; uname -m
mkdir -p shots
for k in NSAutomaticCapitalizationEnabled NSAutomaticSpellingCorrectionEnabled NSAutomaticPeriodSubstitutionEnabled NSAutomaticQuoteSubstitutionEnabled NSAutomaticDashSubstitutionEnabled NSAutomaticTextCompletionEnabled; do defaults write -g $k -bool false; done
tmp=$(mktemp -d); ditto -x -k "$1" "$tmp"
/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' -c 'Print CFBundleVersion' "$tmp/HaifengWubi.app/Contents/Info.plist"
"$tmp/HaifengWubi.app/Contents/MacOS/HaifengWubi" --self-install
swiftc -O .github/diagmac/mactype.swift -o mactype 2>&1 | grep -v warning | head -20
echo "== 自己的窗口"
./mactype self & me=$!
sleep 7; screencapture -x shots/self.png
wait $me; echo "退出码 $?"
echo "== 现在的输入法"; ./mactype current
pgrep -lf HaifengWubi
keys='19.6{ENTER}{K1}{K9}{K.}{K6}{ENTER}g .{ENTER}vb!vb${ENTER}iOS{ENTER}macOS{ENTER}m{CAPS}rna{CAPS}{ENTER}iPhone{ENTER}{ENTER}xtgxC{ENTER}{CAPS}abc{CAPS}{ENTER}g '
echo "== 文本编辑"
: > /tmp/typing.txt
open -a TextEdit /tmp/typing.txt; sleep 4
osascript -e 'tell application "TextEdit" to activate'; sleep 1
./mactype select
screencapture -x shots/textedit1.png
./mactype keys "$keys"
sleep 1; screencapture -x shots/textedit2.png
osascript -e 'tell application "TextEdit" to get text of document 1' | paste -sd'|' -
osascript -e 'tell application "TextEdit" to close every document saving no' -e 'tell application "TextEdit" to quit'
cat > /tmp/typing.html <<'HTML'
<!doctype html><meta charset=utf-8><title>空</title><textarea id=t autofocus style="width:90%;height:60vh;font-size:28px"></textarea>
<script>t.oninput=()=>{document.title='['+t.value.replace(/\n/g,'|')+']'};t.focus();onfocus=()=>t.focus()</script>
HTML
echo "== Safari"
open -a Safari /tmp/typing.html; sleep 8
osascript -e 'tell application "Safari" to activate'; sleep 1
./mactype select
./mactype keys "$keys"
sleep 1; screencapture -x shots/safari.png
osascript -e 'tell application "Safari" to get name of current tab of window 1'
osascript -e 'tell application "Safari" to quit'
echo "== Chrome"
open -a "Google Chrome" --args --no-first-run --no-default-browser-check "file:///tmp/typing.html"; sleep 10
osascript -e 'tell application "Google Chrome" to activate'; sleep 1
./mactype select
./mactype keys "$keys"
sleep 1; screencapture -x shots/chrome.png
osascript -e 'tell application "Google Chrome" to get title of active tab of window 1'
exit 0
