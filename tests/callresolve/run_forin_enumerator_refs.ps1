<#
  run_forin_enumerator_refs.ps1 -- 1.61 EXT item 11 (option B): `for X in L do` calls
  L.GetEnumerator, then MoveNext and Current on the enumerator, and no source text names
  any of the three.

  THE DEFECT (1.59). The parser emitted only `write X` and `read L` for a for-in, so an
  enumerator class used ONLY by for-in read as dead: find-deadcode listed
  TFiBagEnum.MoveNext, TFiBagEnum.Current and TFiBag.GetEnumerator, find-callers found no
  caller, and rename of GetEnumerator rewrote the declaration and left every loop broken.

  THE FIX. The parser emits `call GetEnumerator` (receiver = the iterable), `call MoveNext`
  and `member-access Current` (receiver = <iterable>.GetEnumerator()), all spanned on the
  iterable -- that span is the for-in marker (IsForInImplicitSite). The resolver binds a
  class enumerator like any call; over an array / string / set the three bind to the
  intrinsic System.@intrinsic.ForIn.* (external_kind 'intrinsic') and count as neither
  unresolved nor ambiguous; a class with no GetEnumerator stays unresolved. Rename refuses a
  bound for-in site (for-in-site).

  WHAT THIS GUARD PINS (fixture fixtures\forin)
    F1 uFiUse `for X in B` (TFiBag): the three refs bind TFiBag.GetEnumerator,
       TFiBagEnum.MoveNext, TFiBagEnum.Current, each with a call edge
    F2 find-deadcode lists none of MoveNext / Current / GetEnumerator
       PC2: it still lists uFiNone.TFiPlain.Unused (the scan runs)
    F3 uFiIntr: 4 loops (TArray<Integer>, array of Integer, string, set alias) -> 12 refs
       bound to the matching intrinsic; 0 unbound call / member-access refs; 0 ambiguous-calls rows
       PC3: DRAGLINT_FORIN_INTRINSIC_OFF=1 -> 12 unbound refs (+3 per loop), 8 ambiguous-calls rows
    F4 uFiNone `for X in P` (TFiPlain, no GetEnumerator): 3 refs, unbound, no external target
    F5 rename uFiBag.TFiBag.GetEnumerator refuses [for-in-site] at uFiUse.pas:11:12
       PC5: rename uFiNone.TFiPlain.Unused has no for-in-site refusal
  RED on 1.59.0-alpha: F1, F2, F3 (no refs), F4, F5.

  Usage: pwsh -File tests\callresolve\run_forin_enumerator_refs.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param([string]$Exe = '')
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\third_party\dll-win64\drag-lint.exe" }
$scratch = Join-Path C:\TEMP "draglint_forin_enum_$PID"
try {
$ErrorActionPreference = 'Stop'
$script:fail = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $tag = if ($Ok) { 'PASS' } else { 'FAIL' }
  Write-Host ("[{0}] {1}{2}" -f $tag, $Name, $(if ($Detail) { "  ($Detail)" } else { '' }))
  if (-not $Ok) { $script:fail = $true }
}

$exePath = (Resolve-Path $Exe).Path
$fixDir  = (Resolve-Path (Join-Path $PSScriptRoot 'fixtures\forin')).Path
if (Test-Path $scratch) { [System.IO.Directory]::Delete($scratch, $true) }
$main = Join-Path $scratch 'main'
$ctl  = Join-Path $scratch 'ctl'
foreach ($d in @($main, $ctl)) {
  New-Item -ItemType Directory -Path $d -Force | Out-Null
  Copy-Item (Join-Path $fixDir '*') $d
}
$dbMain = Join-Path $main 'forin.sqlite'
$dbCtl  = Join-Path $ctl 'forin.sqlite'

# sql --json rows are POSITIONAL arrays: map them onto columns[].name.
function Sql([string]$Db, [string]$Query) {
  $raw = (& { $ErrorActionPreference = 'Continue'; & $exePath sql --db $Db --json --limit 1000 --query $Query 2>$null }) -join "`n"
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

Push-Location C:\TEMP
try {
  & { $ErrorActionPreference = 'Continue'; & $exePath index $main --db $dbMain *> $null }
  Check 'index exits 0' ($LASTEXITCODE -eq 0)
  $env:DRAGLINT_FORIN_INTRINSIC_OFF = '1'
  try { & { $ErrorActionPreference = 'Continue'; & $exePath index $ctl --db $dbCtl *> $null } }
  finally { Remove-Item Env:\DRAGLINT_FORIN_INTRINSIC_OFF }
  Check 'index (intrinsic off) exits 0' ($LASTEXITCODE -eq 0)
} finally { Pop-Location }

$forinNames = "('GetEnumerator','MoveNext','Current')"
function ForInRefs([string]$Db, [string]$Unit) {
  return Sql $Db ("SELECT r.name_text AS n, r.kind AS k, ifnull(r.receiver_text,'') AS rcv, " +
    "ifnull(s.qualified_name,'') AS q, ifnull(r.external_target,'') AS ext, ifnull(r.external_kind,'') AS ek, " +
    "(SELECT count(*) FROM call_edges ce WHERE ce.ref_id = r.id) AS edges " +
    "FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id " +
    "WHERE r.name_text IN $forinNames AND f.path LIKE '%\$Unit' ORDER BY r.start_line, r.name_text")
}

# F1 -- the class enumerator binds.
$use = ForInRefs $dbMain 'uFiUse.pas'
$bag = @($use | Where-Object { $_.rcv -eq 'B' -or $_.rcv -eq 'B.GetEnumerator()' })
$want = @{ GetEnumerator = 'uFiBag.TFiBag.GetEnumerator'; MoveNext = 'uFiBag.TFiBagEnum.MoveNext'; Current = 'uFiBag.TFiBagEnum.Current' }
Check 'F1 three refs on `for X in B`' ($bag.Count -eq 3) "got $($bag.Count)"
foreach ($n in $want.Keys) {
  $r = @($bag | Where-Object { $_.n -eq $n })
  Check "F1 $n -> $($want[$n]) with an edge" (($r.Count -eq 1) -and ($r[0].q -eq $want[$n]) -and ([int]$r[0].edges -ge 1)) `
    $(if ($r.Count) { "q='$($r[0].q)' edges=$($r[0].edges)" } else { 'no ref' })
}

# F2 -- find-deadcode.
$dead = (& { $ErrorActionPreference = 'Continue'; Push-Location C:\TEMP; & $exePath find-deadcode --db $dbMain 2>&1; Pop-Location }) -join "`n"
foreach ($q in @('uFiBag.TFiBagEnum.MoveNext', 'uFiBag.TFiBagEnum.Current', 'uFiBag.TFiBag.GetEnumerator')) {
  Check "F2 find-deadcode does not list $q" (-not $dead.Contains("$q  ["))
}
Check 'PC2 find-deadcode lists uFiNone.TFiPlain.Unused' ($dead.Contains('uFiNone.TFiPlain.Unused  ['))

# F3 -- array / string / set -> intrinsic, excluded from the counts.
$intr = ForInRefs $dbMain 'uFiIntr.pas'
$target = @{ GetEnumerator = 'System.@intrinsic.ForIn.GetEnumerator'; MoveNext = 'System.@intrinsic.ForIn.MoveNext'; Current = 'System.@intrinsic.ForIn.Current' }
$okIntr = @($intr | Where-Object { $_.ek -eq 'intrinsic' -and $_.ext -eq $target[$_.n] -and $_.q -eq '' })
Check 'F3 12 for-in refs over array/string/set bind the intrinsic' (($intr.Count -eq 12) -and ($okIntr.Count -eq 12)) "refs=$($intr.Count) intrinsic=$($okIntr.Count)"
function UnboundIn([string]$Db, [string]$Unit) {
  $r = Sql $Db ("SELECT count(*) AS c FROM refs r JOIN files f ON f.id = r.file_id " +
    "WHERE f.path LIKE '%\$Unit' AND r.name_text IN $forinNames AND r.kind IN ('call','member-access') AND r.symbol_id IS NULL " +
    "AND ifnull(r.external_target,'') = '' AND NOT EXISTS (SELECT 1 FROM call_edges ce WHERE ce.ref_id = r.id)")
  return [int]$r[0].c
}
function AmbiguousIn([string]$Db, [string]$Unit) {
  $out = (& { $ErrorActionPreference = 'Continue'; Push-Location C:\TEMP; & $exePath ambiguous-calls --db $Db 2>&1; Pop-Location })
  return @($out | Where-Object { "$_" -match [regex]::Escape("($Unit)") }).Count
}
$u = UnboundIn $dbMain 'uFiIntr.pas'
$a = AmbiguousIn $dbMain 'uFiIntr.pas'
Check 'F3 uFiIntr: 0 unbound for-in refs' ($u -eq 0) "got $u"
Check 'F3 uFiIntr: 0 ambiguous-calls rows' ($a -eq 0) "got $a"
$uc = UnboundIn $dbCtl 'uFiIntr.pas'
$ac = AmbiguousIn $dbCtl 'uFiIntr.pas'
Check 'PC3 intrinsic off: uFiIntr 12 unbound refs (+3 per loop)' ($uc -eq 12) "got $uc"
Check 'PC3 intrinsic off: uFiIntr 8 ambiguous-calls rows (+2 calls per loop)' ($ac -eq 8) "got $ac"

# F4 -- a class with no GetEnumerator stays unresolved.
$none = ForInRefs $dbMain 'uFiNone.pas'
$unb = @($none | Where-Object { $_.q -eq '' -and $_.ext -eq '' -and [int]$_.edges -eq 0 })
Check 'F4 `for X in P` (no GetEnumerator): 3 refs, all unbound' (($none.Count -eq 3) -and ($unb.Count -eq 3)) "refs=$($none.Count) unbound=$($unb.Count)"

# F5 -- rename refusal. --library-db none adds a no-library refusal to both; only for-in-site is asserted.
function RenameOut([string]$QName, [string]$To) {
  return (& { $ErrorActionPreference = 'Continue'; Push-Location C:\TEMP
    & $exePath rename --kind symbol --name $QName --to $To --apply --no-compile --library-db none --db $dbMain 2>&1; Pop-Location }) -join "`n"
}
$r5 = RenameOut 'uFiBag.TFiBag.GetEnumerator' 'GetEnum'
Check 'F5 rename GetEnumerator refused [for-in-site] at uFiUse.pas:11:12' ($r5 -match 'uFiUse\.pas:11:12: refused \[for-in-site\]')
$bagText = [System.IO.File]::ReadAllText((Join-Path $main 'uFiBag.pas'))
Check 'F5 nothing written' ($bagText.Contains('function GetEnumerator: TFiBagEnum;'))
$r5c = RenameOut 'uFiNone.TFiPlain.Unused' 'Unused2'
Check 'PC5 rename TFiPlain.Unused: no for-in-site refusal' (($r5c -notmatch 'for-in-site') -and ($r5c -match 'refused \[no-library\]'))

} finally {
  if (Test-Path $scratch) { try { [System.IO.Directory]::Delete($scratch, $true) } catch { } }
}
if ($script:fail) { Write-Host 'RESULT: FAIL'; exit 1 }
Write-Host 'RESULT: PASS'
exit 0
