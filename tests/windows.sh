#!/bin/zsh
# zsh windows.sh        Windows 版：規則、打字、待辦、樣式、排隊、復原、收合、重開後還原，同時存檔幾千次看會不會一直變大。在 CrossOver 的測試環境裡跑，不顯示畫面、不碰鍵盤滑鼠
# zsh windows.sh show   把各種樣子存成圖，放在 windows/build/看/
set -eo pipefail; cd "${0:A:h}/../windows"; C=/Applications/CrossOver.app/Contents/SharedSupport/CrossOver; B=stickitty-test; export WINEDEBUG=-all
R=$(mktemp); [[ -n ${1:-} ]] || { zsh build.sh rules >$R 2>&1 & }
SELFTEST=1 zsh build.sh | grep error || true; $C/bin/wine --bottle $B reg add 'HKCU\Software\Wine\Drivers' /v Graphics /d null /f >/dev/null 2>&1
D=$(mktemp -d); trap 'rm -rf "$D"' EXIT; w() { print -r -- "Z:${1//\//\\}"; }
go() { mkdir -p "$2"; rm -f "$2/out.txt"; STEP=$1 STICKITTY_HOME=$(w ${3:-$D}/資料) STICKITTY_OUT=$(w $2) $C/bin/wine --bottle $B "$(w $PWD/build/StickittyTest.exe)" >/dev/null 2>"$2/err" || true; cat "$2/out.txt" 2>/dev/null || { echo "沒有結果"; grep -v MoltenVK "$2/err" | tail -20; }; }
if [[ ${1:-} == show ]]; then go show "$PWD/build/看"; exit; fi
for x in brokenEarly brokenLate heavy; do mkdir $D/$x; go $x $D/$x $D/$x >$D/$x/say & done; go 1 "$D"; echo "── 重開 ──"; go 2 "$D"; wait; cat $R; for x in brokenEarly brokenLate heavy; do echo "── $x ──"; cat $D/$x/say; done
