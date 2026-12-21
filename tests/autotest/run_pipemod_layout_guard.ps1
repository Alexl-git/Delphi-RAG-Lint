<#
  run_pipemod_layout_guard.ps1 -- the data modules (1.67 PIPEMOD, SPEC-PIPEMOD section 9) are built, staged and
  shipped in ONE layout, at the right bitness, and never where the retired 32-bit engine lived.

  The layout (engine discovery, SPEC-PIPEMOD 5.6, looks exactly here):
    <engine dir>\modules\dl-data-<kind>.exe        PE32+ (x64): firebird, csv, excel
    <engine dir>\modules\x86\dl-data-paradox.exe   PE32  (x86): BDE is 32-bit
  dl-data-fake.exe is TEST-ONLY and is never staged, packed or installed.
  third_party\dll-win32\ and third_party\dll\ win bare-name resolution ahead of dll-win64\ (the stale-Win32-engine
  trap, DLTester DLT.T4fs8.NoEngineBesideBpl): no dl-data-*.exe and no 32-bit drag-lint*.exe may sit in either.

  Sections
    A  positive / negative controls: the layout checks of build\PipeModLayout.ps1 run on synthetic folders (x64 and
       x86 PE images copied from Windows) and must FIRE on each known-bad layout and stay quiet on the good one;
       Copy-PipeModules (the pack step) copies + hash-asserts the good layout and refuses a bad one.
    B  wiring: build_pipemod_all.bat builds exactly the shipped set (never fake), build_draglint_win64.bat calls it,
       pack-lint-release.ps1 builds + packs + verifies the modules, drag-lint.iss ships modules\ (fake excluded),
       Build-Installer.ps1 checks the layout, each shipped .dproj targets only its platform, and no script copies a
       module into a 32-bit engine folder.
    C  the real tree: the two 32-bit folders of -Repo are clean; -EngineDir (default <repo>\third_party\dll-win64)
       holds a valid modules\ layout when it has one (-RequireModules: it must have all three).

  Exit 0 pass, 1 fail.
#>
param([string]$Repo = '', [string]$EngineDir = '', [string]$Scratch = '', [switch]$RequireModules)
if (-not $Repo) { $Repo = "$PSScriptRoot\..\.." }
$Repo = [IO.Path]::GetFullPath($Repo)
if (-not $EngineDir) { $EngineDir = Join-Path $Repo 'third_party\dll-win64' }
if (-not $Scratch) { $Scratch = Join-Path ([IO.Path]::GetTempPath()) ("pmlayout-" + $PID) }

$script:Pass = 0
$script:Fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:Pass++; Write-Host ("  [PASS] {0} {1}" -f $Name, $Detail) -ForegroundColor Green }
  else { $script:Fail++; Write-Host ("  [FAIL] {0} {1}" -f $Name, $Detail) -ForegroundColor Red }
}
function Read-Text([string]$Path) { if (Test-Path -LiteralPath $Path) { [IO.File]::ReadAllText($Path) } else { '' } }

Write-Host '== data module layout guard (1.67 PIPEMOD-BUILD) ==' -ForegroundColor Cyan
$lib = Join-Path $Repo 'build\PipeModLayout.ps1'
$libOk = Test-Path -LiteralPath $lib
Check 'build\PipeModLayout.ps1 exists' $libOk
if ($libOk) { . $lib }
$haveFns = $libOk -and (Get-Command Test-PipeModLayout -ErrorAction SilentlyContinue) -and
           (Get-Command Test-PipeModForbiddenDirs -ErrorAction SilentlyContinue) -and
           (Get-Command Copy-PipeModules -ErrorAction SilentlyContinue) -and (Get-Command Get-PipeModShipped -ErrorAction SilentlyContinue)
Check 'PipeModLayout.ps1 defines Test-PipeModLayout, Test-PipeModForbiddenDirs, Copy-PipeModules, Get-PipeModShipped' ([bool]$haveFns)

# ---- A: controls on synthetic layouts ------------------------------------------------------------------------------
Write-Host '-- A controls' -ForegroundColor Cyan
$x64 = Join-Path $env:SystemRoot 'System32\notepad.exe'
$x86 = Join-Path $env:SystemRoot 'SysWOW64\notepad.exe'
$samplesOk = (Test-Path -LiteralPath $x64) -and (Test-Path -LiteralPath $x86)
Check 'x64 / x86 sample images present' $samplesOk "($x64, $x86)"
function New-Layout([string]$Name, [hashtable]$Files) {
  $root = Join-Path $Scratch $Name
  foreach ($rel in $Files.Keys) {
    $dst = Join-Path $root $rel
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dst))
    [IO.File]::Copy($Files[$rel], $dst, $true)
  }
  [void][IO.Directory]::CreateDirectory($root)
  $root
}
if ($haveFns -and $samplesOk) {
  [void][IO.Directory]::CreateDirectory($Scratch)
  try {
    $good = @{ 'modules\dl-data-firebird.exe' = $x64; 'modules\dl-data-csv.exe' = $x64; 'modules\dl-data-excel.exe' = $x64; 'modules\x86\dl-data-paradox.exe' = $x86 }
    $g = New-Layout 'good' $good
    $p = @(Test-PipeModLayout -EngineDir $g -RequireAll)
    Check 'negative control: the good layout has no problem' ($p.Count -eq 0) ($p -join '; ')
    $b = New-Layout 'x86-in-modules' @{ 'modules\dl-data-firebird.exe' = $x86; 'modules\dl-data-csv.exe' = $x64; 'modules\dl-data-excel.exe' = $x64; 'modules\x86\dl-data-paradox.exe' = $x86 }
    $p = @(Test-PipeModLayout -EngineDir $b -RequireAll)
    Check 'positive control: a 32-bit image in modules\ fires' (($p -join ' ') -match 'dl-data-firebird\.exe') ($p -join '; ')
    $b = New-Layout 'x64-in-x86' @{ 'modules\dl-data-firebird.exe' = $x64; 'modules\dl-data-csv.exe' = $x64; 'modules\dl-data-excel.exe' = $x64; 'modules\x86\dl-data-paradox.exe' = $x64 }
    $p = @(Test-PipeModLayout -EngineDir $b -RequireAll)
    Check 'positive control: a 64-bit image in modules\x86\ fires' (($p -join ' ') -match 'dl-data-paradox\.exe') ($p -join '; ')
    $b = New-Layout 'fake-staged' ($good + @{ 'modules\dl-data-fake.exe' = $x64 })
    $p = @(Test-PipeModLayout -EngineDir $b -RequireAll)
    Check 'positive control: the test-only fake in modules\ fires' (($p -join ' ') -match 'dl-data-fake\.exe') ($p -join '; ')
    $b = New-Layout 'fake-x86' ($good + @{ 'modules\x86\dl-data-fake.exe' = $x86 })
    $p = @(Test-PipeModLayout -EngineDir $b -RequireAll)
    Check 'positive control: the test-only fake in modules\x86\ fires' (($p -join ' ') -match 'dl-data-fake\.exe') ($p -join '; ')
    $b = New-Layout 'missing' @{ 'modules\dl-data-firebird.exe' = $x64; 'modules\dl-data-csv.exe' = $x64 }
    $p = @(Test-PipeModLayout -EngineDir $b -RequireAll)
    Check 'positive control: -RequireAll names a missing shipped module' (($p -join ' ') -match 'dl-data-paradox\.exe') ($p -join '; ')
    $b = New-Layout 'no-excel' @{ 'modules\dl-data-firebird.exe' = $x64; 'modules\dl-data-csv.exe' = $x64; 'modules\x86\dl-data-paradox.exe' = $x86 }
    $p = @(Test-PipeModLayout -EngineDir $b -RequireAll)
    Check 'positive control: -RequireAll names a missing excel module' (($p -join ' ') -match 'dl-data-excel\.exe') ($p -join '; ')
    $p = @(Test-PipeModLayout -EngineDir $b)
    Check 'negative control: without -RequireAll a partial layout is not a problem' ($p.Count -eq 0) ($p -join '; ')
    $b = New-Layout 'deep' ($good + @{ 'modules\x86\old\dl-data-csv.exe' = $x86 })
    $p = @(Test-PipeModLayout -EngineDir $b -RequireAll)
    Check 'positive control: an exe outside modules\ and modules\x86\ fires' (($p -join ' ') -match 'old') ($p -join '; ')

    $r = New-Layout 'repo-bad' @{ 'third_party\dll-win32\dl-data-csv.exe' = $x64; 'third_party\dll\drag-lint.exe' = $x86; 'third_party\dll\sub\drag-lint-config.exe' = $x86 }  # exe-freshness: absent (layout fixture path inside a positive control, never a real exe)
    $p = @(Test-PipeModForbiddenDirs -Repo $r)
    Check 'positive control: a module in third_party\dll-win32\ fires' (($p -join ' ') -match 'dll-win32\\dl-data-csv\.exe') ($p -join '; ')
    Check 'positive control: a 32-bit drag-lint.exe in third_party\dll\ fires' (($p -join ' ') -match 'dll\\drag-lint\.exe') ($p -join '; ')
    Check 'positive control: a 32-bit drag-lint*.exe deeper in third_party\dll\ fires' (($p -join ' ') -match 'drag-lint-config\.exe') ($p -join '; ')
    $r = New-Layout 'repo-good' @{ 'third_party\dll-win32\dclDragLintWizard.bpl' = $x86; 'third_party\dll-win32\tree-sitter.dll' = $x86; 'third_party\dll\drag-lint-x64.exe' = $x64 }
    $p = @(Test-PipeModForbiddenDirs -Repo $r)
    Check 'negative control: a BPL, a DLL and a 64-bit image do not fire' ($p.Count -eq 0) ($p -join '; ')

    $stg = Join-Path $Scratch 'stage-good'
    $copied = @()
    $err = ''
    try { $copied = @(Copy-PipeModules -EngineDir $g -Stage $stg) } catch { $err = $_.Exception.Message }
    $same = ($copied.Count -eq 4) -and -not @($copied | Where-Object {
      (Get-FileHash -LiteralPath (Join-Path $g $_)).Hash -ne (Get-FileHash -LiteralPath (Join-Path $stg $_)).Hash }).Count
    Check 'Copy-PipeModules packs the 4 shipped modules byte-identical' $same ("copied=" + ($copied -join ',') + " $err")
    $stgFake = Join-Path $Scratch 'stage-fake'
    $b = New-Layout 'fake-pack' ($good + @{ 'modules\dl-data-fake.exe' = $x64 })
    $err = ''
    try { [void](Copy-PipeModules -EngineDir $b -Stage $stgFake) } catch { $err = $_.Exception.Message }
    Check 'positive control: Copy-PipeModules refuses a layout with the fake' ($err -match 'dl-data-fake') $err
    Check 'positive control: the refused pack wrote nothing' (-not (Test-Path -LiteralPath (Join-Path $stgFake 'modules')))
  } finally {
    if (Test-Path -LiteralPath $Scratch) { [IO.Directory]::Delete($Scratch, $true) }
  }
} else {
  Check 'controls ran' $false '(library or sample images missing)'
}

# ---- B: wiring -----------------------------------------------------------------------------------------------------
Write-Host '-- B wiring' -ForegroundColor Cyan
$shipped = if ($haveFns) { @(Get-PipeModShipped) } else { @() }
Check 'the shipped set is firebird Win64, csv Win64, excel Win64, paradox Win32' ((($shipped | ForEach-Object { "$($_.Kind):$($_.Platform)" }) -join ',') -eq 'firebird:Win64,csv:Win64,excel:Win64,paradox:Win32')
$all = Read-Text (Join-Path $Repo 'build\build_pipemod_all.bat')
$built = @([regex]::Matches($all, '(?im)^\s*call\s+"%PM_HERE%_build_pipemod_local\.bat"\s+(\w+)\s+(Win32|Win64)') | ForEach-Object { "$($_.Groups[1].Value):$($_.Groups[2].Value)" })
Check 'build_pipemod_all.bat builds exactly the shipped set' (($built -join ',') -eq 'firebird:Win64,csv:Win64,excel:Win64,paradox:Win32') ($built -join ',')
Check 'build_pipemod_all.bat never builds or stages the fake' ($all -ne '' -and $all -notmatch '(?im)^\s*(call|pwsh|copy)\b.*fake')
Check 'build_pipemod_all.bat stages through stage-pipemod.ps1' ($all -match '(?im)^\s*pwsh\s.*stage-pipemod\.ps1')
$stage = Read-Text (Join-Path $Repo 'build\stage-pipemod.ps1')
Check 'stage-pipemod.ps1 copies through stage-engine.ps1 and refuses the 32-bit folders' (($stage -match 'stage-engine\.ps1') -and ($stage -match 'dll-win32'))
$w64 = Read-Text (Join-Path $Repo 'build\build_draglint_win64.bat')
Check 'build_draglint_win64.bat calls build_pipemod_all.bat' ($w64 -match '(?im)^\s*call\s+"%HERE%build_pipemod_all\.bat"')
$pack = Read-Text (Join-Path $Repo 'build\pack-lint-release.ps1')
Check 'pack-lint-release.ps1 builds the modules' ($pack -match 'build_pipemod_all\.bat')
Check 'pack-lint-release.ps1 packs them with Copy-PipeModules' ($pack -match '(?m)^\s*[^#\r\n]*Copy-PipeModules\s')
Check 'pack-lint-release.ps1 verifies them in the zip' ($pack -match 'Get-PipeModShipped')
$iss = Read-Text (Join-Path $Repo 'installer\drag-lint.iss')
$issLine = @(($iss -split "`r?`n") | Where-Object { $_ -match '^\s*Source:\s*"\{#EngineDir\}\\modules\\\*"' })
Check 'drag-lint.iss has one Source line for {#EngineDir}\modules\*' ($issLine.Count -eq 1)
$l = if ($issLine.Count) { $issLine[0] } else { '' }
Check 'drag-lint.iss: modules go to {app}\bin\modules, core, recursesubdirs' (($l -match 'DestDir:\s*"\{app\}\\bin\\modules"') -and ($l -match 'Components:\s*core') -and ($l -match 'recursesubdirs'))
Check 'drag-lint.iss: the fake is excluded' ($l -match 'Excludes:\s*"[^"]*dl-data-fake')
$bi = Read-Text (Join-Path $Repo 'installer\Build-Installer.ps1')
Check 'Build-Installer.ps1 checks the module layout before ISCC' ($bi -match 'Test-PipeModLayout\s.*-RequireAll')
foreach ($m in $shipped) {
  $dproj = Join-Path $Repo ("src\tools\data-modules\{0}\dl-data-{0}.dproj" -f $m.Kind)
  $t = Read-Text $dproj
  $want = if ($m.Platform -eq 'Win32') { '1' } else { '2' }
  Check ("dl-data-{0}.dproj targets {1} only" -f $m.Kind, $m.Platform) ($t -match "<TargetedPlatforms>$want</TargetedPlatforms>") $dproj
}
$copyTo32 = [regex]'(?i)^\s*(copy|xcopy|robocopy|Copy-Item)\b.*dl-data-.*(dll-win32|third_party.dll\\)'
Check 'positive control: the module-copy detector fires' ($copyTo32.IsMatch('copy /Y "x\dl-data-csv.exe" "%ROOT%\third_party\dll-win32\modules\"'))
$hits = @()
foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path $Repo 'build'), (Join-Path $Repo 'installer'), (Join-Path $Repo 'tools') -Recurse -File -Include *.bat, *.cmd, *.ps1 -ErrorAction SilentlyContinue)) {
  $n = 0
  foreach ($line in [IO.File]::ReadAllLines($f.FullName)) { $n++; if ($copyTo32.IsMatch($line)) { $hits += "$($f.Name):${n}" } }
}
Check 'no build / installer / tools script copies a module into a 32-bit engine folder' ($hits.Count -eq 0) ($hits -join ', ')

# ---- C: the real tree ----------------------------------------------------------------------------------------------
Write-Host '-- C real tree' -ForegroundColor Cyan
if ($haveFns) {
  $p = @(Test-PipeModForbiddenDirs -Repo $Repo)
  Check "third_party\dll-win32 and third_party\dll of $Repo hold no module and no 32-bit drag-lint*.exe" ($p.Count -eq 0) ($p -join '; ')
  $mods = Join-Path $EngineDir 'modules'
  if ($RequireModules -or (Test-Path -LiteralPath $mods)) {
    $p = @(Test-PipeModLayout -EngineDir $EngineDir -RequireAll)
    Check "the staged layout of $EngineDir is complete and at the right bitness" ($p.Count -eq 0) ($p -join '; ')
  } else {
    Write-Host "  [SKIP] $mods does not exist (pass -RequireModules to demand it)" -ForegroundColor Yellow
  }
}

Write-Host ''
Write-Host ("SUMMARY pass={0} fail={1}" -f $script:Pass, $script:Fail)
if ($script:Fail -gt 0) { Write-Host 'PIPEMOD LAYOUT GUARD: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'PIPEMOD LAYOUT GUARD: PASS' -ForegroundColor Green
exit 0
