# x16_part_a.ps1 -- Part A of run_v165_X16_comment_edit_guard.ps1, verbatim expressions, run in a pwsh child by the
# DLT.T3s5.X16CommentEditGuard twin: prints one "<id> PASS|FAIL" line per check of the runner.
# Usage: pwsh -NoProfile -File x16_part_a.ps1 -Autotest <folder holding run_extractor_version_guard.ps1 / run_resolver_version_guard.ps1>
param([string]$Autotest)
$ErrorActionPreference = 'Stop'

function Get-NormBlock([string]$Guard) {
  $g = [IO.File]::ReadAllText((Join-Path $Autotest $Guard))
  $m = [regex]::Match($g, '(?s)# >>> PascalCodeOnly.*?# <<< PascalCodeOnly')
  if ($m.Success) { $m.Value } else { '' }
}
function Say([string]$Id, [bool]$Ok) { Write-Output ('{0} {1}' -f $Id, $(if ($Ok) { 'PASS' } else { 'FAIL' })) }

$blkE = Get-NormBlock 'run_extractor_version_guard.ps1'
Say 'A0e' ($blkE.Length -gt 0)
if ($blkE.Length -gt 0) {
  . ([scriptblock]::Create($blkE))
  $n = { param($s) ConvertTo-PascalCodeOnly $s }
  Say 'A1' ((& $n "a := 1; // note`r`nb := 2;") -eq (& $n "a := 1;`r`nb := 2;"))
  Say 'A2' ((& $n "a{x}b") -eq 'a b')
  Say 'A3' ((& $n "a (* x`r`n y *) b") -eq 'a b')
  Say 'A4' ((& $n "/// <summary>x</summary>`r`nprocedure P;") -eq 'procedure P;')
  Say 'A5' ((& $n "{`$IFDEF X}a{`$ENDIF}") -ne (& $n "{`$IFDEF Y}a{`$ENDIF}"))
  Say 'A6' ((& $n "(*`$I foo.inc*)") -eq "(*`$I foo.inc*)")
  Say 'A7' ((& $n "s := '// not a comment';") -eq "s := '// not a comment';")
  Say 'A8' ((& $n "s := '{x}';") -ne (& $n "s := '{y}';"))
  Say 'A9' ((& $n "s := 'it''s'; // c") -eq "s := 'it''s';")
  Say 'A10' ((& $n "a  :=`t1;") -eq (& $n "a := 1;"))
  Say 'A11' ((& $n "a := 1;") -ne (& $n "a := 2;"))
  Say 'A12' ((& $n "s:= '''`r`nabc // x`r`n''';") -ne (& $n "s:= '''`r`nabc // y`r`n''';"))
  Say 'A13' ((& $n "s:= '''`r`nabc { x }`r`n''';") -ne (& $n "s:= '''`r`nabc { y }`r`n''';"))
  Say 'A14' ((& $n "q:= '''';  // c") -eq (& $n "q:= '''';"))
  # A0r (the resolver guard is native since 2.2): this extractor reducer on a corpus, input + output as base64, for the twin to compare with the native reducer.
  $samples = @("a := 1; // note`r`nb := 2;", "a{x}b", "a (* x`r`n y *) b", "/// <summary>x</summary>`r`nprocedure P;", "{`$IFDEF X}a{`$ENDIF}", "(*`$I foo.inc*)", "s := '// not a comment';", "s := 'it''s'; // c", "a  :=`t1;", "s:= '''`r`nabc // x`r`n''';", "s:= '''`r`nabc { x }`r`n''';", "q:= '''';  // c")
  $b64 = { param($s) [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes([string]$s)) }
  for ($i = 0; $i -lt $samples.Count; $i++) { Write-Output ('S{0} {1} {2}' -f $i, (& $b64 $samples[$i]), (& $b64 (& $n $samples[$i]))) }
}
