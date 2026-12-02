<#
  run_v163_X71_usages_modes.ps1 -- 1.63 EXT163-FACTS.1b: `usages` buckets and member_accesses.mode on a DB that
  carries refs.access_mode (X6-1), and X7-1 (CONTRACTS-163 0.4 / 0.5).
  Defect (lane, before 1.1b): Storage FindCallersByName selected `refs.*, ma.mode AS access_mode` -- on a 1.63 DB two
  columns named access_mode; FindField took refs.access_mode, and 'readwrite' / 'var' fell into `calls`.
  X7-1 (1.61 defect): member_accesses.mode of a PROJECT member said 'read' for `Inc(P.Count)` (38) and for
  `TakeVar(P.Filtered)` (39) -- the resolver never saw refs.access_mode (its ref loader did not read it).
  Rule (1.63): a decided refs.access_mode (read | write | readwrite | var) wins; NULL / '?' / 'addr' fall back to
  member_accesses.mode (a pre-1.63 DB has only that). Buckets: read -> reads; write, readwrite, var -> writes.
  Part A (pre-1.63 DB built by -OldExe, read by the lane exe): every bucket EQUALS 1.61's, line by line.
  Part B (1.63 DB): Filtered reads 28,35 / writes 30,32,34,37,39 / calls none; Count writes 38; Tag writes 33.
  Part C (X7-1): member_accesses.mode 38 = write, 39 = write; positive control 35 = read, 37 = write.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$OldExe = '', [switch]$KeepScratch)
if (-not $OldExe -and $env:DRAGLINT_OLD_EXE) { $OldExe = $env:DRAGLINT_OLD_EXE }   # battery: INT sets DRAGLINT_OLD_EXE to a pre-1.63 engine (the battery passes no -OldExe)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
if ($OldExe -eq '') { $OldExe = Join-Path $repo 'third_party\dll-win64\drag-lint.exe' }
$work = V163-NewWork 'x71'

function Get-Buckets([string]$E, [string]$Db, [string]$Name) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $E usages --name $Name --db $Db --json 2>$null }
  try { $j = ($raw -join "`n") | ConvertFrom-Json -NoEnumerate } catch { return $null }
  $o = [ordered]@{}
  foreach ($b in 'reads', 'writes', 'calls') { $o[$b] = (@($j.$b | ForEach-Object { [int]$_.line }) | Sort-Object) -join ',' }
  return [pscustomobject]$o
}
function Show($B) { if ($null -eq $B) { 'no answer' } else { "reads=$($B.reads) writes=$($B.writes) calls=$($B.calls)" } }

try {
  $fx = Join-Path $repo 'tests\fixtures\v163\x61-member-mode'
  # Part A -- pre-1.63 DB: the lane exe reads it exactly as 1.61 does
  if (Test-Path $OldExe) {
    $o = V163-Index $OldExe $fx $work 'old'
    foreach ($n in 'Filtered', 'Count', 'Tag') {
      $want = Get-Buckets $OldExe $o.Db $n
      $got  = Get-Buckets $Exe    $o.Db $n
      V163-Check "A pre-1.63 DB: usages $n equals 1.61" (($null -ne $want) -and ((Show $want) -eq (Show $got))) "1.61 $(Show $want) / lane $(Show $got)"
    }
  }
  else { V163-Check 'A pre-1.63 engine present' $false "no -OldExe at $OldExe" }

  # Part B -- 1.63 DB
  $i = V163-Index $Exe $fx $work 'new'
  $want = @{ Filtered = 'reads=28,35 writes=30,32,34,37,39 calls='; Count = 'reads= writes=38 calls='; Tag = 'reads= writes=33 calls=' }
  foreach ($n in 'Filtered', 'Count', 'Tag') {
    $got = Show (Get-Buckets $Exe $i.Db $n)
    V163-Check "B 1.63 DB: usages $n" ($got -eq $want[$n]) "got $got"
  }

  # Part C -- X7-1 member_accesses.mode from refs.access_mode
  $r = V163-Sql $Exe $i.Db ("SELECT r.start_line AS ln, m.mode AS mm FROM refs r JOIN member_accesses m ON m.ref_id = r.id " +
                            "WHERE r.kind = 'member-access' AND r.start_line BETWEEN 35 AND 39")
  $mm = @{}; foreach ($x in @($r)) { $mm[[int]$x.ln] = "$($x.mm)" }
  foreach ($p in @(@(38, 'write', 'X7-1 Inc(P.Count)'), @(39, 'write', 'X7-1 TakeVar(P.Filtered)'),
                   @(35, 'read', 'control if P.Filtered'), @(37, 'write', 'control P.Filtered :='))) {
    V163-Check "C member_accesses.mode line $($p[0]) = $($p[1]) ($($p[2]))" ($mm[[int]$p[0]] -eq $p[1]) "got=$($mm[[int]$p[0]])"
  }
}
finally { }
V163-Finish 'run_v163_X71_usages_modes' $work -Keep:$KeepScratch
