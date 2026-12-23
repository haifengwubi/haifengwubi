#!/bin/bash
# 临时：装上要测的 macOS 安装包，在真的程序里打字；再看系统自带的五笔怎样处理大小写混打
set -uo pipefail
sw_vers | paste -sd' ' -; uname -m
mkdir -p shots
for k in NSAutomaticCapitalizationEnabled NSAutomaticSpellingCorrectionEnabled NSAutomaticPeriodSubstitutionEnabled NSAutomaticQuoteSubstitutionEnabled NSAutomaticDashSubstitutionEnabled NSAutomaticTextCompletionEnabled NSAutomaticInlinePredictionEnabled; do defaults write -g $k -bool false; done
swiftc -O .github/diagmac/mactype.swift -o mactype 2>&1 | grep "error" | head -20
./mactype list
echo "== 系统自带的五笔"
apple=com.apple.inputmethod.SCIM.WBX
./mactype enable $apple
perl -e 'alarm 240; exec @ARGV' ./mactype probe $apple
screencapture -x shots/apple-end.png
tmp=$(mktemp -d); ditto -x -k "$1" "$tmp"
/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' -c 'Print CFBundleVersion' "$tmp/HaifengWubi.app/Contents/Info.plist"
"$tmp/HaifengWubi.app/Contents/MacOS/HaifengWubi" --self-install 2>&1 | grep -v "Keyboard Layouts"
./mactype list
echo "== 海峰五笔，自己的窗口"
perl -e 'alarm 120; exec @ARGV' ./mactype self; echo "退出码 $?"
pgrep -lf HaifengWubi
./mactype current
keys='19.6{ENTER}{K1}{K9}{K.}{K6}{ENTER}g .{ENTER}vb!vb${ENTER}iOS{ENTER}macOS{ENTER}m{CAPS}rna{CAPS}{ENTER}iPhone{ENTER}{ENTER}xtgxC{ENTER}{CAPS}abc{CAPS}{ENTER}g '
cat > /tmp/typing.html <<'HTML'
<!doctype html><meta charset=utf-8><title>空</title><textarea id=t autofocus style="width:90%;height:60vh;font-size:28px"></textarea>
<script>t.focus();onfocus=()=>t.focus()</script>
HTML
: > /tmp/typing.txt
one() {
  echo "== $1"
  sleep "$2"
  ./mactype select
  perl -e 'alarm 60; exec @ARGV' ./mactype keys "$keys"
  sleep 1; screencapture -x "shots/$3.png"
  perl -e 'alarm 30; exec @ARGV' ./mactype read
}
open -a TextEdit /tmp/typing.txt; one 文本编辑 5 textedit
open -a Safari /tmp/typing.html; one Safari 10 safari
open -a "Google Chrome" --args --no-first-run --no-default-browser-check "file:///tmp/typing.html"; one Chrome 12 chrome
exit 0
