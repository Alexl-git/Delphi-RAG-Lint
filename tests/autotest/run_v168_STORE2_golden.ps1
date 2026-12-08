<#
  run_v168_STORE2_golden.ps1 -- golden ROW-IDENTITY harness for storage changes (1.68 STORE2-HARNESS).
  Drives tests\autotest\golden_store_diff.ps1 over the corpus golden_store_corpus.ps1 builds from the repo.

    pwsh -File tests\autotest\run_v168_STORE2_golden.ps1 [-Exe <engine>] [-ExeB <changed engine>] [-Full] [-Keep]

  Default (battery): small corpus (~190 files), -Exe against itself (self-check: the index is deterministic and the
  harness sees no difference where there is none). -ExeB <changed engine>: G2-G4 become the A/B row-identity proof.
  -Full: the ~1550-file corpus (minutes per index: on demand, not in the battery).
  G* = harness checks, P* = positive controls (a real difference MUST be found and its table named),
  N1 = negative control (renumbered ids MUST compare identical: the id remap works).
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$ExeB    = '',
  [switch]$Full,
  [switch]$Keep,
  [string]$WorkDir = "$env:TEMP\draglint_v168_store2_golden_$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
if (-not $ExeB) { $ExeB = $Exe }
try {
$ErrorActionPreference = 'Continue'
$script:nPass = 0; $script:nFail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:nPass++; Write-Host "[PASS] $Name" -ForegroundColor Green }
  else { $script:nFail++; Write-Host "[FAIL] $Name" -ForegroundColor Red; if ($Detail) { Write-Host "      $Detail" -ForegroundColor DarkGray } }
}
foreach ($e in $Exe, $ExeB) { if (-not (Test-Path $e)) { Write-Host "FATAL: exe not found: $e" -ForegroundColor Red; exit 2 } }
$Exe = (Resolve-Path $Exe).Path; $ExeB = (Resolve-Path $ExeB).Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
[IO.Directory]::CreateDirectory($WorkDir) | Out-Null
$size = if ($Full) { 'full' } else { 'small' }
$harness = Join-Path $PSScriptRoot 'golden_store_diff.ps1'
$dll = Join-Path (Split-Path -Parent $Exe) 'sqlite3.dll'

# ---- G1: the corpus is re-created byte for byte from the pinned commit ----
$pinned = @{ 'small' = '7ff019a481ea894ce0fb964b1324498d2f99d5957c65d57a69f71056b95122ad'; 'full' = 'e8fcbdfe54da739c3b1442e382082495b988635436f95e69c53c114cd20e0dd0' }
$corpus = Join-Path $WorkDir 'corpus-src'
$c = (& { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'golden_store_corpus.ps1') -Dest $corpus -Size $size 2>&1 } | ForEach-Object { "$_" }) -join "`n"
Check "G1 corpus ($size) rebuilt from 4f1aa886e with the pinned manifest" ($c -match "manifest sha256 $($pinned[$size])") $c

# ---- G2-G4: the harness itself (A vs B; A = B is the self-check) ----
$out = Join-Path $WorkDir 'harness.log'
& { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File $harness -ExeA $Exe -ExeB $ExeB -Mode both -Corpus $corpus -WorkDir (Join-Path $WorkDir 'run') -Quiet *> $out }
$code = $LASTEXITCODE
$h = [IO.File]::ReadAllText($out)
$tail = (Get-Content $out | Select-String -Pattern '^(RESULT|ERROR|index |edits:|timing:|GOLDEN)' | ForEach-Object { $_.Line }) -join "`n"
Check 'G2 harness exits 0 (no difference, no error)' ($code -eq 0) "exit $code`n$tail"
$m = [regex]::Match($h, 'RESULT fresh: IDENTICAL \((\d+) tables, (\d+) rows\)')
Check 'G3 fresh: IDENTICAL over > 40 tables and > 50000 rows' ($m.Success -and [int]$m.Groups[1].Value -gt 40 -and [long]$m.Groups[2].Value -gt 50000) $tail
Check 'G4 in place: IDENTICAL' ($h -match 'RESULT inplace: IDENTICAL') $tail
$ed = [regex]::Match($h, 'edits: ([^\r\n]+)').Groups[1].Value
$kinds = @('add 1', 'addproc ', 'append ', 'delete', 'dfm ', 'shift ', 'touch ')
Check 'G5 the in-place edit set covers add / add routine / append / delete / DFM / shift / touch' (@($kinds | Where-Object { $ed -notmatch [regex]::Escape($_) }).Count -eq 0) $ed

# ---- G6: the edits reached the in-place DB (else G4 compares two copies of the base) ----
. (Join-Path $PSScriptRoot '..\DlSqlite.ps1')
Import-DlSqlite -Dll $dll
$ia = Join-Path $WorkDir 'run\inplace\a.sqlite'; $ib = Join-Path $WorkDir 'run\inplace\base.sqlite'
$addA = [DlSqlite]::Scalar($ia, "SELECT count(*) FROM symbols WHERE name LIKE 'GoldenEditAdded%'")
$newA = [DlSqlite]::Scalar($ia, "SELECT count(*) FROM files WHERE path LIKE '%GoldenAdded.pas'")
$filesBase = [DlSqlite]::Scalar($ib, 'SELECT count(*) FROM files'); $filesA = [DlSqlite]::Scalar($ia, 'SELECT count(*) FROM files')
$delCount = ([regex]::Matches((Get-Content (Join-Path $WorkDir 'run\edits.txt') -Raw), '(?m)^delete')).Count
Check 'G6 in-place DB holds the added routines + new unit and lost the deleted units' (($addA -gt 0) -and ($newA -eq 1) -and ($filesA -lt $filesBase)) "added routines $addA, new unit $newA, files base $filesBase -> in place $filesA (deleted units $delCount)"

# ---- P1 / P2 / N1: controls on a copy of the fresh A DB ----
$fa = Join-Path $WorkDir 'run\fresh\a.sqlite'
function Run-Compare([string]$Tag, [string[]]$Extra) {
  $o = Join-Path $WorkDir "$Tag.log"
  & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File $harness -CompareDbA $fa -CompareDbB $fa -Root (Join-Path $WorkDir 'run\corpus') -WorkDir (Join-Path $WorkDir $Tag) -SqliteDll $dll -Quiet @Extra *> $o }
  return @{ Code = $LASTEXITCODE; Out = [IO.File]::ReadAllText($o) }
}
$p1 = Run-Compare 'p1' @('-PerturbB', 'DELETE FROM call_edges WHERE rowid = (SELECT min(rowid) FROM call_edges)')
$r1 = [regex]::Match($p1.Out, 'RESULT compare: DIFFERENT \((\d+) table\(s\): ([^)]*)\)')
Check 'P1 one dropped call edge: exit 1, exactly table call_edges named' (($p1.Code -eq 1) -and $r1.Success -and $r1.Groups[2].Value -eq 'call_edges') "exit $($p1.Code): $($r1.Value)"
$p2 = Run-Compare 'p2' @('-PerturbB', "UPDATE symbols SET end_col = end_col + 1 WHERE id = (SELECT min(id) FROM symbols WHERE kind = 'method')")
$r2 = [regex]::Match($p2.Out, 'RESULT compare: DIFFERENT \((\d+) table\(s\): ([^)]*)\)')
Check 'P2 one changed symbol row: exit 1, exactly table symbols named' (($p2.Code -eq 1) -and $r2.Success -and $r2.Groups[2].Value -eq 'symbols') "exit $($p2.Code): $($r2.Value)"
$n1 = Run-Compare 'n1' @('-RenumberB')
Check 'N1 every files / symbols / refs id renumbered: still IDENTICAL (ids are remapped to content)' (($n1.Code -eq 0) -and ($n1.Out -match 'renumber compare-B: \d+ row') -and ($n1.Out -match 'RESULT compare: IDENTICAL')) (($n1.Out -split "`n" | Select-String -Pattern 'RESULT|renumber|ERROR|only|DIFF') -join "`n")

if (-not $Keep -and (Test-Path $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ("v168 STORE2 golden ($size): {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }
