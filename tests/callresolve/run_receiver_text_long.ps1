<#
  run_receiver_text_long.ps1 -- 1.61 EXT item 10: a receiver longer than the old
  512-char receiver_text cap is RECORDED, never stored as '' (which every reader
  takes for "no receiver").

  THE DEFECT. The parser (T-11 RECEIVER_TEXT_MAX = 512) stored '' for a longer
  receiver. refs.receiver_text '' means "bare name" to MissingUses, InitSections,
  the call resolver's BareReadSite and a dozen more readers, so
      N := S
        .Replace(..) x12
        .MLen;
  bound the paren-less member read `.MLen` to the unrelated unit routine
  uRlG.MLen (BareReadSite fell back to the one-line scan, which reads '' on a
  line that starts with '.'), and `S.Replace(..)x12[1]` got no index-access ref.

  THE FIX. The cap is 4096 chars; a receiver past it is recorded as the sentinel
  '(?)' -- a receiver no reader can type, never ''.

  WHAT THIS GUARD PINS (uRl.P; uRlG declares MCall / MLen)
    R1 12-link chain `.MCall('chain')`: receiver_text is the whole normalised chain
    R2 12-link chain paren-less `.MLen`: receiver_text recorded, NOT bound to uRlG.MLen
    R3 12-link chain `[1]`: an index-access ref with the chain as receiver
    R4 80-link chain `.MLen` (past the 4096 cap): receiver_text '(?)', not uRlG.MLen
    R5 12-link chain whose LAST line is `.Replace('x', 'y').MCall('tail')`: the whole chain, never
       the last line's `.Replace('x','y')` (1.59 persisted the resolver's one-line scan over the '' fact)
    PC1 bare `N := MLen;` -> uRlG.MLen (positive control)
    PC2 short chain: receiver_text "S.Replace('a','b')" byte-exact (fact path unchanged)
    R6 typed 62-line chain N.Next .Self2.Next x60 .Self2.Foo (PROBE fx2\Long2.pas:68): receiver is the
       whole 672-char chain AND Foo binds uRlN.TNode.Foo (1.59: receiver '.Self2', unbound)
  RED on 1.59.0-alpha: R1, R2, R3, R4, R5, R6.

  Usage: pwsh -File tests\callresolve\run_receiver_text_long.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param([string]$Exe = '')
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\third_party\dll-win64\drag-lint.exe" }
$scratch = Join-Path C:\TEMP "draglint_receiver_text_long_$PID"
try {
$ErrorActionPreference = 'Stop'
$script:fail = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $tag = if ($Ok) { 'PASS' } else { 'FAIL' }
  Write-Host ("[{0}] {1}{2}" -f $tag, $Name, $(if ($Detail) { "  ($Detail)" } else { '' }))
  if (-not $Ok) { $script:fail = $true }
}

$exePath = (Resolve-Path $Exe).Path
$fixDir  = (Resolve-Path (Join-Path $PSScriptRoot 'fixtures\rcvlong')).Path
if (Test-Path $scratch) { [System.IO.Directory]::Delete($scratch, $true) }
New-Item -ItemType Directory -Path $scratch | Out-Null
Copy-Item (Join-Path $fixDir '*.pas') $scratch
$db = Join-Path $scratch 'rcvlong.sqlite'

# sql --json rows are POSITIONAL arrays: map them onto columns[].name.
function Sql([string]$Query) {
  $raw = (& { $ErrorActionPreference = 'Continue'; & $exePath sql --db $db --json --limit 1000 --query $Query 2>$null }) -join "`n"
  $b = $raw.IndexOf('{')
  if ($b -lt 0) { throw "sql returned no JSON for: $Query" }
  $o = $raw.Substring($b) | ConvertFrom-Json | ForEach-Object { $_ }
  $names = @($o.columns | ForEach-Object { $_.name })
  $out = @()
  foreach ($r in @($o.rows)) {
    $h = @{}
    for ($i = 0; $i -lt $names.Count; $i++) { $h[$names[$i]] = $r[$i] }
    $out += $h
  }
  return ,@($out)
}

$lines = [System.IO.File]::ReadAllLines((Join-Path $scratch 'uRl.pas'))
# The Nth (1-based) line that, trimmed, equals Needle.
function LineOf([string]$Needle, [int]$Nth = 1) {
  $seen = 0
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i].Trim() -eq $Needle) { $seen++; if ($seen -eq $Nth) { return $i + 1 } }
  }
  return -1
}

Push-Location C:\TEMP
try { & { $ErrorActionPreference = 'Continue'; & $exePath index $scratch --db $db *> $null } } finally { Pop-Location }
Check 'index exits 0' ($LASTEXITCODE -eq 0)

# The one ref NAME of KIND on LINE: receiver, ref target, edge target.
function RefAt([int]$Line, [string]$Name, [string]$Kind) {
  $r = Sql ("SELECT ifnull(r.receiver_text, '') AS rcv, ifnull(s.qualified_name, '') AS q, " +
            "ifnull(e.qualified_name, '') AS eq FROM refs r " +
            "LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN call_edges ce ON ce.ref_id = r.id " +
            "LEFT JOIN symbols e ON e.id = ce.target_symbol_id " +
            "WHERE r.start_line = $Line AND r.name_text = '$Name' AND r.kind = '$Kind'")
  if ($r.Count -ne 1) { return @{ rcv = "<$($r.Count) refs>"; q = ''; eq = '' } }
  return $r[0]
}

$chainHead = "S.Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@','abcdefghijkl')"
$chain12   = 'S' + ((1..12 | ForEach-Object { ".Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@','abcdefghijkl')" }) -join '')

$r1 = LineOf ".MCall('chain');"; $r2 = LineOf '.MLen;' 1; $r3 = LineOf '[1];'; $r4 = LineOf '.MLen;' 2
$r5 = LineOf ".Replace('x', 'y').MCall('tail');"; $p1 = LineOf 'N := MLen;';       $p2 = LineOf ".MCall('short');"
Check 'fixture statements located' (@($r1, $r2, $r3, $r4, $r5, $p1, $p2) -notcontains -1)
Check 'the 12-link chain is longer than the old 512 cap' ($chain12.Length -gt 512) "len=$($chain12.Length)"

$v = RefAt $r1 'MCall' 'call'
Check 'R1 12-link .MCall: receiver_text is the whole chain' ($v.rcv -ceq $chain12) "len=$($v.rcv.Length)"
Check 'R1 12-link .MCall: not bound to uRlG.MCall' (-not ($v.q + $v.eq).Contains('uRlG.')) "$($v.q)|$($v.eq)"
$v = RefAt $r2 'MLen' 'member-access'
Check 'R2 12-link .MLen: receiver_text recorded' ($v.rcv -ceq $chain12) "len=$($v.rcv.Length)"
Check 'R2 12-link .MLen: not bound to uRlG.MLen' (-not ($v.q + $v.eq).Contains('uRlG.')) "$($v.q)|$($v.eq)"
$v = RefAt $r3 '[]' 'index-access'
Check 'R3 12-link [1]: index-access ref carries the chain' ($v.rcv -ceq $chain12) "rcv=$($v.rcv.Substring(0, [Math]::Min(40, $v.rcv.Length)))"
$v = RefAt $r4 'MLen' 'member-access'
Check 'R4 80-link .MLen past the cap: receiver_text is the (?) sentinel' ($v.rcv -ceq '(?)') "rcv=$($v.rcv.Substring(0, [Math]::Min(40, $v.rcv.Length)))"
Check 'R4 80-link .MLen: not bound to uRlG.MLen' (-not ($v.q + $v.eq).Contains('uRlG.')) "$($v.q)|$($v.eq)"
$v = RefAt $r5 'MCall' 'call'
Check 'R5 chain ending in .Replace(..).MCall: receiver_text is the whole chain' ($v.rcv -ceq ($chain12 + ".Replace('x','y')")) "len=$($v.rcv.Length) rcv=$($v.rcv.Substring(0, [Math]::Min(40, $v.rcv.Length)))"
$r6 = LineOf '.Self2.Foo;'
$chainN = 'N.Next' + ((1..60 | ForEach-Object { '.Self2.Next' }) -join '') + '.Self2'
$v = RefAt $r6 'Foo' 'call'
Check 'R6 typed long chain: receiver_text is the whole chain' ($v.rcv -ceq $chainN) "len=$($v.rcv.Length)"
Check 'R6 typed long chain: Foo binds uRlN.TNode.Foo (ref + edge)' (($v.q -eq 'uRlN.TNode.Foo') -and ($v.eq -eq 'uRlN.TNode.Foo')) "$($v.q)|$($v.eq)"
$v = RefAt $p1 'MLen' 'read'
Check 'PC1 bare N := MLen -> uRlG.MLen' (($v.q -eq 'uRlG.MLen') -and ($v.rcv -eq '')) "$($v.q)|$($v.eq)|rcv=$($v.rcv)"
$v = RefAt $p2 'MCall' 'call'
Check "PC2 short chain receiver_text is S.Replace('a','b')" ($v.rcv -ceq "S.Replace('a','b')") "rcv=$($v.rcv)"
Check 'PC2 short chain head check' ($chain12.StartsWith($chainHead))

# R7 (REVFIX-161, REV-161 EmitForInEnumeratorRefs): ONE cap for the three implied for-in refs. An iterable of 4090
# chars fits the 4096 cap, but <iterable>.GetEnumerator() does not: GetEnumerator kept the real text while MoveNext /
# Current read '(?)', so the three refs of one site disagreed on the receiver. Now all three are the sentinel.
$db7 = Join-Path $scratch 'forin7.sqlite'
$dir7 = Join-Path $scratch 'forin7'
New-Item -ItemType Directory -Path $dir7 | Out-Null
$iter7 = "F('" + ('a' * 4085) + "')"
[System.IO.File]::WriteAllText((Join-Path $dir7 'uFi7.pas'), ("unit uFi7;`r`ninterface`r`nfunction F(const pS: string): TArray<string>;`r`n" +
  "procedure Run;`r`nimplementation`r`nfunction F(const pS: string): TArray<string>;`r`nbegin`r`n  Result := [pS];`r`nend;`r`n" +
  "procedure Run;`r`nvar`r`n  S: string;`r`nbegin`r`n  for S in $iter7 do`r`n    ;`r`nend;`r`nend.`r`n"), [System.Text.Encoding]::ASCII)
Push-Location C:\TEMP
try { & { $ErrorActionPreference = 'Continue'; & $exePath index $dir7 --db $db7 *> $null } } finally { Pop-Location }
$db = $db7
$v7 = Sql ("SELECT r.name_text AS n, ifnull(r.receiver_text, '') AS rcv FROM refs r WHERE r.name_text IN ('GetEnumerator', 'MoveNext', 'Current') ORDER BY r.name_text")
Check 'R7 the iterable fits the cap, <iterable>.GetEnumerator() does not' (($iter7.Length -le 4096) -and (($iter7 + '.GetEnumerator()').Length -gt 4096)) "len=$($iter7.Length)"
Check 'R7 three implied for-in refs found' ($v7.Count -eq 3) "n=$($v7.Count)"
Check 'R7 one cap: GetEnumerator, MoveNext and Current all carry the (?) sentinel' (@($v7 | Where-Object { $_.rcv -cne '(?)' }).Count -eq 0) (($v7 | ForEach-Object { "$($_.n)=$($_.rcv.Length)" }) -join ' ')
if ($script:fail) { Write-Host 'FAIL'; exit 1 } else { Write-Host 'PASS'; exit 0 }
} finally {
  if (Test-Path -LiteralPath $scratch) { try { [System.IO.Directory]::Delete($scratch, $true) } catch {} }
}
