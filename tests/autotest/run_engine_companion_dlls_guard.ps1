<#
  run_engine_companion_dlls_guard.ps1 -- LENG v158.
  An engine copy must never run without its companion DLLs, never pop a modal dialog, and a
  battery must test the exe BUILT in its own tree. Checks (each has a positive control, i.e. the
  failing shape is shown to FAIL, the good shape to PASS):
    1 Test-EngineCompanions: dir without tree-sitter*.dll / sqlite3.dll FAILS, full dir passes.
    2 Assert-EngineCompanions in a child pwsh: exit != 0 + message for the broken dir, 0 for full.
    3 Copy-EngineFolder copies DLLs, tool exes, rules\ (the whole folder), skips *.bak*.
    4 Set-NoErrorPopup sets SEM_FAILCRITICALERRORS and SEM_NOOPENFILEERRORBOX.
    5 stage-engine.ps1 refreshes a STALE drag-lint-config.exe / drag_lint_graph.exe, never downgrades a newer one.
    6 Static scan: every script that copies drag-lint.exe also copies DLLs (scanner proven on a synthetic offender).
    7 prepare_battery / run_docs_sync_guard call the companion check; prepare_battery has -KeepDeployedExe.
  Usage: pwsh -File run_engine_companion_dlls_guard.ps1 [-Repo <root>]   Exit 0 = pass, 1 = fail.
#>
[CmdletBinding()]
param([string] $Repo = '')
if (-not $Repo) { $Repo = Join-Path $PSScriptRoot '..\..' }
$Repo = (Resolve-Path $Repo).Path
$ErrorActionPreference = 'Stop'   # TESTINFRA3: a check that THROWS (e.g. an unknown parameter) must fail the guard, not print PASS
. (Join-Path $Repo 'tests\autotest\lib\EngineCompanions.ps1')
$script:fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { Write-Host "  PASS  $Name" } else { Write-Host "  FAIL  $Name  $Detail" -ForegroundColor Red; $script:fail++ }
}
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-engcomp-' + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Force -Path $work)
try {
  # synthetic engine folder (never launched)
  $src = Join-Path $work 'src'
  [void](New-Item -ItemType Directory -Force -Path (Join-Path $src 'rules'))
  foreach ($n in 'drag-lint.exe', 'drag-lint-config.exe', 'drag_lint_graph.exe', 'tree-sitter.dll', 'tree-sitter-delphi13.dll', 'sqlite3.dll', 'casts.castlib', 'drag-lint.exe.bak-old') {
    [IO.File]::WriteAllText((Join-Path $src $n), 'x')
  }
  [IO.File]::WriteAllText((Join-Path $src 'rules\r1.scm'), 'x')

  Write-Host '[1] Test-EngineCompanions'
  Check 'full folder passes' ((Test-EngineCompanions -Exe (Join-Path $src 'drag-lint.exe')).Ok)
  $bare = Join-Path $work 'bare'; [void](New-Item -ItemType Directory -Force -Path $bare)
  Copy-Item (Join-Path $src 'drag-lint.exe') $bare
  $r = Test-EngineCompanions -Exe (Join-Path $bare 'drag-lint.exe')
  Check 'exe alone FAILS (positive control)' (-not $r.Ok) 'exe-alone dir was accepted'
  Check 'message names tree-sitter and sqlite3' (($r.Message -match 'tree-sitter') -and ($r.Message -match 'sqlite3')) $r.Message
  $noTs = Join-Path $work 'nots'; [void](Copy-EngineFolder -Source $src -Dest $noTs)
  Remove-Item (Join-Path $noTs 'tree-sitter*.dll')
  Check 'full copy minus tree-sitter DLLs FAILS (positive control)' (-not (Test-EngineCompanions -Exe (Join-Path $noTs 'drag-lint.exe')).Ok)
  Check 'missing exe FAILS' (-not (Test-EngineCompanions -Exe (Join-Path $work 'nope\drag-lint.exe')).Ok)   # exe-freshness: absent
  # TESTINFRA3 (1.62, G79 / LINTSCOPE): an engine copy without its drag-lint.json runs without the platform library
  # and gives other counts. -RequireConfig makes that a missing companion, for runners whose counts depend on it.
  $noCfg = Join-Path $work 'nocfg'; [void](Copy-EngineFolder -Source $src -Dest $noCfg)
  Check 'no -RequireConfig: folder without drag-lint.json still passes (old behaviour kept)' ((Test-EngineCompanions -Exe (Join-Path $noCfg 'drag-lint.exe')).Ok)
  $rc = Test-EngineCompanions -Exe (Join-Path $noCfg 'drag-lint.exe') -RequireConfig
  Check '-RequireConfig: folder without drag-lint.json FAILS (positive control)' ((-not $rc.Ok) -and ($rc.Message -match 'drag-lint\.json')) $rc.Message
  # 1.67 MANIFEST-SAFE M5: the manifest travels only when the caller names one it wrote (-IncludeManifest).
  $ownCfg = Join-Path $work 'own-drag-lint.json'; [IO.File]::WriteAllText($ownCfg, '{}')
  $withCfg = Join-Path $work 'withcfg'; [void](Copy-EngineFolder -Source $src -Dest $withCfg -IncludeManifest $ownCfg)
  Check '-RequireConfig: folder with drag-lint.json passes' ((Test-EngineCompanions -Exe (Join-Path $withCfg 'drag-lint.exe') -RequireConfig).Ok)
  $rcl = Join-Path $Repo 'tests\autotest\lib\EngineCompanions.ps1'
  $o2 = & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -Command ". '$rcl'; Assert-EngineCompanions -Exe '$noCfg\drag-lint.exe' -RequireConfig; 'REACHED'" 2>&1 | ForEach-Object { "$_" } } | Out-String   # exe-freshness: absent
  Check 'Assert-EngineCompanions -RequireConfig: exits non-zero without the config' (($LASTEXITCODE -ne 0) -and ($o2 -notmatch 'REACHED') -and ($o2 -match 'drag-lint\.json')) "code=$LASTEXITCODE $o2"
  $rtr = [IO.File]::ReadAllText((Join-Path $Repo 'tests\lint-project\ref-type-rules\run_ref_type_rules.ps1'))
  Check 'run_ref_type_rules asserts the engine folder has its drag-lint.json' ($rtr -match 'Assert-EngineCompanions[^\r\n]*-RequireConfig')

  Write-Host '[2] Assert-EngineCompanions exit code'
  $lib = Join-Path $Repo 'tests\autotest\lib\EngineCompanions.ps1'
  foreach ($case in @(@{ N = 'exe alone'; D = $bare; Want = 'nonzero' }, @{ N = 'no tree-sitter'; D = $noTs; Want = 'nonzero' }, @{ N = 'full copy'; D = $src; Want = 'zero' })) {
    $out = & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -Command ". '$lib'; Assert-EngineCompanions -Exe '$($case.D)\drag-lint.exe'; 'REACHED'" 2>&1 | ForEach-Object { "$_" } } | Out-String   # exe-freshness: absent
    $code = $LASTEXITCODE
    if ($case.Want -eq 'zero') { Check "$($case.N): exit 0 and continues" (($code -eq 0) -and ($out -match 'REACHED')) "code=$code $out" }
    else { Check "$($case.N): exit non-zero, loud, does not continue" (($code -ne 0) -and ($out -match 'COMPANIONS MISSING') -and ($out -notmatch 'REACHED')) "code=$code $out" }
  }

  Write-Host '[3] Copy-EngineFolder'
  $cp = Join-Path $work 'cp'
  $exe2 = Copy-EngineFolder -Source $src -Dest $cp
  Check 'returns the copied exe path' (Test-Path -LiteralPath $exe2)
  Check 'copies DLLs, tool exes, castlib' ((Test-Path "$cp\tree-sitter.dll") -and (Test-Path "$cp\sqlite3.dll") -and (Test-Path "$cp\drag-lint-config.exe") -and (Test-Path "$cp\drag_lint_graph.exe") -and (Test-Path "$cp\casts.castlib"))
  Check 'copies rules\' (Test-Path "$cp\rules\r1.scm")
  Check 'skips *.bak*' (-not (Test-Path "$cp\drag-lint.exe.bak-old"))
  Check 'copy passes the companion check' ((Test-EngineCompanions -Exe $exe2).Ok)

  Write-Host '[3b] Copy-EngineFolder never carries the source manifest (1.67 MANIFEST-SAFE M5, incident 2026-12-05)'
  # A planted manifest beside the source exe stands for the REAL dll-win64 drag-lint.json (39 real sections): a copy that
  # kept it re-indexed 5 real ORM3 DBs from a fixture's index --all.
  $planted = Join-Path $work 'planted'
  [void](New-Item -ItemType Directory -Force -Path $planted)
  foreach ($n in 'drag-lint.exe', 'tree-sitter.dll', 'sqlite3.dll') { [IO.File]::WriteAllText((Join-Path $planted $n), 'x') }
  [IO.File]::WriteAllText((Join-Path $planted 'drag-lint.json'), '{"indexes":{"sections":[{"name":"REAL","include":["C:\\real"]}]}}')
  $m5 = Join-Path $work 'm5-default'
  $ok5 = $true; try { [void](Copy-EngineFolder -Source $planted -Dest $m5) } catch { $ok5 = $false; $e5 = $_.Exception.Message }
  Check 'M5 default copy runs' $ok5 "$e5"
  Check 'M5 default copy has NO drag-lint.json (the planted manifest stays behind)' (-not (Test-Path -LiteralPath (Join-Path $m5 'drag-lint.json')))
  Check 'M5 ... and still has the exe + companions' ((Test-Path -LiteralPath (Join-Path $m5 'drag-lint.exe')) -and (Test-Path -LiteralPath (Join-Path $m5 'sqlite3.dll')))
  $mine = Join-Path $work 'lane-manifest.json'; [IO.File]::WriteAllText($mine, '{"indexes":{"sections":[]}}')
  $m5b = Join-Path $work 'm5-include'
  $okb = $true; try { [void](Copy-EngineFolder -Source $planted -Dest $m5b -IncludeManifest $mine) } catch { $okb = $false; $eb = $_.Exception.Message }
  $got = if (Test-Path -LiteralPath (Join-Path $m5b 'drag-lint.json')) { [IO.File]::ReadAllText((Join-Path $m5b 'drag-lint.json')) } else { '<none>' }
  Check 'M5 positive control: -IncludeManifest <a manifest the caller wrote> puts THAT file beside the copy' ($okb -and ($got -eq '{"indexes":{"sections":[]}}')) "$eb got=$got"
  $okc = $true; try { [void](Copy-EngineFolder -Source $planted -Dest (Join-Path $work 'm5-self') -IncludeManifest (Join-Path $planted 'drag-lint.json')) } catch { $okc = $false }
  Check 'M5 -IncludeManifest naming the SOURCE folder''s own drag-lint.json is refused' (-not $okc)
  $fakeDep = Join-Path $work 'x\third_party\dll-win64'; [void](New-Item -ItemType Directory -Force -Path $fakeDep)
  [IO.File]::WriteAllText((Join-Path $fakeDep 'drag-lint.json'), '{}')
  $okd = $true; try { [void](Copy-EngineFolder -Source $planted -Dest (Join-Path $work 'm5-dep') -IncludeManifest (Join-Path $fakeDep 'drag-lint.json')) } catch { $okd = $false }
  Check 'M5 -IncludeManifest naming a third_party\dll-win*\drag-lint.json is refused' (-not $okd)

  Write-Host '[4] Set-NoErrorPopup'
  $mode = Set-NoErrorPopup
  Check 'SEM_FAILCRITICALERRORS set' (($mode -band 0x1) -ne 0) "mode=$mode"
  Check 'SEM_NOOPENFILEERRORBOX set' (($mode -band 0x8000) -ne 0) "mode=$mode"

  Write-Host '[5] stage-engine refreshes tool exes'
  $fresh = Join-Path $work 'fresh'; $dep = Join-Path $work 'deployed'
  [void](New-Item -ItemType Directory -Force -Path $fresh, $dep)
  foreach ($n in 'drag-lint.exe', 'drag-lint-config.exe', 'drag_lint_graph.exe') { [IO.File]::WriteAllText((Join-Path $fresh $n), 'NEW') }
  foreach ($n in 'drag-lint.exe', 'drag-lint-config.exe', 'drag_lint_graph.exe') { [IO.File]::WriteAllText((Join-Path $dep $n), 'OLD') }
  (Get-Item "$dep\drag-lint-config.exe").LastWriteTimeUtc = (Get-Date).AddDays(-40)          # stale
  (Get-Item "$dep\drag_lint_graph.exe").LastWriteTimeUtc = (Get-Date).AddDays(5)             # NEWER than the fresh one
  (Get-Item "$fresh\drag-lint-config.exe").LastWriteTimeUtc = (Get-Date).AddDays(-1)
  (Get-Item "$fresh\drag_lint_graph.exe").LastWriteTimeUtc = (Get-Date).AddDays(-1)
  $null = & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File (Join-Path $Repo 'build\stage-engine.ps1') -FreshExe "$fresh\drag-lint.exe" -Target "$dep\drag-lint.exe" 2>&1 | ForEach-Object { "$_" } }   # exe-freshness: absent
  Check 'stage-engine exit 0' ($LASTEXITCODE -eq 0) "code=$LASTEXITCODE"
  Check 'stale drag-lint-config.exe refreshed' ([IO.File]::ReadAllText("$dep\drag-lint-config.exe") -eq 'NEW')
  Check 'newer deployed drag_lint_graph.exe NOT downgraded' ([IO.File]::ReadAllText("$dep\drag_lint_graph.exe") -eq 'OLD')
  Check 'drag-lint.exe itself staged' ([IO.File]::ReadAllText("$dep\drag-lint.exe") -eq 'NEW')   # exe-freshness: absent

  # default lookup: no -ToolsSourceDir, tool built at <repo>\src\config\Win64\<Config> (how a real build\ call runs it)
  $fake = Join-Path $work 'fakerepo'
  [void](New-Item -ItemType Directory -Force -Path "$fake\build", "$fake\src\cli\Win64\Debug", "$fake\src\config\Win64\Debug", "$fake\dep")
  Copy-Item (Join-Path $Repo 'build\stage-engine.ps1') "$fake\build\"
  [IO.File]::WriteAllText("$fake\src\cli\Win64\Debug\drag-lint.exe", 'NEW')   # exe-freshness: absent
  [IO.File]::WriteAllText("$fake\src\config\Win64\Debug\drag-lint-config.exe", 'CFGNEW')
  [IO.File]::WriteAllText("$fake\dep\drag-lint.exe", 'OLD'); [IO.File]::WriteAllText("$fake\dep\drag-lint-config.exe", 'CFGOLD')   # exe-freshness: absent
  (Get-Item "$fake\dep\drag-lint-config.exe").LastWriteTimeUtc = (Get-Date).AddDays(-40)
  $null = & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File "$fake\build\stage-engine.ps1" -FreshExe "$fake\src\cli\Win64\Debug\drag-lint.exe" -Target "$fake\dep\drag-lint.exe" 2>&1 | ForEach-Object { "$_" } }   # exe-freshness: absent
  Check 'stale drag-lint-config.exe refreshed from src\config\Win64\<Config> by default (no -ToolsSourceDir)' ([IO.File]::ReadAllText("$fake\dep\drag-lint-config.exe") -eq 'CFGNEW')
  $bt = [IO.File]::ReadAllText((Join-Path $Repo 'build\build_draglint_win64.bat'))
  Check 'build_draglint_win64.bat stages the engine through stage-engine.ps1 (tool refresh rides on it)' ($bt -match 'stage-engine\.ps1" -FreshExe "%ROOT%\\src\\cli\\Win64\\Debug\\drag-lint\.exe"')
  Write-Host '[6] static scan: engine copies are not exe-alone'
  function Find-ExeAloneCopies([string[]]$Lines) {
    $hits = @()
    for ($i = 0; $i -lt $Lines.Count; $i++) {
      if ($Lines[$i] -match '^\s*Copy-Item\b.*(drag-lint\.exe|\$exe\b|\$exePath|\$exeSrc\b)' -and $Lines[$i] -notmatch '^\s*#') {
        $w = ($Lines[[Math]::Max(0, $i - 8)..[Math]::Min($Lines.Count - 1, $i + 5)] -join "`n")
        if ($w -notmatch 'dll|Copy-EngineFolder|EngineCompanions') { $hits += ($i + 1) }
      }
    }
    return $hits
  }
  Check 'scanner flags a synthetic exe-alone copy (positive control)' ((@(Find-ExeAloneCopies @('$x = 1', 'Copy-Item $Exe (Join-Path $eng ''drag-lint.exe'') -Force', '& $eng'))).Count -eq 1)
  Check 'scanner accepts exe + dll copy' ((@(Find-ExeAloneCopies @('Copy-Item $Exe (Join-Path $eng ''drag-lint.exe'') -Force', 'Copy-Item "$d\*.dll" $eng'))).Count -eq 0)
  # run_exe_start_hint_guard copies the exe ALONE on purpose (it tests the "no DLLs" start hint).
  $allow = @('run_exe_start_hint_guard.ps1', 'run_engine_companion_dlls_guard.ps1')
  $offenders = @()
  foreach ($f in (Get-ChildItem -LiteralPath (Join-Path $Repo 'tests'), (Join-Path $Repo 'build'), (Join-Path $Repo 'tools') -Recurse -Include *.ps1 -ErrorAction SilentlyContinue)) {
    if ($allow -contains $f.Name) { continue }
    foreach ($ln in (Find-ExeAloneCopies (Get-Content -LiteralPath $f.FullName))) { $offenders += ('{0}:{1}' -f $f.FullName.Substring($Repo.Length), $ln) }
  }
  Check 'no script copies drag-lint.exe without DLLs' ($offenders.Count -eq 0) ($offenders -join '; ')

  Write-Host '[7] wiring'
  $pb = [IO.File]::ReadAllText((Join-Path $Repo 'tests\autotest\prepare_battery.ps1'))
  Check 'prepare_battery asserts companions + has -KeepDeployedExe' (($pb -match 'Assert-EngineCompanions') -and ($pb -match 'KeepDeployedExe'))
  $ds = [IO.File]::ReadAllText((Join-Path $Repo 'tests\autotest\run_docs_sync_guard.ps1'))
  Check 'run_docs_sync_guard validates -Exe companions' ($ds -match 'Test-EngineCompanions')
  foreach ($h in 'HermeticEngine','DefaultEngineExe','FreshEngineExe','EngineCompanions') { Check "lib\$h.ps1 switches on no-popup mode" ([IO.File]::ReadAllText((Join-Path $Repo "tests\autotest\lib\$h.ps1")) -match 'Set-NoErrorPopup') }
} finally {
  if (Test-Path -LiteralPath $work) { [IO.Directory]::Delete($work, $true) }
}
if ($script:fail -gt 0) { Write-Host "ENGINE COMPANIONS GUARD: FAIL ($script:fail)" -ForegroundColor Red; exit 1 }
Write-Host 'ENGINE COMPANIONS GUARD: PASS'
exit 0
