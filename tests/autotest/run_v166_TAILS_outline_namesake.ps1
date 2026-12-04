# Acceptance runner for TAILS166-G (1.66): `outline --file <path not in the DB>` must not answer from the
# indexed file of the same unit name.
#
# Usage: run_v166_TAILS_outline_namesake.ps1 -Exe <drag-lint.exe> [-ExpectRed] [-Scratch <dir>]
#   -ExpectRed : the engine is the BASE engine; the assertions on the copy must FAIL (exit 0 = the RED is real).
# Assertions: dir A is indexed; unit B\Alpha.pas = A\Alpha.pas + one added routine.
#   1 (control) outline A\Alpha.pas prints the original rows, no stderr note.
#   2 outline B\Alpha.pas with A's DB lists the ADDED routine at B's line numbers and prints one stderr note
#     `path not in DB: <path> (indexed namesake: <A path>) -- outlined from the file`.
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
& $Exe index $A --db $Db *> $null
function Run([string]$f) {
  $all = @(& $Exe outline --file $f --db $Db 2>&1)
  $code = $LASTEXITCODE
  $errs = ($all | Where-Object { $_ -is [Management.Automation.ErrorRecord] } | ForEach-Object { $_.ToString() }) -join [char]10
  $outs = ($all | Where-Object { $_ -isnot [Management.Automation.ErrorRecord] } | ForEach-Object { "$_" }) -join [char]10
  [pscustomobject]@{ Out = $outs; Err = $errs; Code = $code }
}
$fail = @()
$ra = Run (Join-Path $A 'Alpha.pas')
if ($ra.Out -notmatch 'OrigOne') { $fail += 'control: A outline lacks OrigOne' }
if ($ra.Out -match 'AddedTwo') { $fail += 'control: A outline has AddedTwo' }
if ($ra.Err -match 'path not in DB') { $fail += 'control: note printed for an indexed path' }
$rb = Run (Join-Path $B 'Alpha.pas')
if ($rb.Out -notmatch 'AddedTwo') { $fail += 'B outline lacks the added routine AddedTwo' }
if ($rb.Err -notmatch 'path not in DB: .*B[\\]Alpha\.pas \(indexed namesake: .*A[\\]Alpha\.pas\) -- outlined from the file') { $fail += 'B outline lacks the stderr note' }
Write-Host ("failures={0}" -f $fail.Count)
$fail | ForEach-Object { Write-Host "  FAIL: $_" }
if ($ExpectRed) { if ($fail.Count -gt 0) { Write-Host 'RED confirmed'; exit 0 } else { Write-Host 'RED NOT real'; exit 1 } }
if ($fail.Count -gt 0) { exit 1 } else { Write-Host 'GREEN'; exit 0 }
