<#
  run_concat_in_loop_precision.ps1 -- `concat-in-loop` must flag STRING
  concatenation, not every self-referential assignment in a loop.

  THE BUG (found 2026-08-13 while triaging YADF; 2 of 6 sampled were false)
  ------------------------------------------------------------------------
  The query matched any `X := X <binop> Y`:

      rhs: (exprBinary lhs: (identifier) @lhs_id)

  with no constraint on the operator and none on the operand. So a plain loop
  counter was reported as quadratic string building:

      i := i + 1;      -- YADF.Layout.pas:445
      k := k + 2;      -- YADF.Layout.pas:2568

  and `i := i - 1` would have been too, since (kSub) is an exprBinary like any
  other. The message names `+` explicitly, so the pattern and the message
  disagreed.

  THE FIX, and what it does NOT fix
  ---------------------------------
  Two constraints, both derived from a dumped AST rather than guessed:
    * `operator: (kAdd)` -- nothing else concatenates.
    * the right operand may not start with a digit or `$`. A numeric literal on
      the right cannot be string concatenation -- `S := S + 1` does not compile
      in Delphi -- so this is type-safe reasoning without a type.

  It WAS type-blind for a VARIABLE operand: `i := i + Count` fired. Case 5
  asserted that honestly so the day it changed the test would say so. It
  changed on 2026-10-09 (Gitea drag-lint#7): the #not-declared-numeric?
  predicate reads `i: Integer` from the routine's var section and drops the
  match -- without an index, so no store-backed built-in was needed. Case 5
  now pins the flip; S := S + C above (C: string) still fires.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-concat-precision-$PID"
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}

if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
if (Test-Path $WorkDir) { Remove-Item -Recurse -Force $WorkDir }
New-Item -ItemType Directory $WorkDir | Out-Null

$fixture = Join-Path $WorkDir 'ConcatPrecision.pas'
$body = @"
unit ConcatPrecision;

interface

procedure P;

implementation

procedure P;
var
  i, k, Count: Integer;
  S: string;
  C: Char;
  Arr: TArray<Integer>;
begin
  i := 0; k := 0; Count := 2; S := ''; C := 'x';
  Arr := nil;
  while i < 10 do
  begin
    S := S + C;
    S := S + 'x';
    i := i + 1;
    k := k - 1;
    k := k + 2;
    i := i + Count;
    Arr := Arr + [i];
  end;
  Writeln(S, i, k, Length(Arr));
end;

procedure Q;
var
  T, U, V, W, Acc: string;
  j, k2: Integer;
begin
  Acc := ''; U := ''; V := ''; W := '';
  for j := 1 to 10 do
  begin
    T := 'row ';
    T := T + IntToStr(j);
    U := U + 'a';
    Writeln(T, U);
  end;
  for j := 1 to 10 do
  begin
    W := W + 'c';
    Writeln(W);
    W := '';
  end;
  for j := 1 to 10 do
  begin
    Acc := Acc + 'd';
    if j = 5 then Acc := '';
  end;
  for j := 1 to 10 do
  begin
    T := T + 'e';
    T := Trim(T);
  end;
  for j := 1 to 10 do
  begin
    for k2 := 1 to 3 do V := V + 'f';
    Writeln(V);
    V := '';
  end;
  Writeln(Acc, T);
end;

end.
"@
$norm = $body -replace "`r`n", "`n" -replace "`n", "`r`n"
[System.IO.File]::WriteAllText($fixture, $norm, [System.Text.Encoding]::ASCII)

# Resolve the statement lines from the fixture, so edits cannot decouple them.
$lines = [System.IO.File]::ReadAllLines($fixture)
function LineOf([string]$Needle) {
  for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i].Trim() -eq $Needle) { return $i + 1 } }
  return -1
}
$lnConcatVar = LineOf 'S := S + C;'
$lnConcatLit = LineOf "S := S + 'x';"
$lnIncOne    = LineOf 'i := i + 1;'
$lnDecOne    = LineOf 'k := k - 1;'
$lnIncTwo    = LineOf 'k := k + 2;'
$lnAddVar    = LineOf 'i := i + Count;'
$lnArrAppend = LineOf 'Arr := Arr + [i];'
Check 'all seven fixture statements located' (
  @($lnConcatVar,$lnConcatLit,$lnIncOne,$lnDecOne,$lnIncTwo,$lnAddVar,$lnArrAppend) -notcontains -1)

# `lint --rule` cannot be used: its validator rejects external .scm ids.
$fired = @()
foreach ($line in (& { $ErrorActionPreference = 'Continue'; & $Exe lint $fixture 2>$null })) {
  if ("$line" -match ':(\d+):\d+\s+\[\w+\]\s+concat-in-loop:') { $fired += [int]$Matches[1] }
}
$fired = @($fired | Sort-Object -Unique)
Write-Host ("  fired on lines: {0}" -f ($fired -join ', ')) -ForegroundColor DarkGray

Write-Host ''
Write-Host 'String concatenation in a loop MUST fire' -ForegroundColor Cyan
Check "S := S + C   (line $lnConcatVar)"   ($fired -contains $lnConcatVar)
Check "S := S + 'x' (line $lnConcatLit)"   ($fired -contains $lnConcatLit)

Write-Host ''
Write-Host 'Integer arithmetic in a loop MUST NOT fire' -ForegroundColor Cyan
Check "i := i + 1   (line $lnIncOne)  -- numeric literal operand" (-not ($fired -contains $lnIncOne))
Check "k := k + 2   (line $lnIncTwo)  -- numeric literal operand" (-not ($fired -contains $lnIncTwo))
Check "k := k - 1   (line $lnDecOne)  -- not even an addition"    (-not ($fired -contains $lnDecOne))

Write-Host ''
Write-Host 'Dynamic-array append in a loop MUST NOT fire' -ForegroundColor Cyan
# 2026-08-14. `Arr := Arr + [i]` is array append, not string concatenation, and
# `S := S + ['x']` does not compile -- so a right operand opening with `[` is
# type-safe to exclude WITHOUT a type, exactly like the numeric-literal rule
# above. Found by sampling 14 findings on drag-lint's own source: 5 were false
# positives and 4 of them were this shape (Doc.Facts, Doc.Strip, Lint.Baseline,
# Diagnostics.AstChecks). Removed 22 findings on drag-lint.
Check "Arr := Arr + [i] (line $lnArrAppend) -- array constructor operand" `
  (-not ($fired -contains $lnArrAppend)) `
  'the message advises TStringList/string.Join, which is nonsense for an array'

Write-Host ''
Write-Host 'A string REASSIGNED every iteration is not accumulated (L6)' -ForegroundColor Cyan
# 2026-09-23. `T := 'row '; T := T + IntToStr(j);` inside a loop rebuilds T from
# scratch each iteration: the concatenation is O(1) per pass, not O(n^2) over the
# loop, and the TStringList advice is nonsense for it. The exemption needs an
# UNCONDITIONAL reset -- a sibling statement in a block on the path from the
# concatenation up to the NEAREST loop -- whose right side does not read the
# variable. Each case below pins one edge of that.
$lnResetBefore = LineOf 'T := T + IntToStr(j);'
$lnSameLoopAcc = LineOf "U := U + 'a';"
$lnResetAfter  = LineOf "W := W + 'c';"
$lnCondReset   = LineOf "Acc := Acc + 'd';"
$lnReadsSelf   = LineOf "T := T + 'e';"
$lnInnerLoop   = LineOf "for k2 := 1 to 3 do V := V + 'f';"
Check 'all six L6 fixture statements located' (
  @($lnResetBefore,$lnSameLoopAcc,$lnResetAfter,$lnCondReset,$lnReadsSelf,$lnInnerLoop) -notcontains -1)
Check "T := 'row '; T := T + IntToStr(j) (line $lnResetBefore) -- reset BEFORE, MUST NOT fire" `
  (-not ($fired -contains $lnResetBefore))
Check "W := W + 'c' ... W := '' (line $lnResetAfter) -- reset AFTER in the same pass, MUST NOT fire" `
  (-not ($fired -contains $lnResetAfter))
Check "U := U + 'a' (line $lnSameLoopAcc) -- same loop, never reset, MUST fire (positive control)" `
  ($fired -contains $lnSameLoopAcc)
Check "Acc := Acc + 'd' (line $lnCondReset) -- reset only CONDITIONALLY, MUST fire" `
  ($fired -contains $lnCondReset)
Check "T := T + 'e'; T := Trim(T) (line $lnReadsSelf) -- a 'reset' that READS T is not one, MUST fire" `
  ($fired -contains $lnReadsSelf)
Check "V := V + 'f' in the INNER loop (line $lnInnerLoop) -- the outer reset does not cover it, MUST fire" `
  ($fired -contains $lnInnerLoop)

Write-Host ''
Write-Host 'THE FORMER LIMITATION, flipped by Gitea drag-lint#7' -ForegroundColor Cyan
Check "i := i + Count (line $lnAddVar) no longer fires -- i is declared Integer in the routine" `
  (-not ($fired -contains $lnAddVar)) 'if this fires again, #not-declared-numeric? is gone from concat-in-loop.scm'
# MERGE 2026-10-15: upstream's R11 pinned this very line the other way (type-blind without a
# store); the declaration-based predicate of drag-lint#7 answers it without one, so the
# store-backed filter (run_concat_in_loop_type_aware.ps1) now only matters for
# what the declaration cannot show.

Write-Host ''
# D23: the scratch folder is per run ($PID); remove it so they do not pile up in TEMP.
if (Test-Path $WorkDir) { Remove-Item -Recurse -Force $WorkDir -ErrorAction SilentlyContinue }
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
