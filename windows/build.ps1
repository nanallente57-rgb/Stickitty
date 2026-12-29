# 在 Windows 上編譯，用 Visual Studio（或 Build Tools）的編譯器和微軟自己的 .NET Framework 4.8 參考檔。公開的 exe 是這樣編出來的
# ./build.ps1            → build/Stickitty.exe
# ./build.ps1 -SelfTest  → build/StickittyTest.exe
# ./build.ps1 -Rules     → build/rules.exe
param([switch]$SelfTest, [switch]$Rules)
$ErrorActionPreference = 'Stop'; Set-Location $PSScriptRoot; New-Item build -ItemType Directory -Force | Out-Null
$vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -property installationPath
$ref = "${env:ProgramFiles(x86)}\Reference Assemblies\Microsoft\Framework\.NETFramework\v4.8"; if (-not (Test-Path "$ref\PresentationFramework.dll")) { throw "找不到 .NET Framework 4.8 的參考檔：$ref" }
$a = @('-nologo', '-utf8output', '-codepage:65001', '-langversion:7.3', '-deterministic', '-nostdlib', '-noconfig')
$a += 'mscorlib', 'System', 'System.Core', 'System.Drawing', 'System.Windows.Forms', 'System.Web.Extensions', 'PresentationCore', 'PresentationFramework', 'WindowsBase', 'System.Xaml', 'UIAutomationTypes', 'UIAutomationProvider' | ForEach-Object { "-r:$ref\$_.dll" }; $csc = "$vs\MSBuild\Current\Bin\Roslyn\csc.exe"
if ($Rules) { $a += '-out:build/rules.exe', 'Rules.cs', '../tests/CheckRules.cs' }
else {
    & $csc @a '-out:build/pack.exe' 'fonts/Pack.cs'; if ($LASTEXITCODE) { throw '字體沒包好' }; ./build/pack.exe fonts build/fonts.resources; if ($LASTEXITCODE) { throw '字體沒包好' }
    $a += "-resource:build/fonts.resources,$(if ($SelfTest) { 'StickittyTest' } else { 'Stickitty' }).g.resources"
    $a += '-target:winexe', '-optimize', '-win32icon:../icon/Stickitty.ico', '-win32manifest:app.manifest', '-resource:../shared/cats.json,cats.json', '-resource:../shared/words.json,words.json', '-resource:../icon/Stickitty.ico,icon.ico'
    $a += (Get-ChildItem *.cs).Name; if ($SelfTest) { $a += '-define:SELFTEST', '-out:build/StickittyTest.exe', '../tests/SelfTest.cs' } else { $a += '-out:build/Stickitty.exe' }
}
& $csc @a; if ($LASTEXITCODE) { throw '編譯沒過' }
