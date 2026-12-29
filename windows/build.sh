#!/bin/zsh
# 在 Mac 上編譯 Windows 版：用 CrossOver 裡附的 C# 編譯器，不用另外下載
# zsh build.sh            → build/Stickitty.exe
# zsh build.sh rules      → 核對待辦規則
# 用到的測試環境叫 stickitty-test（CrossOver 的 Bottle），沒有會自己開一個；不碰別的 Bottle
set -euo pipefail
cd "${0:A:h}"; C=/Applications/CrossOver.app/Contents/SharedSupport/CrossOver; M=($C/share/wine/mono/wine-mono-*(N[1])); B=stickitty-test; export WINEDEBUG=-all
[[ -d ~/Library/Application\ Support/CrossOver/Bottles/$B ]] || $C/bin/cxbottle --bottle $B --create --template win10_64 >/dev/null
wine() { $C/bin/wine --bottle $B "$@" 2> >(grep -vE "^(\+|wine|MoltenVK|\[mvk)" >&2); }
w() { print -r -- "Z:${1//\//\\}"; }
A=$M/lib/mono/4.8-api; R=(-nostdlib -noconfig); for n in mscorlib System System.Core System.Drawing System.Windows.Forms System.Web.Extensions; do R+=("-r:$(w $A/$n.dll)"); done
for n in PresentationCore PresentationFramework WindowsBase System.Xaml UIAutomationTypes UIAutomationProvider; do f=($M/lib/mono/gac/$n/*/$n.dll(N[1])); R+=("-r:$(w $f)"); done
csc() { wine "$(w $M/lib/mono/4.5/csc.exe)" -nologo -utf8output -langversion:7.3 -deterministic $R "$@"; }
mkdir -p build
case ${1:-} in
  rules) csc -out:build/rules.exe Rules.cs ../tests/CheckRules.cs; wine build/rules.exe ../shared/cases.json;;
  try) csc -target:winexe "-out:$(w $3)" "$(w $2)";;
  *) S=(*.cs); [[ -n ${SELFTEST:-} ]] && S+=(../tests/SelfTest.cs)
     [[ build/fonts.resources -nt fonts/Pack.cs ]] || { csc -out:build/pack.exe fonts/Pack.cs; wine build/pack.exe fonts build/fonts.resources; }
     csc -target:winexe -optimize -out:build/Stickitty${SELFTEST:+Test}.exe ${SELFTEST:+-define:SELFTEST} -win32icon:../icon/Stickitty.ico -win32manifest:app.manifest -resource:../shared/cats.json,cats.json -resource:../shared/words.json,words.json -resource:../icon/Stickitty.ico,icon.ico -resource:build/fonts.resources,Stickitty${SELFTEST:+Test}.g.resources $S && ls -la build/Stickitty${SELFTEST:+Test}.exe;;
esac
