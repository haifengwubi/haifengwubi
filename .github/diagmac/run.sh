#!/bin/bash
# 临时：装上要测的 macOS 安装包，在真的程序里打字
# run.sh 安装包 new|old
set -uo pipefail
sw_vers | paste -sd' ' -; uname -m
mkdir -p shots
for k in NSAutomaticCapitalizationEnabled NSAutomaticSpellingCorrectionEnabled NSAutomaticPeriodSubstitutionEnabled NSAutomaticQuoteSubstitutionEnabled NSAutomaticDashSubstitutionEnabled NSAutomaticTextCompletionEnabled NSAutomaticInlinePredictionEnabled; do defaults write -g $k -bool false; done
defaults write com.apple.TextEdit PlainTextEncoding -int 4
defaults write com.apple.TextEdit PlainTextEncodingForWrite -int 4
swiftc -O .github/diagmac/mactype.swift -o mactype 2>&1 | grep "error" | head -20
tmp=$(mktemp -d); ditto -x -k "$1" "$tmp"
/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' -c 'Print CFBundleVersion' "$tmp/HaifengWubi.app/Contents/Info.plist"
"$tmp/HaifengWubi.app/Contents/MacOS/HaifengWubi" --self-install 2>&1 | grep -v "Keyboard Layouts\|TISFile"
ours=com.haifengwubi.inputmethod.HaifengWubi.wubi
prefs() { defaults read com.apple.HIToolbox 2>/dev/null | tr -d '\n' | tr -s ' '; echo; }
ok() { [ "$(./mactype select | tail -1)" = $ours ]; }
try() { echo "== $1"; ./mactype list; if ok; then echo "切换成了"; return 0; else ./mactype select; return 1; fi; }
prefs
try "装好以后" || {
  ./mactype enable $ours; prefs
  try "连所属的程序一起启用" || {
    killall TextInputMenuAgent TextInputSwitcher imklaunchagent SystemUIServer ControlCenter 2>&1 | head -5; sleep 4
    try "重启输入法的几个后台程序" || {
      defaults write com.apple.HIToolbox AppleEnabledInputSources -array-add '<dict><key>Bundle ID</key><string>com.haifengwubi.inputmethod.HaifengWubi</string><key>InputSourceKind</key><string>Keyboard Input Method</string></dict>' '<dict><key>Bundle ID</key><string>com.haifengwubi.inputmethod.HaifengWubi</string><key>Input Mode</key><string>com.haifengwubi.inputmethod.HaifengWubi.wubi</string><key>InputSourceKind</key><string>Input Mode</string></dict>'
      killall cfprefsd 2>/dev/null; sleep 1; killall TextInputMenuAgent TextInputSwitcher imklaunchagent 2>/dev/null; sleep 3; prefs
      try "写进系统的输入法清单" || {
        sudo ditto "$HOME/Library/Input Methods/HaifengWubi.app" "/Library/Input Methods/HaifengWubi.app"; rm -r "$HOME/Library/Input Methods/HaifengWubi.app"
        "/Library/Input Methods/HaifengWubi.app/Contents/MacOS/HaifengWubi" --install 2>&1 | grep -v "Keyboard Layouts\|TISFile"; ./mactype enable $ours; sleep 2
        try "装进系统的输入法文件夹" || { ps ax | grep -i "input\|imk\|TextInput" | grep -v grep | head -20; exit 0; }
      }
    }
  }
}
echo "== 逐键"
perl -e 'alarm 260; exec @ARGV' ./mactype probe $ours
[ "$2" = old ] && exit 0
echo "== 逐项核对"
perl -e 'alarm 200; exec @ARGV' ./mactype self; echo "退出码 $?"
pgrep -lf HaifengWubi
keys='19.6{ENTER}g .{ENTER}vb!{ENTER}iOS g {ENTER}iPhone {ENTER}Python{ENTER}{ENTER}GPT4.5{ENTER}Wi-Fi {ENTER}xtgxC {ENTER}{CAPS}abc{CAPS}{ENTER}gO{BS} {ENTER}iPhone{ESC}g '
want='19.6|一。|好！|iOS一|iPhone|Python|GPT4.5|Wi-Fi|维生素C|ABC|一|一'
echo "应该是 $want"
mkdir -p web; cat > web/typing.html <<'HTML'
<!doctype html><meta charset=utf-8><title>打字</title><textarea id=t autofocus style="width:90%;height:60vh;font-size:28px"></textarea>
<script>t.oninput=()=>fetch('/t?'+encodeURIComponent(t.value.replace(/\n/g,'|')));t.focus();onfocus=()=>t.focus()</script>
HTML
(cd web && exec python3 -u -m http.server 8000 --bind 127.0.0.1) > web.log 2>&1 &
last() { grep -o '/t?[^ ]*' web.log | tail -1 | cut -c4- | python3 -c 'import sys,urllib.parse;print(urllib.parse.unquote(sys.stdin.read().strip()))'; }
judge() { [ "$1" = "$want" ] && echo "通过　$1" || echo "失败　$1"; }
: > /tmp/typing.txt
echo "== 文本编辑"
open -a TextEdit /tmp/typing.txt; sleep 6; ./mactype select
perl -e 'alarm 60; exec @ARGV' ./mactype keys "$keys"; sleep 1; screencapture -x shots/textedit.png; ./mactype save; sleep 2
judge "$(paste -sd'|' - < /tmp/typing.txt)"
echo "== Safari"
open -a Safari http://127.0.0.1:8000/typing.html; sleep 12; ./mactype select
perl -e 'alarm 60; exec @ARGV' ./mactype keys "$keys"; sleep 1; screencapture -x shots/safari.png
judge "$(last)"
echo "== Chrome"
: > web.log
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --no-first-run --no-default-browser-check --user-data-dir="$(mktemp -d)" http://127.0.0.1:8000/typing.html > /dev/null 2>&1 &
sleep 15; ./mactype select
perl -e 'alarm 60; exec @ARGV' ./mactype keys "$keys"; sleep 1; screencapture -x shots/chrome.png
judge "$(last)"
kill %1 %2 2>/dev/null
exit 0
