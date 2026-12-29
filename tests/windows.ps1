# 在真的 Windows 上測：先用微軟的編譯器編，跑和 Mac 上一樣的測試，再像使用者那樣打開正式版、打字、關掉、重開
# 會真的動到滑鼠鍵盤，也會清掉這台電腦的 Stickitty 便簽，所以只給 GitHub 的測試電腦用
param([Parameter(Mandatory)][string]$Out)
if (-not $env:GITHUB_ACTIONS) { throw '只在 GitHub 的測試電腦上跑' }
$ErrorActionPreference = 'Stop'; $src = "$PSScriptRoot\..\windows"; New-Item $Out -ItemType Directory -Force | Out-Null; $Out = (Resolve-Path $Out).Path; $log = "$Out\結果.txt"; $script:bad = 0
function Say($s) { Write-Host $s; Add-Content $log $s -Encoding utf8 }
function Ok($s, $b, $more = '') { if (-not $b) { $script:bad++ }; Say ($(if ($b) { '✓ ' } else { '✗ ' }) + $s + $(if ($b) { '' } else { "　$more" })) }
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Text;
public static class U {
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware(); [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y); [DllImport("user32.dll")] public static extern void mouse_event(uint f, int x, int y, uint d, IntPtr e);
    delegate bool E(IntPtr h, IntPtr p); [DllImport("user32.dll")] static extern bool EnumWindows(E e, IntPtr p); [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p); [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h); [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [StructLayout(LayoutKind.Sequential)] public struct R { public int L, T, Rt, B; } [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out R r);
    public static List<string> Windows(int id) { var l = new List<string>(); EnumWindows((h, p) => { uint q; GetWindowThreadProcessId(h, out q); if (q == id && IsWindowVisible(h)) { var s = new StringBuilder(200); GetWindowText(h, s, 200); R r; GetWindowRect(h, out r); l.Add(r.L + "," + r.T + "," + (r.Rt - r.L) + "," + (r.B - r.T) + "," + s); } return true; }, IntPtr.Zero); return l; }
    public static void Click(int x, int y, bool right) { SetCursorPos(x, y); System.Threading.Thread.Sleep(250); mouse_event(right ? 8u : 2u, 0, 0, 0, IntPtr.Zero); System.Threading.Thread.Sleep(60); mouse_event(right ? 16u : 4u, 0, 0, 0, IntPtr.Zero); System.Threading.Thread.Sleep(500); }
    /// 一邊移動一邊放開，像甩出去
    public static void Flick(int x, int y, int dx, int dy) { SetCursorPos(x, y); System.Threading.Thread.Sleep(200); mouse_event(2u, 0, 0, 0, IntPtr.Zero); System.Threading.Thread.Sleep(60); for (int i = 1; i <= 8; i++) { SetCursorPos(x + dx * i / 8, y + dy * i / 8); System.Threading.Thread.Sleep(10); } mouse_event(4u, 0, 0, 0, IntPtr.Zero); System.Threading.Thread.Sleep(1500); }
    [DllImport("user32.dll")] static extern void keybd_event(byte k, byte s, uint f, IntPtr e);
    public static void Drag(int x, int y, int tx, int ty, bool shift) {
        SetCursorPos(x, y); System.Threading.Thread.Sleep(200); if (shift) keybd_event(0x10, 0, 0, IntPtr.Zero); mouse_event(2u, 0, 0, 0, IntPtr.Zero); System.Threading.Thread.Sleep(60);
        for (int i = 1; i <= 20; i++) { SetCursorPos(x + (tx - x) * i / 20, y + (ty - y) * i / 20); System.Threading.Thread.Sleep(15); } System.Threading.Thread.Sleep(150); mouse_event(4u, 0, 0, 0, IntPtr.Zero); if (shift) keybd_event(0x10, 0, 2, IntPtr.Zero); System.Threading.Thread.Sleep(500);
    }
}
'@
[U]::SetProcessDPIAware() | Out-Null
function Shot($name) { try { $b = [Windows.Forms.SystemInformation]::VirtualScreen; $i = New-Object Drawing.Bitmap $b.Width, $b.Height; $g = [Drawing.Graphics]::FromImage($i); $g.CopyFromScreen($b.Location, [Drawing.Point]::Empty, $b.Size); $i.Save("$Out\$name.png"); $g.Dispose(); $i.Dispose() } catch { Say "（拍不到畫面 $name：$_）" } }
function Go($step, $at) {
    New-Item $at -ItemType Directory -Force | Out-Null; Remove-Item "$at\out.txt" -ErrorAction Ignore; $env:STEP = $step; $env:STICKITTY_OUT = $at; $env:STICKITTY_HOME = "$at\資料"
    $p = Start-Process "$src\build\StickittyTest.exe" -PassThru; if (-not $p.WaitForExit(150000)) { Shot "卡住-$step"; $p.Kill(); Ok "$step 有跑完" $false '兩分半還沒結束' }
    $t = if (Test-Path "$at\out.txt") { Get-Content "$at\out.txt" -Encoding utf8 } else { @() }; $t | ForEach-Object { Say "   $_" }; Ok "測試 $step" (($t -match '通過').Count -gt 0 -and -not ($t -match '✗')) '上面有沒過的，或沒有結果'
}
$o = Get-CimInstance Win32_OperatingSystem; Say "$($o.Caption) $($o.Version)，.NET Framework $((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full').Version)，$((Get-Culture).Name)"
try { Set-DisplayResolution -Width 1920 -Height 1080 -Force } catch { Say "解析度維持原樣" }

& "$src\build.ps1" *>&1 | Tee-Object "$Out\編譯.txt"; & "$src\build.ps1" -SelfTest *>&1 | Tee-Object "$Out\編譯.txt" -Append; & "$src\build.ps1" -Rules *>&1 | Tee-Object "$Out\編譯.txt" -Append; Copy-Item "$src\build\Stickitty.exe" $Out; Ok '編譯' $true
[Console]::OutputEncoding = [Text.Encoding]::UTF8; $r = & "$src\build\rules.exe" "$PSScriptRoot\..\shared\cases.json"; Say "   $($r | Select-Object -Last 1)"; Ok '待辦規則' (-not ($r -match '✗') -and $r -match '通過')
$t = "$env:TEMP\st"; Go '1' "$t\a"; Go '2' "$t\a"; Go 'brokenEarly' "$t\e"; Go 'brokenLate' "$t\l"; Go 'show' "$t\s"; New-Item "$Out\樣子" -ItemType Directory -Force | Out-Null; Copy-Item "$t\s\*.png" "$Out\樣子" -ErrorAction Ignore

# 正式版，像使用者那樣用
$notes = "$env:APPDATA\Stickitty\Notes"; function Notes { Start-Sleep -Milliseconds 700; @(Get-ChildItem $notes -Filter *.json -ErrorAction Ignore | ForEach-Object { Get-Content $_.FullName -Raw -Encoding utf8 | ConvertFrom-Json } | Sort-Object made) }
function Pump($n = 30) { for ($k = 0; $k -lt $n; $k++) { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 50 } }   # 剪貼簿是我們放的，換別人放時要有人應門
function Texts { Start-Sleep -Milliseconds 900; @(Get-ChildItem $notes -Filter *.json -ErrorAction Ignore | ForEach-Object { (Get-Content $_.FullName -Raw -Encoding utf8 | ConvertFrom-Json).text }) }
$app = "$env:TEMP\下載 測試\Stickitty.exe"; New-Item (Split-Path $app) -ItemType Directory -Force | Out-Null; Copy-Item "$src\build\Stickitty.exe" $app   # 路徑有中文和空格
$p = Start-Process $app -PassThru; Start-Sleep 7; Shot '1-第一次打開'; $w = [U]::Windows($p.Id); $w | ForEach-Object { Say "   視窗 $_" }
$p.Refresh(); if (-not $p.HasExited) { Say "   記憶體 $([int]($p.PrivateMemorySize64 / 1MB)) MB，檔案 $([math]::Round((Get-Item $app).Length / 1MB, 1)) MB" }; Ok '第一次打開，便簽有出來' (-not $p.HasExited -and $w.Count -ge 1 -and (Texts).Count -eq 1) "結束了：$($p.HasExited)"
if (-not $p.HasExited) { try {
    $q = $w[0].Split(','); $x = [int]$q[0]; $y = [int]$q[1]; $wd = [int]$q[2]; $h = [int]$q[3]
    [U]::Click($x + $wd / 2, $y + 56 + 26 * 3 + 13, $false); [Windows.Forms.SendKeys]::SendWait('^{END}'); [Windows.Forms.SendKeys]::SendWait('{ENTER}hello'); Start-Sleep -Milliseconds 300; Shot '2-點進去打字'; Ok '點進去打字，有存檔' ([bool]((Texts) -match 'hello'))
    # 用滑鼠選第一行的字：筆跳出來，按 Ctrl+B，再點黃色那枝
    $old = [U]::Windows($p.Id); [U]::Drag($x + 40, $y + 70, $x + 90, $y + 72, $false); Shot '2-選字'; $pens = @([U]::Windows($p.Id) | Where-Object { $_ -notin $old }); Ok '用滑鼠選好字，筆就出來' ($pens.Count -eq 1) ($pens -join ' | ')
    [Windows.Forms.SendKeys]::SendWait('^b'); Ok 'Ctrl+B 變粗' ([bool]((Notes)[0].styles.as -match 'bold'))
    if ($pens.Count) { $q = $pens[0].Split(','); [U]::Click([int]$q[0] + 9 + 5 + 69 + 9 + 11, [int]$q[1] + [int]$q[3] / 2, $false); Shot '2-畫上去'; Ok '點黃色那枝，畫上螢光筆' ([bool]((Notes)[0].styles.as -match 'bold mark-yellow')) ((Notes)[0].styles | ConvertTo-Json -Compress) }
    [Windows.Forms.SendKeys]::SendWait('^{END}'); [Windows.Forms.SendKeys]::SendWait('^z'); [Windows.Forms.SendKeys]::SendWait('^y'); [Windows.Forms.SendKeys]::SendWait('^{END}')
    [U]::SetCursorPos(700, 650) | Out-Null; Start-Sleep -Milliseconds 300; [Windows.Forms.SendKeys]::SendWait('^%n'); Start-Sleep 1; [Windows.Forms.SendKeys]::SendWait('second{ENTER}line'); Shot '3-快速鍵新增'; Ok 'Ctrl+Alt+N 新增一張，直接可以打字' ((Texts).Count -eq 2 -and [bool]((Texts) -match "second\nline")) ((Texts) -join ' | ')
    # 點哪一行就寫哪一行；沒寫字，空行自己收掉
    $b = (Notes)[1]; $tx = $b.x + 18; $ty = $b.y + 38; [U]::Click($tx + 90, $ty + 26 * 4 + 13, $false); [Windows.Forms.SendKeys]::SendWait('x'); Shot '3-點第五行'; $t = (Notes)[1].text; Ok '點第五行，字就寫在第五行' ($t -eq "second`nline`n`n`nx") ($t -replace "`n", '|')
    [Windows.Forms.SendKeys]::SendWait('^z'); [Windows.Forms.SendKeys]::SendWait('^z'); [U]::Click($tx + 90, $ty + 26 * 5 + 10, $false); [U]::Click($tx + 10, $ty + 13, $false); $t = (Notes)[1].text; Ok '點了沒寫，不會留下空行' ($t -eq "second`nline") ($t -replace "`n", '|')
    # 圖片：貼上、拉大小、拿下貓爪、拖走、叉叉、複製按鈕、從別的程式拖進來
    $pic = New-Object Drawing.Bitmap 800, 500; $g = [Drawing.Graphics]::FromImage($pic); $g.Clear([Drawing.Color]::SteelBlue); $g.FillEllipse([Drawing.Brushes]::Orange, 250, 100, 300, 300); $g.Dispose(); [Windows.Forms.Clipboard]::SetImage($pic); Pump 5; [Windows.Forms.SendKeys]::SendWait('^{HOME}{END}^v'); $b = (Notes)[1]; $i = $b.pictures; Shot '3-貼圖片'
    Ok 'Ctrl+V 貼圖，釘在那一行下面' (@($i).Count -eq 1 -and $i[0].under -eq 0 -and (Test-Path "$notes\$($i[0].file)")) ($b.pictures | ConvertTo-Json -Compress)
    if (@($i).Count -eq 1) {
        function Pic { $script:b = (Notes)[1]; $script:i = @($script:b.pictures)[0]; $script:px = $script:b.x + 18; $script:py = $script:b.y + 38; if ($null -ne $script:i.under) { $script:py += 26 + ([math]::Ceiling(($script:i.h + 8) / 26) * 26 - $script:i.h) / 2 } else { $script:px += $script:i.x; $script:py += $script:i.y } }
        Pic; $w0 = $i.w; [U]::Click($px + $i.w / 2, $py + $i.h / 2, $false); [U]::Drag($px + $i.w - 1, $py + $i.h - 1, $px + $i.w - 61, $py + $i.h - 1, $false); Shot '3-拉小'; Pic; Ok '拉右下角變小，比例不變' ([math]::Abs($w0 - 30 - $i.w) -lt 2 -and [math]::Abs($i.w / $i.h - 1.6) -lt .01) "$w0 → $($i.w)×$($i.h)"
        [U]::Click($px + $i.w / 2, $py + 2, $false); $was = "$px,$([math]::Round($py))"; Pic; Shot '3-拿下圖釘'; Ok '點圖釘拿下來，圖留在原地' ($null -eq $i.under -and "$px,$([math]::Round($py))" -eq $was) "$was → $px,$py $($i | ConvertTo-Json -Compress)"
        $ax = $i.x; $ay = $i.y; [U]::Drag($px + 60, $py + 60, $px + 75, $py + 100, $false); Pic; Shot '3-拖走'; Ok '拿下來就能到處拖' ([math]::Abs($i.x - $ax - 15) -lt 1.5 -and [math]::Abs($i.y - $ay - 40) -lt 1.5) "$ax,$ay → $($i.x),$($i.y)"
        [U]::SetCursorPos($px + 60, $py + 60) | Out-Null; Start-Sleep -Milliseconds 300; [U]::Click($px + $i.w - 1, $py + 1, $false); $n = @((Notes)[1].pictures).Count; [Windows.Forms.SendKeys]::SendWait('^z'); Ok '叉叉拿掉圖，Ctrl+Z 救回來' ($n -eq 0 -and @((Notes)[1].pictures).Count -eq 1) "$n"
        $b = (Notes)[1]; [Windows.Forms.Clipboard]::Clear(); [U]::Click($b.x + $b.w - 88, $b.y + 24, $false); Pump 6; Shot '3-複製按鈕'; Pump; $rtf = [Windows.Forms.Clipboard]::GetText('Rtf'); Ok '複製按鈕：文字和圖都在' ([Windows.Forms.Clipboard]::GetText() -eq "second`r`nline" -and $rtf -match 'jpegblip') "$([Windows.Forms.Clipboard]::GetText()) $($rtf.Length)"
        # 貓頭按鈕：旁邊多一張空白的，再用垃圾桶丟掉
        function Blank { @([U]::Windows($p.Id) | Where-Object { $_ -match ',Note$' }) }
        $n = (Blank).Count; [U]::Click($b.x + $b.w - 65, $b.y + 24, $false); Start-Sleep 1; Shot '3-多一張'; $m = @(Blank); Ok '貓頭按鈕多一張空白的' ($n -eq 0 -and $m.Count -eq 1) "$n → $($m -join ' ')"
        if ($m.Count) { $q = $m[0].Split(','); $dx = [int]$q[0] + 18 - $b.x; $dy = [int]$q[1] + 18 - $b.y; Ok '放在右、下或左邊，沒有蓋住原來的' ([math]::Abs($dx) -ge 200 -or $dy -ge 100) "$dx,$dy"; [U]::Click([int]$q[0] + [int]$q[2] - 18 - 19, [int]$q[1] + 18 + 24, $false); Start-Sleep 1; Ok '空白的丟掉就沒了' ((Blank).Count -eq 0) }
    }
    $file = "$env:TEMP\下載 測試\照片.png"; $pic.Save($file); Set-Content "$env:TEMP\drag.ps1" -Encoding utf8BOM "Add-Type -A System.Windows.Forms, System.Drawing; `$f = New-Object Windows.Forms.Form -Property @{ StartPosition = 'Manual'; FormBorderStyle = 'None'; TopMost = `$true; Left = 40; Top = 40; Width = 120; Height = 120; BackColor = 'Gold' }; `$f.Add_MouseDown({ [void]`$f.DoDragDrop((New-Object Windows.Forms.DataObject 'FileDrop', ([string[]]@('$file'))), 'Copy') }); [Windows.Forms.Application]::Run(`$f)"
    $d = Start-Process powershell -ArgumentList '-NoProfile', '-STA', '-ExecutionPolicy', 'Bypass', '-File', "$env:TEMP\drag.ps1" -PassThru -WindowStyle Hidden; Start-Sleep 5; $b = (Notes)[1]; $n = @($b.pictures).Count; [U]::Drag(100, 100, $b.x + 100, $b.y + 80, $false); Start-Sleep 1; Shot '3-拖進來'; Ok '從別的程式拖圖進來' (@((Notes)[1].pictures).Count -eq $n + 1) "$n → $(@((Notes)[1].pictures).Count)"; if (-not $d.HasExited) { Stop-Process $d -Force }
    $old2 = [U]::Windows($p.Id); [U]::Click($x + $wd / 2, $y + $h - 45, $true); Start-Sleep 1; Shot '4-右鍵選單'; $n = [U]::Windows($p.Id).Count; Ok '右鍵選單有出來' ($n -ge 3) "$n 個視窗"
    # 抓著尾巴往左推：貓變短，便簽變淡
    $m = @([U]::Windows($p.Id) | Where-Object { $_ -notin $old2 })[0].Split(','); $cy = [int]$m[1] + [int]$m[3] - 159; $cx = [int]$m[0] + [int]$m[2] - 26; [U]::Drag($cx, $cy, $cx - 69, $cy, $false); Shot '4-長長貓'; $v = (Notes)[0].alpha; Ok '把貓拉短，便簽變淡' ($v -gt .4 -and $v -lt .6) "$v $($m -join ',')"; [U]::Drag($cx - 69, $cy, $cx + 40, $cy, $false); $v = (Notes)[0].alpha; Ok '拉到底，恢復成全部看得到' ($v -eq 1) "$v" [Windows.Forms.SendKeys]::SendWait('{ESC}'); Start-Sleep 1
    [U]::Click($x + 18 + 22, $y + 18 + 24, $false); Start-Sleep 1; Shot '5-點貓頭收起來'; $s = @(Get-ChildItem $notes -Filter *.json | ForEach-Object { (Get-Content $_.FullName -Raw -Encoding utf8 | ConvertFrom-Json).folded }); Ok '點貓頭收起來' ($s -contains $true)
    # 貓頭排隊：都收起來，拖到旁邊、整隊拖走、按 Shift 帶走一隻
    $a, $b = Notes; $w2 = [U]::Windows($p.Id); [U]::Click($b.x + 22, $b.y + 24, $false); $a, $b = Notes; Ok '兩張都收起來' ($a.folded -and $b.folded)
    $off = @(); foreach ($to in @(900, 300), @(1300, 700), @(400, 800), @(1100, 200), @(500, 400)) { [U]::Drag($a.x + 22, $a.y + 20, $to[0], $to[1], $false); $a, $null = Notes; if ($a.x -ne $to[0] - 22 -or $a.y -ne $to[1] - 20) { $off += "$($a.x),$($a.y)" } }; Ok '拖五次，每次都停在放開的地方' ($off.Count -eq 0) ($off -join ' ')
    [U]::Drag($b.x + 22, $b.y + 20, 500 + 49 + 7, 400 - 6, $false); Shot '5-靠過去'; $a, $b = Notes; Ok '拖到旁邊就排成一隊' ($a.line.id -and $a.line.id -eq $b.line.id -and $b.x -eq $a.x + 49 -and $b.y -eq $a.y) "$($a.x),$($a.y) $($b.x),$($b.y)"
    $ox = $a.x; $oy = $a.y; [U]::Drag($b.x + 22, $b.y + 20, $b.x + 122, $b.y + 90, $false); $a, $b = Notes; Ok '拖一隻，整隊一起走' ($a.x -eq $ox + 100 -and $a.y -eq $oy + 70 -and $b.x -eq $a.x + 49) "$($a.x),$($a.y) $($b.x),$($b.y)"
    [U]::Drag($a.x + 22, $a.y + 20, $a.x + 222, $a.y + 220, $true); $a, $b = Notes; Shot '5-按 Shift 帶走'; Ok '按 Shift 只帶走一隻' (-not $a.line -and -not $b.line -and $a.x -eq $ox + 300 -and $b.x -eq $ox + 100) "$($a.x),$($a.y) $($b.x),$($b.y)"
    [U]::Drag($b.x + 22, $b.y + 20, $a.x + 22 - 6, $a.y + 20 + 40 + 5, $false); $a, $b = Notes; Shot '5-靠在下面'; Ok '拖到下面也會靠上去' ($a.line.id -and $a.line.id -eq $b.line.id -and $b.x -eq $a.x -and $b.y -eq $a.y + 40) "$($a.x),$($a.y) $($b.x),$($b.y)"; [U]::Drag($b.x + 22, $b.y + 20, $b.x + 222, $b.y + 20, $true); $a, $b = Notes
    $r = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea; [U]::Drag($a.x + 22, $a.y + 20, 800, 400, $false); $a, $b = Notes; [U]::Flick($a.x + 22, $a.y + 20, -320, 20); $a, $b = Notes; Shot '5-往左甩'; Ok '往左甩，滑到左邊' ($a.x -eq $r.Left + 4 -and [math]::Abs($a.y - 400) -lt 160) "$($a.x),$($a.y)"; [U]::Drag($b.x + 22, $b.y + 20, 900, $a.y + 22, $false); $a, $b = Notes; [U]::Flick($b.x + 22, $b.y + 20, -320, 0); $a, $b = Notes; Shot '5-甩過去靠上'; Ok '再甩一隻過去，就靠在一起' ($a.line.id -and $a.line.id -eq $b.line.id -and $a.x -ge $r.Left) "$($a.x),$($a.y) $($b.x),$($b.y)"
    [U]::Flick($a.x + 22, $a.y + 20, 20, -300); $a, $b = Notes; Shot '5-往上甩成一排'; Ok '整群往上甩，變成貼邊的一排' ($a.y -eq $r.Top + 4 -and $b.y -eq $a.y -and [math]::Abs([math]::Abs($a.x - $b.x) - 49) -lt 1) "$($a.x),$($a.y) $($b.x),$($b.y)"
    [U]::Flick($a.x + 22, $a.y + 20, 320, 20); $a, $b = Notes; Shot '5-往右甩成一列'; Ok '再往右甩，擠成貼邊的一列' ($a.x -eq $b.x -and $a.x -gt $r.Right - 60 -and [math]::Abs([math]::Abs($a.y - $b.y) - 40) -lt 1) "$($a.x),$($a.y) $($b.x),$($b.y)"; [U]::Drag($b.x + 22, $b.y + 20, 900, 500, $true)
    [Windows.Forms.SendKeys]::SendWait('^%l'); Start-Sleep 1; Shot '5-全部收好'; $a, $b = Notes; Ok 'Ctrl+Alt+L 全部排好' ($a.line.id -and $a.line.id -eq $b.line.id)
    Start-Process $app; Start-Sleep 3; Ok '再打開一次不會變兩個' (@(Get-Process Stickitty -ErrorAction Ignore).Count -eq 1)
    $before = (Texts) -join '|'; Stop-Process $p -Force; Start-Sleep 1; $p = Start-Process $app -PassThru; Start-Sleep 5; Shot '6-重開'; Ok '關掉重開，兩張都在、內容一樣' (-not $p.HasExited -and [U]::Windows($p.Id).Count -ge 2 -and ((Texts) -join '|') -eq $before); if (-not $p.HasExited) { Stop-Process $p -Force }
} catch { Shot '出錯'; Ok '真的操作一遍' $false "$_ $($_.ScriptStackTrace)" } }
Get-WinEvent -FilterHashtable @{ LogName = 'Application'; StartTime = (Get-Date).AddMinutes(-20) } -ErrorAction Ignore | Where-Object { $_.Message -match 'Stickitty' } | Select-Object -First 5 | ForEach-Object { Ok 'Windows 沒有記到錯誤' $false $_.Message }
Say "$(if ($script:bad) { "有 $($script:bad) 項沒過" } else { '全部通過' })"; exit [int]($script:bad -gt 0)
