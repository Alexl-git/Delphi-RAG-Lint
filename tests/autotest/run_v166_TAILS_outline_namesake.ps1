# Acceptance runner for TAILS166-G (1.66): `outline --file <path not in the DB>` must not answer from the
# indexed file of the same unit name.
#
# Usage: run_v166_TAILS_outline_namesake.ps1 -Exe <drag-lint.exe> [-ExpectRed] [-Scratch <dir>]
#   -ExpectRed : the engine is the BASE engine; the assertions on the copy must FAIL (exit 0 = the RED is real).
# Assertions: dir A is indexed; unit B\Alpha.pas = A\Alpha.pas + one added routine.
#   1 (control) outline A\Alpha.pas prints the original rows, no stderr note.
#   2 outline B\Alpha.pas with A's DB lists the ADDED routine at B's line numbers and prints one stderr note
#     `path not in DB: <path> (indexed namesake: <A path>) -- outlined from the file`.
#   3 (REVFIX-166, REV-166 should-fix 3) the OutlineFreshParse exemption of run_migrate_site_guard.ps1 writes ONLY its
#     throw-away temp DB: every a.sqlite* file hashes the same before and after both outlines, and no dl-outline-* file
#     is left in TEMP. The engine runs with TEMP / TMP on a private folder watched by a FileSystemWatcher: POSITIVE
#     CONTROLS -- the watcher sees dl-outline-<pid>.sqlite created during outline B (so "none left" is observed, not an
#     unused folder), sees nothing during outline A (an indexed path), and a real write (index of a changed A) does
#     change the hash.
param(
  [Parameter(Mandatory)][string]$Exe,
  [switch]$ExpectRed,
  [string]$Scratch = ''
)
$ErrorActionPreference = 'Stop'
if (-not $Scratch) { $Scratch = Join-Path $env:TEMP "outline-namesake-$PID" }
$A = Join-Path $Scratch 'A'; $B = Join-Path $Scratch 'B'; $Db = Join-Path $Scratch 'a.sqlite'
foreach ($d in $A, $B) { [IO.Directory]::CreateDirectory($d) | Out-Null }
if (Test-Path $Db) { [IO.File]::Delete($Db) }
$src = "unit Alpha;`r`n`r`ninterface`r`n`r`nprocedure OrigOne;`r`n`r`nimplementation`r`n`r`nprocedure OrigOne;`r`nbegin`r`nend;`r`n`r`nend.`r`n"
[IO.File]::WriteAllText((Join-Path $A 'Alpha.pas'), $src, [Text.Encoding]::ASCII)
$srcB = $src.Replace("procedure OrigOne;`r`n`r`nimplementation", "procedure OrigOne;`r`nprocedure AddedTwo;`r`n`r`nimplementation").Replace("end;`r`n`r`nend.", "end;`r`n`r`nprocedure AddedTwo;`r`nbegin`r`nend;`r`n`r`nend.")
[IO.File]::WriteAllText((Join-Path $B 'Alpha.pas'), $srcB, [Text.Encoding]::ASCII)
$ErrorActionPreference = "Continue"
& { $ErrorActionPreference = 'Continue'; & $Exe index $A --db $Db *> $null }
# a private TEMP for the outline runs (OutlineFreshParse puts its temp DB in GetTempPath = TMP / TEMP)
$Tmp = Join-Path $Scratch 'tmp'
if (Test-Path $Tmp) { [IO.Directory]::Delete($Tmp, $true) }
[IO.Directory]::CreateDirectory($Tmp) | Out-Null
function DbState { (@(Get-ChildItem -LiteralPath $Scratch -File -Filter 'a.sqlite*' | Sort-Object Name | ForEach-Object { "$($_.Name)=$((Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash)" }) -join ';') }
function TempLeft { @(Get-ChildItem -LiteralPath $Tmp -File -Filter 'dl-outline-*' | ForEach-Object { $_.Name }) }
function Run([string]$f) {
  $oldTemp = $env:TEMP; $oldTmp = $env:TMP
  $env:TEMP = $Tmp; $env:TMP = $Tmp
  try { $all = @(& { $ErrorActionPreference = 'Continue'; & $Exe outline --file $f --db $Db 2>&1 }); $code = $LASTEXITCODE } finally { $env:TEMP = $oldTemp; $env:TMP = $oldTmp }
  $errs = ($all | Where-Object { $_ -is [Management.Automation.ErrorRecord] } | ForEach-Object { $_.ToString() }) -join [char]10
  $outs = ($all | Where-Object { $_ -isnot [Management.Automation.ErrorRecord] } | ForEach-Object { "$_" }) -join [char]10
  [pscustomobject]@{ Out = $outs; Err = $errs; Code = $code }
}
$watch = [IO.FileSystemWatcher]::new($Tmp, 'dl-outline-*')
$srcId = "outline-namesake-$PID"
Register-ObjectEvent -InputObject $watch -EventName Created -SourceIdentifier $srcId | Out-Null
$watch.EnableRaisingEvents = $true
function Seen { $n = @(Get-Event -SourceIdentifier $srcId -ErrorAction SilentlyContinue | ForEach-Object { $_.SourceEventArgs.Name }); Get-Event -SourceIdentifier $srcId -ErrorAction SilentlyContinue | Remove-Event; $n }
$fail = @()
$db0 = DbState
$ra = Run (Join-Path $A 'Alpha.pas')
if ($ra.Out -notmatch 'OrigOne') { $fail += 'control: A outline lacks OrigOne' }
if ($ra.Out -match 'AddedTwo') { $fail += 'control: A outline has AddedTwo' }
if ($ra.Err -match 'path not in DB') { $fail += 'control: note printed for an indexed path' }
$null = Wait-Event -SourceIdentifier $srcId -Timeout 1
$seenA = @(Seen)
if ($seenA.Count -gt 0) { $fail += "control: outline of an indexed path made a temp DB ($($seenA -join ', '))" }
$rb = Run (Join-Path $B 'Alpha.pas')
if ($rb.Out -notmatch 'AddedTwo') { $fail += 'B outline lacks the added routine AddedTwo' }
# REVFIX-166: the header promises B's line numbers (declared on line 6, implemented 14-16); A has no such routine
if ($rb.Out -notmatch '(?m)^procedure\s+Alpha\.AddedTwo\s+6\s+\[impl 14-16\]') { $fail += "B outline: AddedTwo not at B's lines (6, impl 14-16)" }
if ($rb.Err -notmatch 'path not in DB: .*B[\\]Alpha\.pas \(indexed namesake: .*A[\\]Alpha\.pas\) -- outlined from the file') { $fail += 'B outline lacks the stderr note' }
# REVFIX-166: the exemption writes only its temp DB, and deletes it
$null = Wait-Event -SourceIdentifier $srcId -Timeout 5
$seenB = @(Seen)
if (-not ($seenB | Where-Object { $_ -match '^dl-outline-\d+\.sqlite$' })) { $fail += "positive control: the watcher saw no dl-outline-<pid>.sqlite in the private TEMP during outline B (saw: $($seenB -join ', '))" }
$left = @(TempLeft)
if ($left.Count -gt 0) { $fail += "outline B left its temp DB behind: $($left -join ', ')" }
$db1 = DbState
if ($db1 -ne $db0) { $fail += "the --db changed under outline (before: $db0; after: $db1)" }
Unregister-Event -SourceIdentifier $srcId -ErrorAction SilentlyContinue
$watch.Dispose()
# positive control of the hash check: a real write (index of a changed A) changes it
[IO.File]::WriteAllText((Join-Path $A 'Alpha.pas'), $srcB, [Text.Encoding]::ASCII)
& { $ErrorActionPreference = 'Continue'; & $Exe index $A --db $Db *> $null }
if ((DbState) -eq $db1) { $fail += 'positive control: an index of a changed A left every a.sqlite* hash unchanged (the hash check cannot see a write)' }
Write-Host ("failures={0}" -f $fail.Count)
$fail | ForEach-Object { Write-Host "  FAIL: $_" }
if ($ExpectRed) { if ($fail.Count -gt 0) { Write-Host 'RED confirmed'; exit 0 } else { Write-Host 'RED NOT real'; exit 1 } }
if ($fail.Count -gt 0) { exit 1 } else { Write-Host 'GREEN'; exit 0 }
