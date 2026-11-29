<#
  run_chain_continued_bind.ps1 -- v159 RESOLVE: a member call whose receiver chain
  starts on an EARLIER line never binds as a bare call.

  THE DEFECT. The parser stores refs.receiver_text only up to 512 chars (T-11
  RECEIVER_TEXT_MAX); a longer receiver is ''. The resolver then falls back to the
  one-line scan (ExtractReceiverExpr), which cannot leave the line: for
      T := S
        .Replace(..) x12
        .MCall('chain');
  it read '' too, and the ladder bound `.MCall` as a BARE call -- to the unrelated
  unit routine uCcG.MCall (refs.symbol_id + a certain call edge).

  THE FIX. TCallResolver.ResolveOne declines a call with no receiver from the parse
  nor the line whose first non-blank character to the left (across line breaks,
  a previous line's `//` comment cut) is a single '.'.

  WHAT THIS GUARD PINS (uCcP.P; uCcG declares MCall / MOne, TBox declares MCall)
    C1 chain continued, `.MCall('chain')`          -> not uCcG.MCall
    C2 chain continued, paren-less `.MOne;`        -> not uCcG.MOne
    C3 dot at the END of the line above, `MCall('dotabove')` -> not uCcG.MCall
    PC1 bare `MCall('bare')`                        -> uCcG.MCall (positive control)
    PC2 after a `// ...x.` comment line             -> uCcG.MCall (comment dot is no member dot)
    PC3 `with B do MCall('with')`                   -> uCcP.TBox.MCall
    PC4 short chain on the next line (receiver_text stored) -> not uCcG.MCall (fact path unchanged)
    PC5 after { don't } // ...x. (apostrophe inside a brace comment) -> uCcG.MCall (REV-159 N1)
  RED on 1.58.0-alpha: C1, C2, C3 bind to uCcG.

  Usage: pwsh -File tests\callresolve\run_chain_continued_bind.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param([string]$Exe = '')
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\third_party\dll-win64\drag-lint.exe" }
$scratch = Join-Path C:\TEMP "draglint_chain_continued_bind_$PID"
try {
$ErrorActionPreference = 'Stop'
$script:fail = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $tag = if ($Ok) { 'PASS' } else { 'FAIL' }
  Write-Host ("[{0}] {1}{2}" -f $tag, $Name, $(if ($Detail) { "  ($Detail)" } else { '' }))
  if (-not $Ok) { $script:fail = $true }
}

$exePath = (Resolve-Path $Exe).Path
$fixDir  = (Resolve-Path (Join-Path $PSScriptRoot 'fixtures\chaincont')).Path
if (Test-Path $scratch) { [System.IO.Directory]::Delete($scratch, $true) }
New-Item -ItemType Directory -Path $scratch | Out-Null
Copy-Item (Join-Path $fixDir '*.pas') $scratch
$db = Join-Path $scratch 'chaincont.sqlite'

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

$lines = [System.IO.File]::ReadAllLines((Join-Path $scratch 'uCcP.pas'))
function LineOf([string]$Needle) {
  for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i].Contains($Needle)) { return $i + 1 } }
  return -1
}

Push-Location C:\TEMP
try { & { $ErrorActionPreference = 'Continue'; & $exePath index $scratch --db $db *> $null } } finally { Pop-Location }
Check 'index exits 0' ($LASTEXITCODE -eq 0)

# Target of the CALL ref NAME on LINE: '<n refs>' unless exactly one, '' when unbound.
function CallTarget([int]$Line, [string]$Name) {
  $r = Sql ("SELECT ifnull(s.qualified_name, '') AS q, ifnull(e.qualified_name, '') AS eq FROM refs r " +
            "LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN call_edges ce ON ce.ref_id = r.id " +
            "LEFT JOIN symbols e ON e.id = ce.target_symbol_id " +
            "WHERE r.kind = 'call' AND r.start_line = $Line AND r.name_text = '$Name'")
  if ($r.Count -ne 1) { return "<$($r.Count) refs>" }
  return "$($r[0].q)|$($r[0].eq)"
}

$c1 = LineOf ".MCall('chain')";  $c2 = LineOf '.MOne;';     $c3 = LineOf "MCall('dotabove')"
$p1 = LineOf "MCall('bare')";    $p2 = LineOf "MCall('aftercomment')"
$p3 = LineOf "MCall('with')";    $p4 = LineOf ".MCall('short')"; $p5 = LineOf "MCall('afterbrace')"
Check 'fixture statements located' (@($c1,$c2,$c3,$p1,$p2,$p3,$p4,$p5) -notcontains -1)

$v = CallTarget $c1 'MCall'; Check 'C1 continued chain .MCall stays unbound (not uCcG.MCall)' ($v -eq '|') $v
$v = CallTarget $c2 'MOne';  Check 'C2 continued chain paren-less .MOne stays unbound (not uCcG.MOne)' ($v -eq '|') $v
$v = CallTarget $c3 'MCall'; Check 'C3 dot at the end of the line above: unbound' ($v -eq '|') $v
$v = CallTarget $p1 'MCall'; Check 'PC1 bare MCall -> uCcG.MCall (ref + edge)' ($v -eq 'uCcG.MCall|uCcG.MCall') $v
$v = CallTarget $p2 'MCall'; Check 'PC2 after a comment ending in a period -> uCcG.MCall' ($v -eq 'uCcG.MCall|uCcG.MCall') $v
$v = CallTarget $p3 'MCall'; Check 'PC3 with B do MCall -> uCcP.TBox.MCall' ($v -eq 'uCcP.TBox.MCall|uCcP.TBox.MCall') $v
$v = CallTarget $p4 'MCall'; Check 'PC4 short continued chain (receiver_text stored) is not uCcG.MCall' (-not $v.Contains('uCcG.')) $v
$v = CallTarget $p5 'MCall'; Check 'PC5 after an apostrophe in a brace comment before // ...x. -> uCcG.MCall' ($v -eq 'uCcG.MCall|uCcG.MCall') $v
$n = Sql "SELECT COUNT(*) AS n FROM refs WHERE kind = 'call' AND name_text = 'MCall' AND start_line = $p4 AND receiver_text <> ''"
Check 'PC4 the short chain carries its parse-time receiver_text' ([int]$n[0].n -eq 1) "n=$($n[0].n)"

if ($script:fail) { Write-Host 'FAIL'; exit 1 } else { Write-Host 'PASS'; exit 0 }
} finally {
  if (Test-Path -LiteralPath $scratch) { try { [System.IO.Directory]::Delete($scratch, $true) } catch {} }
}