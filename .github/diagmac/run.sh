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
ok() { [ "$(./mactype select | tail -1)" = $ours ]; }
snap() { screencapture -x "shots/$1.png"; }
# 系统会打开“系统设置”问允不允许启用这个输入法。先把“系统设置”开着，等它载入完
case "$(sw_vers -productVersion)" in 15*) wait1=25; wait2=20;; *) wait1=150; wait2=90;; esac
open -a "System Settings"; sleep $wait1; snap 0-settings
./mactype enable $ours $((wait2 + 30)) & asker=$!
sleep $wait2; snap 1-asked
case "$(sw_vers -productVersion)" in 15*) ./mactype click 1018 618;; *) ./mactype keys '{ENTER}';; esac
sleep 5; snap 2-answered; ./mactype list
wait $asker
killall "System Settings"; sleep 1
./mactype list
if ok; then echo "切换成了"; else ./mactype select; exit 0; fi
echo "== 逐键"
perl -e 'alarm 260; exec @ARGV' ./mactype probe $ours
[ "$2" = old ] && exit 0
echo "== 逐项核对"
perl -e 'alarm 200; exec @ARGV' ./mactype self; echo "退出码 $?"
pgrep -lf HaifengWubi
keys='19.6{ENTER}g .{ENTER}vb!{ENTER}iOS g {ENTER}iPhone {ENTER}Python{ENTER}{ENTER}GPT4.5{ENTER}Wi-Fi {ENTER}xtgxC {ENTER}{CAPS}ab,c.!{CAPS}{ENTER}gO{BS} {ENTER}iPhone{ESC}g '
want='19.6|一。|好！|iOS一|iPhone|Python|GPT4.5|Wi-Fi|维生素C|AB,C.!|一|一'
echo "应该是 $want"
cat > /tmp/typing.html <<'HTML'
<!doctype html><meta charset=utf-8><title>打字</title><textarea id=t autofocus style="width:90%;height:60vh;font-size:28px"></textarea>
<script>t.focus();onfocus=()=>t.focus()</script>
HTML
: > /tmp/typing.txt
echo "== 文本编辑"
open -a TextEdit /tmp/typing.txt; sleep 8; ./mactype select
perl -e 'alarm 60; exec @ARGV' ./mactype keys "$keys"; sleep 1; snap textedit; ./mactype save; sleep 2
got="$(paste -sd'|' - < /tmp/typing.txt)"; [ "$got" = "$want" ] && echo "通过　$got" || echo "失败　$got"
killall TextEdit
echo "== Safari，看截图"
open -a Safari /tmp/typing.html; sleep 15; ./mactype select
perl -e 'alarm 60; exec @ARGV' ./mactype keys "$keys"; sleep 1; snap safari
killall Safari
echo "== Chrome，看截图"
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --no-first-run --no-default-browser-check --user-data-dir="$(mktemp -d)" file:///tmp/typing.html > /dev/null 2>&1 &
sleep 15; ./mactype select
perl -e 'alarm 60; exec @ARGV' ./mactype keys "$keys"; sleep 1; snap chrome
kill %1 2>/dev/null
exit 0
