# run_v167_RCG5.ps1 -- v167 lane RC-G5 (PLAN-RULES-167 P2.5): taint-format-string (CWE-134),
# taint-open-redirect (CWE-601), taint-regex-injection (CWE-1333) over the BUILT-IN rules\taint-*.json rows.
# Fixture tests\fixtures\v167\rcg5\Taint167\ (stub VCL / RTL / WebBroker / Indy / RegularExpressions types).
# Asserts: positives by rule + marker line (direct, CreateFmt, interprocedural helper, FmtStr arg 1, AppendFormat,
# TRegEx static IsMatch / Replace pattern slot, TRegEx.Create, TPerlRegEx.RegEx write, SendRedirect, Location writes,
# Indy Redirect); negatives (literal format with tainted ARGS, ParamStr trusted for these rules, StrToInt sanitizer,
# tainted regex INPUT, TRegEx.Escape sanitizer, instance R.Replace replacement, constant URL, constant Content);
# overlap (taint-html-output silent on the redirect lines and vice versa; the literal-only near rules silent on
# every BAD line); severity warning + CWE text; --rule narrows; positive control: the three ids disabled -> 0.
# Usage: pwsh -File tests\autotest\run_v167_RCG5.ps1 [-Exe <drag-lint.exe>]   (rules\ must sit beside the exe)
# positive-control: taint-format-string
# positive-control: taint-open-redirect
# positive-control: taint-regex-injection
param([string]$Exe = '')
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if ($Exe -eq '') { $Exe = Join-Path $repo 'third_party\dll-win64\drag-lint.exe' }
$exePath = (Resolve-Path $Exe).Path
$fx  = Join-Path $repo 'tests\fixtures\v167\rcg5\Taint167'
$src = Join-Path $fx 'uTaint167.pas'
$tmp = Join-Path $env:TEMP "rcg5_$PID"
[void][IO.Directory]::CreateDirectory($tmp)
$db  = Join-Path $tmp 'fx.sqlite'
$ids = @('taint-format-string', 'taint-open-redirect', 'taint-regex-injection')
$fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { Write-Host "PASS  $Name" } else { Write-Host "FAIL  $Name  $Detail"; $script:fail++ }
}
function LineOf([string]$Marker) {
  $i = 0
  foreach ($l in [IO.File]::ReadAllLines($src)) { $i++; if ($l.Contains("{ $Marker }")) { return $i } }
  throw "marker not found: $Marker"
}
function Lint([string[]]$CliArgs) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $exePath @CliArgs 2>$null }
  $txt = ($raw -join "`n"); $b = $txt.IndexOf('[')
  $all = @(); if ($b -ge 0) { try { $all = @(($txt.Substring($b) | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ }) } catch { $all = @() } }
  return ,@($all)
}
function At($L, [string]$Rule, [int]$Line) { return ,@($L | Where-Object { $_.rule -eq $Rule -and $_.start_line -eq $Line }) }
Push-Location $env:TEMP
try {
  & { $ErrorActionPreference = 'Continue'; & $exePath index $fx --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
  $common = @('lint-all', '--db', $db, '--json', '--quiet')
  $all = @((Lint ($common + @('--enable', ($ids -join ',')))) | Where-Object { $_.rule -like 'taint-*' })
  $all | ForEach-Object { Write-Host ("  {0} {1} [{2}] {3}" -f $_.rule, $_.start_line, $_.severity, $_.message) }
  $pos = @(
    @('taint-format-string',   'fmt-direct-bad',               'CWE-134'),
    @('taint-format-string',   'fmt-createfmt-bad',            'CWE-134'),
    @('taint-format-string',   'fmt-helper-sink',              'CWE-134'),
    @('taint-format-string',   'fmt-fmtstr-bad',               'CWE-134'),
    @('taint-format-string',   'fmt-builder-bad',              'CWE-134'),
    @('taint-regex-injection', 'regex-ismatch-bad',            'CWE-1333'),
    @('taint-regex-injection', 'regex-create-bad',             'CWE-1333'),
    @('taint-regex-injection', 'regex-replace-static-bad',     'CWE-1333'),
    @('taint-regex-injection', 'regex-perl-bad',               'CWE-1333'),
    @('taint-open-redirect',   'redirect-send-bad',            'CWE-601'),
    @('taint-open-redirect',   'redirect-location-bad',        'CWE-601'),
    @('taint-open-redirect',   'redirect-indy-bad',            'CWE-601'),
    @('taint-open-redirect',   'redirect-indy-location-bad',   'CWE-601')
  )
  $badLines = @()
  foreach ($p in $pos) {
    $ln = LineOf $p[1]; $badLines += $ln
    $h = At $all $p[0] $ln
    Check "positive $($p[1]) ($($p[0]) line $ln)" ($h.Count -eq 1) "got $($h.Count)"
    if ($h.Count -eq 1) {
      Check "severity warning $($p[1])" ($h[0].severity -eq 'warning') "got $($h[0].severity)"
      Check "message names $($p[2]) $($p[1])" ($h[0].message.Contains($p[2])) "got $($h[0].message)"
    }
  }
  foreach ($n in 'fmt-literal-good', 'fmt-paramstr-near', 'fmt-sanitized-near', 'fmt-append-near', 'regex-input-good',
                 'regex-escaped-near', 'regex-instance-replace-near', 'redirect-const-near', 'content-const-near') {
    $ln = LineOf $n
    Check "negative $n (line $ln)" (@($all | Where-Object { $_.start_line -eq $ln }).Count -eq 0) 'a taint finding fired'
  }
  $html = LineOf 'content-tainted-html'
  Check 'overlap: taint-html-output owns the tainted Content write' ((At $all 'taint-html-output' $html).Count -eq 1)
  Check 'overlap: taint-open-redirect silent on the Content write' ((At $all 'taint-open-redirect' $html).Count -eq 0)
  foreach ($m in 'redirect-send-bad', 'redirect-location-bad', 'redirect-indy-bad', 'redirect-indy-location-bad') {
    Check "overlap: taint-html-output silent on $m" ((At $all 'taint-html-output' (LineOf $m)).Count -eq 0)
  }
  foreach ($g in 'redirect-indy-param-gap', 'redirect-web-param-gap') {
    # EXT168 (extraction): a parameter-rooted member chain emits no `ref` rows -> silent today. Informational only;
    # when the extractor emits them, promote these two lines to positives (and the count below to 15).
    $gh = At $all 'taint-open-redirect' (LineOf $g)
    Write-Host ("NOTE  {0}: {1} finding(s) (EXT168 gap; 0 expected until the extractor emits param-rooted ref rows)" -f $g, $gh.Count)
  }
  $new = @($all | Where-Object { ($ids -contains $_.rule) -and ($_.start_line -ne (LineOf 'redirect-indy-param-gap')) -and ($_.start_line -ne (LineOf 'redirect-web-param-gap')) })
  Check 'exactly the thirteen positives of the three ids' ($new.Count -eq 13) "got $($new.Count)"
  # step-0 / K1: the literal-only near rules stay silent on every BAD line (a near rule that fired on every BAD line
  # would make the new id a variant -> DROPPED)
  $near = @('format-argument-count', 'format-specifier-type-mismatch', 'format-string-not-formatted', 'sql-injection-format',
            'invalid-regex-literal', 'regex-redos-literal', 'exception-text-in-response')
  $nf = Lint ($common + @('--enable', ($near -join ',')))
  $nearHits = @($nf | Where-Object { ($near -contains $_.rule) -and ($badLines -contains $_.start_line) })
  $nearHits | ForEach-Object { Write-Host ("  near {0} {1} {2}" -f $_.rule, $_.start_line, $_.message) }
  Check 'step-0: no near rule fires on a BAD line' ($nearHits.Count -eq 0) "got $($nearHits.Count)"
  Check 'step-0 positive control: format-argument-count fires on its literal line' ((At $nf 'format-argument-count' (LineOf 'near-control-argcount')).Count -eq 1)
  Check 'near-control line: no taint finding' (@($all | Where-Object { $_.start_line -eq (LineOf 'near-control-argcount') }).Count -eq 0)
  $ctl = @((Lint ($common + @('--disable', ($ids -join ',')))) | Where-Object { $ids -contains $_.rule })
  Check 'positive control: the three ids disabled -> 0 findings' ($ctl.Count -eq 0) "got $($ctl.Count)"
  $rl = (& { $ErrorActionPreference = 'Continue'; & $exePath rules --json 2>$null }) -join "`n"
  if ($rl -match '"taint-format-string"') {
    # INT has written the RuleCatalog rows (lane catalog-rows.txt): --rule accepts the ids, and they ship OFF (K2)
    foreach ($id in $ids) {
      Check "rule listed: $id" ($rl -match ('"' + $id + '"'))
      $one = @((Lint ($common + @('--rule', $id, '--enable', $id))) | Where-Object { $_.rule -like 'taint-*' })
      Check "--rule $id narrows to $id" (($one.Count -gt 0) -and (@($one | Where-Object { $_.rule -ne $id }).Count -eq 0)) "got $(($one | ForEach-Object rule) -join ',')"
    }
    $def = @((Lint $common) | Where-Object { $ids -contains $_.rule })
    Check 'default run: the three ids are OFF' ($def.Count -eq 0) "got $($def.Count)"
  } else {
    Write-Host 'NOTE  RuleCatalog rows not written yet (INT applies RuleCatalog-INT.patch): --rule and default-OFF checks skipped'
  }
} finally { Pop-Location; try { [IO.Directory]::Delete($tmp, $true) } catch { } }
Write-Host ("v167 RC-G5: {0} failure(s)" -f $fail)
exit $fail
