<#
  run_library_fresh.ps1 -- `index --all --fresh` (1.68 LIBFRESH): rebuild every platform library
  from scratch into <db>.fresh, one child engine per platform, swapped in only on success.

  A SMALL fake library: a manifest Library section with two made-up platforms (FakeA, FakeB --
  no registry library path, so the only root is the fixture folder) over a few generated units,
  private DBs under -Root, a private engine copy with its OWN drag-lint.json. No real library DB
  is read or written.

  1. DRY RUN prints the plan (live/new/old/log paths, parallel, preflight verdicts) and writes nothing.
  2. RAM fallback: a per-child budget larger than free RAM runs one at a time (dry run says so).
  3. LOCK: a held live DB refuses with exit 2 and names ide-release + stop-now; nothing written.
  4. PARALLEL + SWAP: both children start before either finishes; live = the new build,
     <db>.before-fresh = the old bytes, no .fresh left, exit 0.
  5. SEQUENTIAL + --no-keep: the second child starts after the first finished; no .before-fresh left.
  6. FAILURE: a killed child -> exit 1, the old DB byte-identical and live, the part-built .fresh
     kept; a re-run RESUMES it and swaps.
  7. --fresh-into outside one library section is refused (exit 2).
  Run with pwsh 7.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$Root = '')
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
if (-not $Root) { $Root = Join-Path C:\TEMP "draglint_libfresh_$PID" }
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
. "$PSScriptRoot\lib\HermeticEngine.ps1"; $Exe = Get-HermeticEngine $Exe
$ErrorActionPreference = 'Stop'; $fail = $false
function Check($n,$ok,$d=''){ Write-Host ("[{0}] {1} {2}" -f (@('FAIL','PASS')[[int][bool]$ok]),$n,$(if($ok){''}else{$d})) -ForegroundColor (@('Red','Green')[[int][bool]$ok]); if(-not $ok){$script:fail=$true} }
function Write-Ascii([string]$Path,[string]$Body){ [IO.File]::WriteAllText($Path, ($Body -replace "`r?`n","`r`n"), [Text.Encoding]::ASCII) }
function Hash([string]$p){ if (Test-Path -LiteralPath $p) { (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash } else { '' } }
function Run([string[]]$a){ $o = & { $ErrorActionPreference = 'Continue'; & $script:exe @a 2>&1 | ForEach-Object { "$_" } }; return [pscustomobject]@{ Code = $LASTEXITCODE; Text = ($o -join "`n") } }
function LineIdx([string]$Text,[string]$Pattern){ $ls = $Text -split "`n"; for($i=0;$i -lt $ls.Count;$i++){ if($ls[$i] -match $Pattern){ return $i } }; return -1 }

$exeSrc = (Resolve-Path $Exe).Path; $exeSrcDir = Split-Path -Parent $exeSrc
try {
  if (Test-Path $Root) { [IO.Directory]::Delete($Root, $true) }
  $eng = Join-Path $Root 'eng'; $out = Join-Path $Root 'out'; $lib = Join-Path $Root 'lib'
  New-Item -ItemType Directory -Path $eng,$out,$lib | Out-Null
  Copy-Item $exeSrc (Join-Path $eng 'drag-lint.exe') -Force
  Get-ChildItem $exeSrcDir -Filter '*.dll' | ForEach-Object { Copy-Item $_.FullName (Join-Path $eng $_.Name) -Force }
  if (Test-Path (Join-Path $exeSrcDir 'rules')) { Copy-Item (Join-Path $exeSrcDir 'rules') (Join-Path $eng 'rules') -Recurse -Force }
  $script:exe = Join-Path $eng 'drag-lint.exe'
  $NUnits = 6
  for ($i = 1; $i -le $NUnits; $i++) {
    Write-Ascii (Join-Path $lib "FreshU$i.pas") "unit FreshU$i;`n`ninterface`n`ntype`n  TFresh$i = class`n  public`n    function Value: Integer;`n  end;`n`nfunction MakeFresh$i(A: Integer): Integer;`n`nimplementation`n`nfunction TFresh$i.Value: Integer;`nbegin`n  Result:= $i;`nend;`n`nfunction MakeFresh$i(A: Integer): Integer;`nbegin`n  Result:= A + $i;`nend;`n`nend.`n"
  }
  $o = $out.Replace('\','/'); $l = $lib.Replace('\','/')
  Write-Ascii (Join-Path $eng 'drag-lint.json') @"
{
  "settings": { "defaultPlatform": "FakeA", "maxJobs": 1 },
  "indexes": { "outDir": "$o", "sections": [
    { "name": "Library", "db": "library-{platform}.sqlite", "source": "registry-libraries", "platforms": ["FakeA","FakeB"], "include": ["$l"] }
  ] }
}
"@
  $liveA = Join-Path $out 'library-FakeA.sqlite'; $liveB = Join-Path $out 'library-FakeB.sqlite'
  Push-Location $Root
  # the RAM preflight reads the machine: pin a 1 MB budget per child so 'parallel' does not depend on free RAM (case 2 overrides it)
  $env:DRAGLINT_FRESH_MB_PER_JOB = '1'
  try {
    # the OLD libraries, built in place the ordinary way
    $r = Run @('index','--all','--jobs','1')
    Check 'fixture: old libraries built' ((Test-Path $liveA) -and (Test-Path $liveB)) $r.Text
    $oldA = Hash $liveA; $oldB = Hash $liveB
    $noTrace = { -not (Get-ChildItem $out -Filter '*.fresh*') -and -not (Get-ChildItem $out -Filter '*.before-fresh*') }

    # 1. DRY RUN
    $r = Run @('index','--all','--fresh','--dry-run')
    Check 'dry run: exit 0' ($r.Code -eq 0) "exit=$($r.Code) $($r.Text)"
    Check 'dry run: plans both platforms in parallel' ($r.Text -match 'fresh library rebuild: 2 platform libraries, in parallel \(dry run') $r.Text
    Check 'dry run: names live, new and old paths' (($r.Text -match [regex]::Escape("$liveA.fresh")) -and ($r.Text -match [regex]::Escape("$liveB.before-fresh"))) $r.Text
    Check 'dry run: preflight verdicts (held, disk, RAM)' (($r.Text -match 'preflight held \[Library FakeA\]: free') -and ($r.Text -match 'preflight disk') -and ($r.Text -match 'preflight RAM')) $r.Text
    Check 'dry run: verdict would run' ($r.Text -match 'verdict: would run') $r.Text
    Check 'dry run: writes nothing' ((& $noTrace) -and ((Hash $liveA) -eq $oldA) -and ((Hash $liveB) -eq $oldB))

    # 2. RAM fallback (dry run)
    $env:DRAGLINT_FRESH_MB_PER_JOB = '99999999'
    try { $r = Run @('index','--all','--fresh','--dry-run') } finally { $env:DRAGLINT_FRESH_MB_PER_JOB = '1' }
    Check 'RAM: too little for two -> one at a time, with a WARNING' (($r.Text -match '1 at a time') -and ($r.Text -match 'WARNING: not enough free RAM')) $r.Text

    # 3. LOCK refusal
    $h = [IO.File]::Open($liveA, 'Open', 'Read', 'ReadWrite')
    try {
      $r = Run @('index','--all','--fresh','--dry-run')
      Check 'lock (dry run): would REFUSE, exit 2' (($r.Code -eq 2) -and ($r.Text -match 'would REFUSE')) "exit=$($r.Code) $($r.Text)"
      $r = Run @('index','--all','--fresh')
      Check 'lock: exit 2' ($r.Code -eq 2) "exit=$($r.Code)"
      Check 'lock: names ide-release and stop-now' (($r.Text -match 'ide-release') -and ($r.Text -match 'stop-now') -and ($r.Text -match 'HELD')) $r.Text
    } finally { $h.Dispose() }
    Check 'lock: nothing written, old DBs intact' ((& $noTrace) -and ((Hash $liveA) -eq $oldA) -and ((Hash $liveB) -eq $oldB))

    # 4. PARALLEL + swap on success
    $env:DRAGLINT_TEST_INDEX_FILE_DELAY_MS = '400'
    try { $r = Run @('index','--all','--fresh','--progress-sec','1') } finally { Remove-Item Env:\DRAGLINT_TEST_INDEX_FILE_DELAY_MS }
    Check 'parallel: exit 0' ($r.Code -eq 0) "exit=$($r.Code) $($r.Text)"
    $sA = LineIdx $r.Text 'fresh \[Library FakeA\] started pid='; $sB = LineIdx $r.Text 'fresh \[Library FakeB\] started pid='
    $f1 = LineIdx $r.Text 'fresh \[Library Fake[AB]\] finished in'
    Check 'parallel: both children started before either finished' (($sA -ge 0) -and ($sB -ge 0) -and ($f1 -gt [Math]::Max($sA, $sB))) $r.Text
    Check 'parallel: a progress line per platform (files done / total)' (($r.Text -match 'fresh \[Library FakeA\] running .*: \d+/\d+ files') -and ($r.Text -match 'fresh \[Library FakeB\] running .*: \d+/\d+ files')) $r.Text
    Check 'parallel: summary OK for both' (($r.Text -match 'OK\s+\[Library FakeA\] swapped in; old library kept') -and ($r.Text -match 'OK\s+\[Library FakeB\] swapped in; old library kept')) $r.Text
    Check 'swap: old bytes kept as .before-fresh' (((Hash "$liveA.before-fresh") -eq $oldA) -and ((Hash "$liveB.before-fresh") -eq $oldB))
    Check 'swap: live is the new build (different bytes)' ((Test-Path $liveA) -and ((Hash $liveA) -ne $oldA) -and (Test-Path $liveB) -and ((Hash $liveB) -ne $oldB))
    Check 'swap: no .fresh DB left' (-not (Test-Path "$liveA.fresh") -and -not (Test-Path "$liveB.fresh"))
    $q = Run @('sql','--db',$liveA,'--query','select count(*) from files','--json')
    $n = try { [int](($q.Text.Substring($q.Text.IndexOf('{')) | ConvertFrom-Json).rows[0][0]) } catch { -1 }
    Check "swap: the new library indexes all $NUnits units" ($n -eq $NUnits) "files=$n $($q.Text)"

    # 5. SEQUENTIAL + --no-keep
    $env:DRAGLINT_TEST_INDEX_FILE_DELAY_MS = '200'
    try { $r = Run @('index','--all','--fresh','--sequential','--no-keep') } finally { Remove-Item Env:\DRAGLINT_TEST_INDEX_FILE_DELAY_MS }
    Check 'sequential: exit 0' ($r.Code -eq 0) "exit=$($r.Code) $($r.Text)"
    $f1 = LineIdx $r.Text 'finished in'; $s2 = LineIdx $r.Text 'fresh \[Library FakeB\] started pid='
    Check 'sequential: the second starts after the first finished' (($f1 -ge 0) -and ($s2 -gt $f1)) $r.Text
    Check 'sequential: says one at a time' ($r.Text -match '1 at a time') $r.Text
    Check '--no-keep: no .before-fresh left' (-not (Get-ChildItem $out -Filter '*.before-fresh*')) ((Get-ChildItem $out).Name -join ', ')

    # 6. FAILURE: kill the child; the old DB stays live and untouched
    $beforeA = Hash $liveA
    $env:DRAGLINT_TEST_INDEX_FILE_DELAY_MS = '1500'
    $logOut = Join-Path $Root 'kill.out'
    try {
      $p = Start-Process -FilePath $script:exe -ArgumentList 'index','--all','--fresh','--platform','FakeA','--progress-sec','1' -WorkingDirectory $Root -PassThru -NoNewWindow -RedirectStandardOutput $logOut -RedirectStandardError "$logOut.err"
    } finally { Remove-Item Env:\DRAGLINT_TEST_INDEX_FILE_DELAY_MS }
    $child = $null; $deadline = (Get-Date).AddSeconds(60)
    while (-not $child -and (Get-Date) -lt $deadline -and -not $p.HasExited) {
      Start-Sleep -Milliseconds 500
      $child = Get-CimInstance Win32_Process -Filter "Name='drag-lint.exe'" | Where-Object { $_.CommandLine -match '--fresh-into' -and $_.CommandLine -match [regex]::Escape($liveA) } | Select-Object -First 1
      # mid-build = the new DB exists and THIS run's log already has a per-file line
      if ($child -and -not ((Test-Path "$liveA.fresh") -and (Select-String -LiteralPath "$liveA.fresh.log" -Pattern ' symbols, ' -Quiet -ErrorAction SilentlyContinue))) { $child = $null }
    }
    Check 'failure: the child was found mid-build' ($null -ne $child)
    if ($child) { Stop-Process -Id $child.ProcessId -Force }
    if (-not $p.WaitForExit(60000)) { $p.Kill($true) }
    $txt = (Get-Content $logOut -Raw) + (Get-Content "$logOut.err" -Raw)
    Check 'failure: exit 1' ($p.ExitCode -eq 1) "exit=$($p.ExitCode) $txt"
    Check 'failure: summary says FAILED, old library untouched' (($txt -match 'FAILED\s+\[Library FakeA\]') -and ($txt -match 'old library untouched')) $txt
    Check 'failure: old DB byte-identical and live' ((Hash $liveA) -eq $beforeA)
    Check 'failure: part-built .fresh kept for resume' (Test-Path "$liveA.fresh") ((Get-ChildItem $out | ForEach-Object { "$($_.Name)=$($_.Length)" }) -join ', ')
    $r = Run @('index','--all','--fresh','--platform','FakeA')
    Check 'resume: re-run exit 0 and swaps' (($r.Code -eq 0) -and ($r.Text -match 'OK\s+\[Library FakeA\] swapped in')) "exit=$($r.Code) $($r.Text)"
    Check 'resume: the part-built file was resumed, not restarted' ($r.Text -match 'part-built: resumed per file') $r.Text
    Check 'log: a new build starts its log empty (one BEGIN line), a resume appends (two)' (@(Select-String -LiteralPath "$liveA.fresh.log" -Pattern '=== Library \[FakeA\] BEGIN').Count -eq 2)
    Check 'resume: old kept, no .fresh left' (((Hash "$liveA.before-fresh") -eq $beforeA) -and -not (Test-Path "$liveA.fresh"))

    # 7. --fresh-into needs one library section
    $r = Run @('index','--all','--fresh-into',(Join-Path $out 'x.sqlite'))
    Check '--fresh-into with two sections: exit 2' (($r.Code -eq 2) -and ($r.Text -match 'needs exactly one library section')) "exit=$($r.Code) $($r.Text)"
  } finally { Pop-Location; $env:DRAGLINT_FRESH_MB_PER_JOB = $null }
} finally {
  Get-CimInstance Win32_Process -Filter "Name='drag-lint.exe'" | Where-Object { $_.CommandLine -match [regex]::Escape($Root) } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
  if (Test-Path -LiteralPath $Root) { try { [IO.Directory]::Delete($Root, $true) } catch { Write-Host "note: could not remove $Root" } }
}
if($fail){ Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
