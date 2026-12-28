#!/bin/zsh
# zsh run.sh          規則、打字、待辦、復原、拖拉、重開後還原（Mac）；在背景開，不搶畫面
# zsh run.sh ime      用真的拼音輸入法打字（輸入法會被切過去幾秒）
# zsh run.sh look     每種語言的設定、面板、便簽選單存成圖（不佔畫面）
# zsh run.sh heavy    存檔幾千次、開關幾百張，看資料夾會不會一直變大
# zsh run.sh show     擺出各種便簽 9 秒，給人看
set -eo pipefail; cd "${0:A:h}/../mac"; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
# 測試會用到鍵盤：等人停手才開始；中途有人打字或換視窗就停下重來，最多四次
go() { for i in 1 2 3 4; do rm -f "$T/out"; open -g -n -W --stdout "$T/out" --stderr "$T/err" "$@" build.test.noindex/Stickitty.app; grep -q "測試停在這裡\|重來" "$T/out" || break; echo "（有人在用鍵盤，重來）"; done; cat "$T/out"; rm -f "$T/out"; }
if [[ ${1:-} == show || ${1:-} == ime || ${1:-} == look || ${1:-} == heavy ]]; then SELFTEST=1 zsh build.sh | tail -1; go --env STEP=$1; exit; fi
swiftc -swift-version 5 -parse-as-library -sdk /Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk Sources/Rules.swift ../tests/CheckRules.swift -o "$T/rules"; "$T/rules" ../shared/cases.json
SELFTEST=1 zsh build.sh | tail -1; python3 ../tests/words.py; go --env STEP=1; echo "── 重開 ──"; go --env STEP=2
