<#
  run_v167_EXT_PARAMCHAIN.ps1 -- 1.67 EXT-PARAMCHAIN: a member chain rooted at a routine PARAMETER
  stores one data_flows 'ref' source row per member read (INBOX-param-chain-member-reads).

  Before: TCollector.EvalDot gave a member of ANY slot (local or parameter) only the slot's own
  value, so `ARequestInfo.Params.Values['x']` stored the 'param' row and a 'dsfield' row but no
  'ref' row for Params / Values. A catalogued source read through a handler parameter (Indy
  OnCommandGet, WebBroker action) was invisible to every taint rule; the same chain rooted at a
  FIELD was found. refs + member_accesses rows for the members already existed; the walker
  reaches them only through a data_flows 'ref' row at the member's position.

  Fixture: tests\autotest\fixtures\v167-PARAMCHAIN (stub WebBroker / Indy types, no library DB).
  Lines are found by marker text.

    c1  pc-param-arg: ref rows Params + Values at the member positions, besides param 0 + dsfield
    c2  every new ref row lands on a refs row with a member_accesses row (mode read) -- what the
        taint walker resolves
    c3  pc-param-write (a write destination), c4 pc-constparam-arg, c5 pc-varparam-arg: same rows
    c6  the param source itself is unchanged (param, index 0, name ARequestInfo)
    c7  POSITIVE CONTROL pc-field-arg: exactly field FReq + ref Params + ref Values + dsfield next
    c8  POSITIVE CONTROL pc-local-arg: a LOCAL-rooted chain is unchanged -- field FReq (via local)
        + dsfield next, no ref row
    c9  taint-html-output fires on pc-web-param-html (WebBroker QueryFields through a parameter)
    c10 taint-html-output fires on pc-indy-param-html (Indy Params through a parameter)
    c11 INSTRUMENT: taint-html-output fires on pc-web-field-html (the field-rooted twin)
    c12 NEGATIVE: pc-param-nonsource-html (a parameter chain that is no catalogued source) is silent

  Every index run passes --db; no real project DB is touched. Run from a NEUTRAL CWD, pwsh 7.
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory)][string]$Exe,
  [string]$WorkDir = "$env:TEMP\draglint_v167_paramchain_$PID",
  [switch]$Quiet
)
$ErrorActionPreference = 'Stop'
$script:fail = 0
$script:pass = 0
function Check([bool]$ok, [string]$what) {
  if ($ok) { $script:pass++; if (-not $Quiet) { Write-Host "PASS  $what" } }
  else     { $script:fail++; Write-Host "FAIL  $what" -ForegroundColor Red }
}
function Invoke-Dl([string[]]$DlArgs) {
  return (& { $ErrorActionPreference = 'Continue'; & $script:exePath @DlArgs --quiet 2>$null | ForEach-Object { "$_" } }) -join "`n"
}
function Get-Rows([string]$Db, [string]$Query) {
  $j = (Invoke-Dl @('sql', '--query', $Query, '--db', $Db, '--json')) | ConvertFrom-Json | ForEach-Object { $_ }
  return ,@($j.rows)   # positional arrays: row[0], row[1], ...
}

$script:exePath = (Resolve-Path $Exe).Path
$fx = Join-Path $PSScriptRoot 'fixtures\v167-PARAMCHAIN'
Push-Location $env:TEMP
try {
  if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
  New-Item -ItemType Directory -Force $WorkDir | Out-Null
  Copy-Item (Join-Path $fx '*') $WorkDir -Force
  $db  = Join-Path $WorkDir 'pc.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $script:exePath index $WorkDir --db $db --library-db none *> $null }

  $src = [IO.File]::ReadAllLines((Join-Path $WorkDir 'uParamChain.pas'))
  function LineOf([string]$Marker) {
    for ($i = 0; $i -lt $src.Length; $i++) { if ($src[$i].Contains("{ $Marker }")) { return $i + 1 } }
    throw "marker $Marker not in the fixture"
  }
  function ColOf([int]$Line, [string]$Needle) { return $src[$Line - 1].IndexOf($Needle) + 1 }

  $q = 'select d.dst_line, d.src_kind, d.src_index, d.src_line, d.src_col, d.src_name, d.via_local ' +
       'from data_flows d where d.val_class = '''''
  $fr = Get-Rows $db $q
  $flows = @($fr | ForEach-Object {
    [pscustomobject]@{ DstLine = [int]$_[0]; Kind = [string]$_[1]; Index = [int]$_[2]; Line = [int]$_[3]
                       Col = [int]$_[4]; Name = [string]$_[5]; Via = [int]$_[6] } })
  function SrcSet([int]$DstLine) {
    return (@($flows | Where-Object { $_.DstLine -eq $DstLine } | ForEach-Object { '{0}:{1}:{2}' -f $_.Kind, $_.Name, $_.Via } |
              Sort-Object -Unique) -join ' ')
  }
  function RefRow([int]$DstLine, [string]$Name) {
    return ,@($flows | Where-Object { $_.DstLine -eq $DstLine -and $_.Kind -eq 'ref' -and $_.Name -ceq $Name })
  }
  function ParamChainRows([string]$Marker, [string]$Root, [string]$Tag) {
    $ln = LineOf $Marker
    foreach ($m in 'Params', 'Values') {
      $r = RefRow $ln $m
      $want = ColOf $ln "$Root.Params.Values"
      $want = if ($m -eq 'Params') { $want + $Root.Length + 1 } else { $want + $Root.Length + 8 }
      Check (($r.Count -eq 1) -and ($r[0].Line -eq $ln) -and ($r[0].Col -eq $want)) `
        "$Tag $Marker`: one 'ref $m' row at $ln`:$want (got $($r.Count): $(($r | ForEach-Object { '{0}:{1}' -f $_.Line, $_.Col }) -join ','))"
    }
    return $ln
  }

  # c1 / c3-c5 -- the parameter-rooted chains
  $l1 = ParamChainRows 'pc-param-arg' 'ARequestInfo' 'c1'
  $null = ParamChainRows 'pc-param-write' 'ARequestInfo' 'c3'
  $null = ParamChainRows 'pc-constparam-arg' 'ARequestInfo' 'c4'
  $null = ParamChainRows 'pc-varparam-arg' 'ARequestInfo' 'c5'

  # c2 -- every 'ref' row of the four param chains joins refs + member_accesses (mode read)
  $lines = @('pc-param-arg', 'pc-param-write', 'pc-constparam-arg', 'pc-varparam-arg' | ForEach-Object { LineOf $_ })
  $jq = 'select d.src_line, d.src_col, d.src_name, (select count(*) from refs r join member_accesses ma on ma.ref_id = r.id ' +
        'where r.file_id = d.file_id and r.start_line = d.src_line and r.start_col = d.src_col and ma.mode = ''read'') ' +
        'from data_flows d where d.src_kind = ''ref'' and d.val_class = '''' and d.dst_line in (' + ($lines -join ',') + ')'
  $j = Get-Rows $db $jq
  $unjoined = @($j | Where-Object { [int]$_[3] -lt 1 })
  Check (($j.Count -eq 8) -and ($unjoined.Count -eq 0)) "c2 the 8 param-chain ref rows each land on a refs row with a member_accesses read (rows $($j.Count), unjoined $($unjoined.Count))"

  # c6 -- the param source is still there, unchanged
  $p = @($flows | Where-Object { $_.DstLine -eq $l1 -and $_.Kind -eq 'param' })
  Check (($p.Count -eq 1) -and ($p[0].Index -eq 0) -and ($p[0].Name -ceq 'ARequestInfo')) "c6 pc-param-arg keeps its param source (index 0, ARequestInfo)"

  # c7 / c8 -- positive controls: field- and local-rooted chains unchanged
  $f = SrcSet (LineOf 'pc-field-arg')
  Check ($f -ceq 'dsfield:next:0 field:FReq:0 ref:Params:0 ref:Values:0') "c7 control pc-field-arg rows unchanged (got '$f')"
  $l = SrcSet (LineOf 'pc-local-arg')
  Check ($l -ceq 'dsfield:next:0 field:FReq:1') "c8 control pc-local-arg rows unchanged, no ref row (got '$l')"

  # c9-c12 -- end to end: the existing taint-html-output rule over the stored rows
  $raw = Invoke-Dl @('lint-all', '--db', $db, '--library-db', 'none', '--enable', 'taint-html-output', '--rule', 'taint-html-output', '--json')
  $b = $raw.IndexOf('['); $hits = @()
  if ($b -ge 0) { try { $hits = @(($raw.Substring($b) | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ }) } catch { $hits = @() } }
  function HitsAt([string]$Marker) { $ln = LineOf $Marker; return ,@($hits | Where-Object { $_.rule -eq 'taint-html-output' -and [int]$_.start_line -eq $ln }) }
  $h = HitsAt 'pc-web-param-html'
  Check (($h.Count -eq 1) -and ($h[0].message -match 'TWebRequest\.QueryFields')) "c9 taint-html-output fires on pc-web-param-html from TWebRequest.QueryFields ($($h.Count))"
  $h = HitsAt 'pc-indy-param-html'
  Check (($h.Count -eq 1) -and ($h[0].message -match 'TIdHTTPRequestInfo\.Params')) "c10 taint-html-output fires on pc-indy-param-html from TIdHTTPRequestInfo.Params ($($h.Count))"
  $h = HitsAt 'pc-web-field-html'
  Check ($h.Count -eq 1) "c11 instrument: taint-html-output fires on the field-rooted pc-web-field-html ($($h.Count))"
  $h = HitsAt 'pc-param-nonsource-html'
  Check ($h.Count -eq 0) "c12 negative: pc-param-nonsource-html is silent ($($h.Count))"
}
finally {
  Pop-Location
  if (Test-Path $WorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { } }
}
Write-Host ("v167 EXT-PARAMCHAIN: {0} passed, {1} failed" -f $script:pass, $script:fail)
exit $(if ($script:fail -gt 0) { 1 } else { 0 })