<#
  run_v165_X16_comment_edit_guard.ps1 -- v165 EXT-PIN X16: a COMMENT-ONLY edit in a hashed unit must
  not force a re-pin of the extractor or the resolver version guard; a CODE edit still must.

  Part A (unit): ConvertTo-PascalCodeOnly (the '# >>> PascalCodeOnly' block, identical in both guards) drops // { } (* *)
  comments, keeps {$..} directives and '...' strings verbatim, and collapses whitespace.
  Part B (end to end): a scratch copy of the repo's *.pas + the two guards + their baselines; each guard
  is pinned on the copy, then one file is edited at a time and the guard's exit code read:
    comment-only edits (// line, { } and (* *) mid-file, a dl:ok marker re-worded) -> exit 0
    positive controls: a code token, a {$DEFINE} directive                       -> exit 1
  RED before X16: every comment-only edit moved the hash (exit 1).

  Usage: pwsh -File run_v165_X16_comment_edit_guard.ps1 [-Exe <ignored>]   (reads source only)
#>
[CmdletBinding()]
param([string]$Exe = '')
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$script:pass = 0; $script:fail = 0
function Check([bool]$Ok, [string]$What) {
  if ($Ok) { $script:pass++; Write-Host "PASS $What" } else { $script:fail++; Write-Host "FAIL $What" }
}

# ---- Part A: the normaliser ---------------------------------------------------------------------
function Get-NormBlock([string]$Guard) {
  $g = [IO.File]::ReadAllText((Join-Path $PSScriptRoot $Guard))
  $m = [regex]::Match($g, '(?s)# >>> PascalCodeOnly.*?# <<< PascalCodeOnly')
  if ($m.Success) { $m.Value } else { '' }
}
$blkE = Get-NormBlock 'run_extractor_version_guard.ps1'
$blkR = Get-NormBlock 'run_resolver_version_guard.ps1'
Check ($blkE.Length -gt 0) 'A0 the extractor guard carries the PascalCodeOnly block'
Check ($blkE.Length -gt 0 -and $blkE -eq $blkR) 'A0 the resolver guard carries the IDENTICAL block (no drift between the two guards)'
if ($blkE.Length -gt 0) {
  . ([scriptblock]::Create($blkE))
  $n = { param($s) ConvertTo-PascalCodeOnly $s }
  Check ((& $n "a := 1; // note`r`nb := 2;") -eq (& $n "a := 1;`r`nb := 2;")) 'A1 // line comment dropped'
  Check ((& $n "a{x}b") -eq 'a b') 'A2 { } comment separates tokens (a{x}b = a b)'
  Check ((& $n "a (* x`r`n y *) b") -eq 'a b') 'A3 (* *) comment over lines dropped'
  Check ((& $n "/// <summary>x</summary>`r`nprocedure P;") -eq 'procedure P;') 'A4 /// doc line dropped'
  Check ((& $n "{`$IFDEF X}a{`$ENDIF}") -ne (& $n "{`$IFDEF Y}a{`$ENDIF}")) 'A5 {$..} directive kept (IFDEF X <> IFDEF Y)'
  Check ((& $n "(*`$I foo.inc*)") -eq "(*`$I foo.inc*)") 'A6 (*$..*) directive kept'
  Check ((& $n "s := '// not a comment';") -eq "s := '// not a comment';") 'A7 // inside a string kept'
  Check ((& $n "s := '{x}';") -ne (& $n "s := '{y}';")) 'A8 { } inside a string kept'
  Check ((& $n "s := 'it''s'; // c") -eq "s := 'it''s';") "A9 '' escape inside a string"
  Check ((& $n "a  :=`t1;") -eq (& $n "a := 1;")) 'A10 whitespace runs collapse'
  Check ((& $n "a := 1;") -ne (& $n "a := 2;")) 'A11 positive control: a code change differs'
  Check ((& $n "s:= '''`r`nabc // x`r`n''';") -ne (& $n "s:= '''`r`nabc // y`r`n''';")) 'A12 // inside a triple-quote multi-line string is code (REVFIX-EXT 1)'
  Check ((& $n "s:= '''`r`nabc { x }`r`n''';") -ne (& $n "s:= '''`r`nabc { y }`r`n''';")) 'A13 { } inside a triple-quote multi-line string is code (REVFIX-EXT 1)'
  Check ((& $n "q:= '''';  // c") -eq (& $n "q:= '''';")) 'A14 the four-quote char literal does not open a multi-line string'
}

# ---- Part B: both guards on a scratch repo copy ---------------------------------------------------
$work = Join-Path $env:TEMP ('x16guard-' + [guid]::NewGuid().ToString('N'))
try {
  [void][IO.Directory]::CreateDirectory("$work\tests\autotest")
  $null = robocopy (Join-Path $repo 'src') "$work\src" *.pas /E /NFL /NDL /NJH /NJS /R:0 /W:0
  foreach ($f in 'extractor-version.baseline', 'resolver-version.baseline', 'resolver-surface.txt') {
    Copy-Item (Join-Path $repo "tests\$f") "$work\tests\$f"
  }
  foreach ($g in 'run_extractor_version_guard.ps1', 'run_resolver_version_guard.ps1') {
    Copy-Item (Join-Path $PSScriptRoot $g) "$work\tests\autotest\$g"
  }

  function Invoke-Guard([string]$Name) {
    $o = & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File "$work\tests\autotest\$Name" 2>&1 | ForEach-Object { "$_" } } | Out-String
    [pscustomobject]@{ Exit = $LASTEXITCODE; Out = $o }
  }
  # Pin a guard on the copy: a probe version line makes it print the CURRENT <version>|<hash>.
  function Set-Pin([string]$Guard, [string]$Baseline) {
    $bl = "$work\tests\$Baseline"
    [IO.File]::WriteAllText($bl, "0.0.0-probe|x`r`n", [Text.Encoding]::ASCII)
    $r = Invoke-Guard $Guard
    $line = ([regex]::Matches($r.Out, '(?m)(\d+\.\d+\.\d+[^|\s]*\|[0-9a-f]{64})\s*$') | Select-Object -Last 1)
    if (-not $line) { return $false }
    [IO.File]::WriteAllText($bl, $line.Groups[1].Value + "`r`n", [Text.Encoding]::ASCII)
    return ((Invoke-Guard $Guard).Exit -eq 0)
  }
  Check (Set-Pin 'run_extractor_version_guard.ps1' 'extractor-version.baseline') 'B0 extractor guard pinned on the copy (exit 0)'
  Check (Set-Pin 'run_resolver_version_guard.ps1' 'resolver-version.baseline') 'B0 resolver guard pinned on the copy (exit 0)'

  # One edit, one guard run, file restored byte-identical.
  function Test-Edit([string]$Rel, [scriptblock]$Edit, [string]$Guard, [int]$Want, [string]$What) {
    $p = Join-Path $work $Rel
    $orig = [IO.File]::ReadAllBytes($p)
    $text = [Text.Encoding]::ASCII.GetString($orig)
    [IO.File]::WriteAllText($p, (& $Edit $text), [Text.Encoding]::ASCII)
    $r = Invoke-Guard $Guard
    [IO.File]::WriteAllBytes($p, $orig)
    Check ($r.Exit -eq $Want) "$What (exit $($r.Exit), want $Want)"
  }
  $parser = 'src\parser\DRagLint.Parser.Delphi13.pas'
  $res    = 'src\index\DRagLint.Index.CallResolver.pas'
  $sto    = 'src\storage\DRagLint.Storage.SQLite.pas'
  $eg = 'run_extractor_version_guard.ps1'; $rg = 'run_resolver_version_guard.ps1'
  Test-Edit $parser { param($t) $t + "// X16 probe: a trailing line comment`r`n" } $eg 0 'B1 extractor: // line appended -> unchanged'
  Test-Edit $parser { param($t) $t -replace '(?m)^implementation\r?$', "implementation`r`n{ X16 probe }`r`n(* X16 probe *)`r`n/// <summary>X16</summary>" } $eg 0 'B2 extractor: { } (* *) /// after implementation -> unchanged'
  Test-Edit $sto { param($t) ([regex]'(?m)^((?:procedure|function)\s+\w+\.PutSymbolFacts\b[^\r\n]*\r?\n)').Replace($t, "`$1// X16 probe inside an emit slice`r`n", 1) } $eg 0 'B3 extractor: // line inside the PutSymbolFacts emit slice -> unchanged'
  Test-Edit $res { param($t) $t + "// X16 probe`r`n" } $rg 0 'B4 resolver: // line appended to CallResolver -> unchanged'
  Test-Edit $sto { param($t) $t -replace 'REVIEWED 2026-12-02 \(v163 INT2\): memo read', 'REVIEWED 2026-12-03 (X16 probe): memo read' } $rg 0 'B5 resolver: dl:ok marker re-worded in PersistGlobalArgWrites -> unchanged'
  Test-Edit $parser { param($t) $t + "X16Probe`r`n" } $eg 1 'B6 positive control: extractor: a code token -> FAIL'
  Test-Edit $parser { param($t) $t + "{`$DEFINE X16PROBE}`r`n" } $eg 1 'B7 positive control: extractor: a {$DEFINE} directive -> FAIL'
  Test-Edit $res { param($t) $t + "X16Probe`r`n" } $rg 1 'B8 positive control: resolver: a code token -> FAIL'
  Test-Edit $sto { param($t) ([regex]'QAnc\.Open;  // dl:ok dataset-open-without-close').Replace($t, 'QAnc.Open; X16Probe;  // dl:ok dataset-open-without-close', 1) } $rg 1 'B9 positive control: resolver: code token in PersistGlobalArgWrites -> FAIL (it is resolver surface)'
}
finally {
  if (Test-Path -LiteralPath $work) { [IO.Directory]::Delete($work, $true) }
}
Write-Host ("{0} passed, {1} failed" -f $script:pass, $script:fail)
if ($script:fail) { exit 1 } else { exit 0 }
