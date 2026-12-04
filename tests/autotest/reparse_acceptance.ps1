#Requires -Version 7.3
<#
  reparse_acceptance.ps1 -- v163 TESTINFRA4 (T8): the re-parse ACCEPTANCE TABLE. A tool, not a runner
  (it is not named run_*.ps1, so the battery never enters it); its guard is run_reparse_acceptance_selftest.ps1.

  Compares an OLD index DB (the 1.61 re-parse) with a NEW one (the 1.63 re-parse), both FILE COPIES in a
  scratch folder, and prints one table:
    1. per-table row counts (drag-lint schema --format json, read-only): old / new / delta; a table whose
       count changed must be EXPLAINED by an X row (-Explain), else it is UNEXPLAINED and the run fails;
       a table present on only one side is reported as ADDED / DROPPED and needs an explanation too.
    2. the summary-line fields of the two re-parse logs (-OldLog / -NewLog; `=== name ... files=N symbols=N
       refs=N walked=N attempted=N up-to-date=N committed=N [..] parse-errors=N ===` per project): files,
       walked, committed, parse-errors per project, old vs new. Rule: committed must equal attempted (no
       rolled-back file) and parse-errors must not grow; a project missing on one side is reported.
    3. the X-row controls (-Controls): each is one read-only SELECT on the OLD or NEW copy compared to a
       number; a control that cannot run is a FAIL (never a skip).
    4. the real DBs are untouched (-RealDb): `-Snapshot <file>` writes size + mtime, `-Compare <file>`
       checks them again.

  Files for -Explain / -Controls are text, one entry per line, `#` starts a comment, fields split by `|`:
    Explain   <table>|<X row id>|<up|down|any>
    Controls  <id>|<old|new>|<SELECT returning one number>|<eq|ne|gt|ge|lt|le>|<number>
  The two DBs must not be the same file and must not live in a _D-RAG folder (a real project DB): the tool
  refuses with exit 2 -- a lane works on copies (LANE-RULES rule 3).

  Exit: 0 every row green, 1 any UNEXPLAINED / FAIL, 2 setup.
  Run: pwsh -File tests\autotest\reparse_acceptance.ps1 -Exe <drag-lint.exe> -OldDb <1.61 copy> -NewDb <1.63 copy>
         [-OldLog <f>] [-NewLog <f>] [-Explain <f>] [-Controls <f>] [-Out <report.txt>]
       pwsh -File ... -Snapshot <file> -RealDb <db>[,<db>...]     (before the re-parse)
       pwsh -File ... -Compare  <file>                             (after it)
#>
[CmdletBinding()]
param(
  [string]$Exe = '', [string]$OldDb = '', [string]$NewDb = '', [string]$OldLog = '', [string]$NewLog = '',
  [string]$Explain = '', [string]$Controls = '', [string]$Out = '',
  [string]$Snapshot = '', [string]$Compare = '', [string[]]$RealDb = @()
)
$ErrorActionPreference = 'Stop'
$script:Bad = 0
function Say([string]$s) { Write-Host $s; if ($Out) { [IO.File]::AppendAllText($Out, $s + "`r`n") } }
function Bad([string]$s) { $script:Bad++; Say ("  [FAIL] " + $s) }
function Ok([string]$s) { Say ("  [ok]   " + $s) }
function Setup([string]$s) { Write-Host ("SETUP: " + $s) -ForegroundColor Red; exit 2 }
if ($Out) { [IO.File]::WriteAllText($Out, '') }

# ---- the real-DB fingerprint (size + mtime) -------------------------------------------------------
if ($Snapshot -or $Compare) {
  if ($Snapshot) {
    if ($RealDb.Count -eq 0) { Setup '-Snapshot needs -RealDb' }
    $lines = foreach ($d in $RealDb) {
      if (-not (Test-Path -LiteralPath $d)) { Setup "no such DB: $d" }
      $i = Get-Item -LiteralPath $d
      '{0}|{1}|{2}' -f $i.FullName, $i.Length, $i.LastWriteTimeUtc.Ticks
    }
    [IO.File]::WriteAllText($Snapshot, (($lines -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
    Say "snapshot of $($RealDb.Count) real DB(s) written: $Snapshot"; exit 0
  }
  if (-not (Test-Path -LiteralPath $Compare)) { Setup "no snapshot: $Compare" }
  $n = 0
  foreach ($ln in (Get-Content -LiteralPath $Compare)) {
    if (-not $ln.Trim()) { continue }
    $f = $ln.Split('|'); $n++
    if (-not (Test-Path -LiteralPath $f[0])) { Bad "real DB vanished: $($f[0])"; continue }
    $i = Get-Item -LiteralPath $f[0]
    if ($i.Length -eq [long]$f[1] -and $i.LastWriteTimeUtc.Ticks -eq [long]$f[2]) { Ok "unchanged (size + mtime): $($f[0])" }
    else { Bad "real DB CHANGED: $($f[0]) size $($f[1]) -> $($i.Length)" }
  }
  if ($n -eq 0) { Bad 'the snapshot lists no DB (a compare of nothing proves nothing)' }
  if ($script:Bad -gt 0) { exit 1 } else { exit 0 }
}

# ---- setup ------------------------------------------------------------------------------------------
foreach ($p in @($Exe, $OldDb, $NewDb)) { if (-not $p -or -not (Test-Path -LiteralPath $p)) { Setup "not found: '$p'" } }
$oldFull = (Resolve-Path -LiteralPath $OldDb).ProviderPath; $newFull = (Resolve-Path -LiteralPath $NewDb).ProviderPath
if ($oldFull -ieq $newFull) { Setup 'OldDb and NewDb are the same file' }
foreach ($p in @($oldFull, $newFull)) { if ($p -match '(?i)\\_D-RAG\\') { Setup "refusing a DB inside a _D-RAG folder (a real project DB, not a copy): $p" } }

function Get-Tables([string]$Db) {
  $j = (& { $ErrorActionPreference = 'Continue'; & $Exe schema --db $Db --format json 2>&1 } | Out-String)
  try { $o = $j | ConvertFrom-Json -NoEnumerate } catch { Setup "schema JSON unreadable for ${Db}: $($j.Substring(0, [Math]::Min(200, $j.Length)))" }
  $h = [ordered]@{}
  foreach ($t in $o.tables) { $h[[string]$t.name] = [long]$t.row_count }
  return $h
}
function Get-Scalar([string]$Db, [string]$Sql) {
  $j = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --db $Db --json --query $Sql 2>&1 } | Out-String)
  try { $o = $j | ConvertFrom-Json -NoEnumerate } catch { return $null }
  if ($null -eq $o.rows -or @($o.rows).Count -lt 1) { return $null }
  return [double]@($o.rows)[0][0]   # rows are POSITIONAL arrays
}
function Read-Rules([string]$Path) {
  if (-not $Path) { return @() }
  if (-not (Test-Path -LiteralPath $Path)) { Setup "not found: $Path" }
  @(Get-Content -LiteralPath $Path | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('#') })
}

# ---- 1. per-table row counts --------------------------------------------------------------------------
Say '== 1. per-table row counts =='
$ot = Get-Tables $oldFull; $nt = Get-Tables $newFull
if ($ot.Count -eq 0 -or $nt.Count -eq 0) { Bad "a DB reports no tables (old=$($ot.Count) new=$($nt.Count))" }
$expl = @{}
foreach ($r in (Read-Rules $Explain)) { $f = $r.Split('|'); if ($f.Count -lt 3) { Setup "bad Explain line: $r" }; $expl[$f[0].Trim().ToLowerInvariant()] = @{ X = $f[1].Trim(); Dir = $f[2].Trim().ToLowerInvariant() } }
$usedExpl = @{}
Say ('  {0,-34} {1,12} {2,12} {3,12}  {4}' -f 'table', 'old', 'new', 'delta', 'verdict')
foreach ($name in (@($ot.Keys) + @($nt.Keys) | Sort-Object -Unique)) {
  $o = if ($ot.Contains($name)) { $ot[$name] } else { $null }
  $n = if ($nt.Contains($name)) { $nt[$name] } else { $null }
  $nv = if ($null -eq $n) { 0 } else { $n }; $ov = if ($null -eq $o) { 0 } else { $o }; $d = ([long]$nv) - ([long]$ov)
  $tag = if ($null -eq $o) { 'ADDED' } elseif ($null -eq $n) { 'DROPPED' } elseif ($d -eq 0) { 'same' } else { 'changed' }
  $verdict = $tag
  if ($tag -ne 'same') {
    $e = $expl[$name.ToLowerInvariant()]
    $dirOk = $e -and ($e.Dir -eq 'any' -or ($e.Dir -eq 'up' -and $d -gt 0) -or ($e.Dir -eq 'down' -and $d -lt 0))
    if ($dirOk) { $verdict = "$tag explained by $($e.X)"; $usedExpl[$name.ToLowerInvariant()] = $true }
    elseif ($e) { $verdict = "$tag UNEXPLAINED (X row $($e.X) says $($e.Dir), got delta $d)"; $script:Bad++ }
    else { $verdict = "$tag UNEXPLAINED"; $script:Bad++ }
  }
  Say ('  {0,-34} {1,12} {2,12} {3,12}  {4}' -f $name, $(if ($null -eq $o) { '-' } else { $o }), $(if ($null -eq $n) { '-' } else { $n }), $d, $verdict)
}
foreach ($k in $expl.Keys) { if (-not $usedExpl.ContainsKey($k)) { Say "  note: Explain row for '$k' ($($expl[$k].X)) matched no changed table" } }

# ---- 2. summary lines of the re-parse logs --------------------------------------------------------------
Say ''
Say '== 2. re-parse summary lines (files / walked / committed / parse-errors) =='
$rx = '===\s*(?<name>\S+)[^\r\n]*?\sfiles=(?<files>\d+)\s+symbols=(?<symbols>\d+)\s+refs=(?<refs>\d+)\s+walked=(?<walked>\d+)\s+attempted=(?<attempted>\d+)\s+up-to-date=(?<utd>\d+)\s+committed=(?<committed>\d+)\s+\[[^\]]*\]\s*parse-errors=(?<perr>\d+)\s*==='
function Read-Summary([string]$Path) {
  $h = [ordered]@{}
  if (-not $Path) { return $h }
  if (-not (Test-Path -LiteralPath $Path)) { Setup "not found: $Path" }
  foreach ($m in [regex]::Matches([IO.File]::ReadAllText($Path), $rx)) {
    $h[$m.Groups['name'].Value] = @{ files = [long]$m.Groups['files'].Value; walked = [long]$m.Groups['walked'].Value; attempted = [long]$m.Groups['attempted'].Value; committed = [long]$m.Groups['committed'].Value; perr = [long]$m.Groups['perr'].Value }
  }
  return $h
}
if ($OldLog -or $NewLog) {
  $os = Read-Summary $OldLog; $ns = Read-Summary $NewLog
  if ($os.Count -eq 0 -and $ns.Count -eq 0) { Bad 'neither log holds a summary line (the pattern matched nothing; a vacuous section is a defect)' }
  Say ('  {0,-26} {1,15} {2,15} {3,15} {4,13}' -f 'project', 'files o->n', 'walked o->n', 'committed o->n', 'perr o->n')
  foreach ($name in (@($os.Keys) + @($ns.Keys) | Sort-Object -Unique)) {
    $o = $os[$name]; $n = $ns[$name]
    if ($null -eq $o -or $null -eq $n) { Bad "project '$name' is in only one log (old=$($null -ne $o) new=$($null -ne $n))"; continue }
    Say ('  {0,-26} {1,15} {2,15} {3,15} {4,13}' -f $name, "$($o.files)->$($n.files)", "$($o.walked)->$($n.walked)", "$($o.committed)->$($n.committed)", "$($o.perr)->$($n.perr)")
    if ($n.committed -ne $n.attempted) { Bad "$name (new): committed=$($n.committed) != attempted=$($n.attempted) (rolled-back files)" }
    if ($n.perr -gt $o.perr) { Bad "${name}: parse-errors grew $($o.perr) -> $($n.perr)" }
    if ($n.files -gt $n.walked -and $n.walked -gt 0) { Bad "$name (new): files=$($n.files) > walked=$($n.walked) (a once-widened DB: needs --rebuild)" }
  }
} else { Say '  (no logs given: section skipped)' }

# ---- 3. the X-row controls ------------------------------------------------------------------------------------
Say ''
Say '== 3. X-row controls =='
$ctl = @(Read-Rules $Controls)
if ($Controls -and $ctl.Count -eq 0) { Bad 'the controls file holds no control (an empty set passes anything)' }
foreach ($c in $ctl) {
  $f = $c.Split('|'); if ($f.Count -lt 5) { Setup "bad Controls line: $c" }
  $id = $f[0].Trim(); $side = $f[1].Trim().ToLowerInvariant(); $sql = $f[2].Trim(); $op = $f[3].Trim().ToLowerInvariant(); $want = [double]$f[4].Trim()
  $db = if ($side -eq 'old') { $oldFull } elseif ($side -eq 'new') { $newFull } else { Setup "bad side in: $c" }
  $v = Get-Scalar $db $sql
  if ($null -eq $v) { Bad "${id} : the query returned nothing / failed on the $side copy: $sql"; continue }
  $pass = switch ($op) { 'eq' { $v -eq $want } 'ne' { $v -ne $want } 'gt' { $v -gt $want } 'ge' { $v -ge $want } 'lt' { $v -lt $want } 'le' { $v -le $want } default { Setup "bad op in: $c" } }
  if ($pass) { Ok "${id} : $v $op $want ($side)" } else { Bad "${id} : got $v, wanted $op $want ($side)" }
}
if (-not $Controls) { Say '  (no controls given: section skipped)' }

Say ''
if ($script:Bad -gt 0) { Say "REPARSE ACCEPTANCE: FAIL ($($script:Bad) red row(s))"; exit 1 }
Say 'REPARSE ACCEPTANCE: PASS'
exit 0
