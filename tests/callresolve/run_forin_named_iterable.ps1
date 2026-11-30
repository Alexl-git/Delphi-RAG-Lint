<#
  run_forin_named_iterable.ps1 -- 1.61 EXTFIX (E6 c): a for-in whose iterable is literally named
  Current, MoveNext or GetEnumerator.

  THE DEFECT (1.61 EXT item 11). The parser spans the three implied for-in refs (call GetEnumerator,
  call MoveNext, member-access Current) on the ITERABLE, and IsForInImplicitSite took a ref as implied
  only when the text at its column is NOT the member's name. `for X in Current do` puts the word
  Current there, so the implied member-access Current read as an explicit use: over an array it stayed
  unbound (no intrinsic), and rename of the enumerator's Current planned no for-in-site refusal.

  THE FIX. IsForInImplicitSite(Name, ReceiverText, Line, Col): when the text at the column is the name,
  the receiver decides -- the parser gives an implied ref the iterable (GetEnumerator) or the iterable +
  '.GetEnumerator()' (MoveNext / Current) -- and a word after a '.' is never implied. Every caller passes
  the ref's receiver_text (CallResolver x2, PurityStage, Refactor.Rename, Refactor.RenameProof).

  WHAT THIS GUARD PINS (fixture fixtures\forin-named)
    E1 uFnArr: 3 loops over arrays named Current / MoveNext / GetEnumerator -> 9 implied refs, all bound
       to the matching System.@intrinsic.ForIn.* target
    E2 uFnColl `for I in Current do` (Current: TFnColl): the 3 implied refs bind TFnColl.GetEnumerator,
       TFnEnum.MoveNext, TFnEnum.Current (positive control: already true before the fix)
    E3 rename uFnColl.TFnEnum.Current refuses [for-in-site] at uFnColl.pas:27:12
    NC1 rename uFnColl.TFnHost.Current (the FIELD the loop reads) has no for-in-site refusal
    NC2 the explicit E.Current at uFnColl.pas:30:29 is still a planned edit of that rename
    F1 that rename plans 27:12 as an edit, no [conflicting-binding] refusal (EXT-PIN)
  RED before the fix: E1 (6 of 9), E3; F1 before EXT-PIN.

  Usage: pwsh -File tests\callresolve\run_forin_named_iterable.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param([string]$Exe = '')
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\third_party\dll-win64\drag-lint.exe" }
$scratch = Join-Path C:\TEMP "draglint_forin_named_$PID"
try {
$ErrorActionPreference = 'Stop'
$script:fail = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $tag = if ($Ok) { 'PASS' } else { 'FAIL' }
  Write-Host ("[{0}] {1}{2}" -f $tag, $Name, $(if ($Detail) { "  ($Detail)" } else { '' }))
  if (-not $Ok) { $script:fail = $true }
}

$exePath = (Resolve-Path $Exe).Path
$fixDir  = (Resolve-Path (Join-Path $PSScriptRoot 'fixtures\forin-named')).Path
if (Test-Path $scratch) { [System.IO.Directory]::Delete($scratch, $true) }
New-Item -ItemType Directory -Path $scratch -Force | Out-Null
Copy-Item (Join-Path $fixDir '*') $scratch
$db = Join-Path $scratch 'forin-named.sqlite'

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
function ImpliedRefs([string]$Leaf) {
  return Sql ("select r.name_text n, r.start_line l, coalesce(s.qualified_name,'') q, coalesce(r.external_target,'') ext " +
    "from refs r join files f on f.id = r.file_id left join symbols s on s.id = r.symbol_id " +
    "where f.path like '%\$Leaf' and r.kind in ('call','member-access') " +
    "and r.receiver_text is not null and r.start_col = 12 order by r.start_line, r.name_text")
}
function RenameOut([string]$QName, [string]$To) {
  return (& { $ErrorActionPreference = 'Continue'; Push-Location C:\TEMP
    & $exePath rename --kind symbol --name $QName --to $To --no-compile --library-db none --db $db 2>&1; Pop-Location }) -join "`n"
}

Push-Location C:\TEMP
try {
  & { $ErrorActionPreference = 'Continue'; & $exePath index $scratch --db $db *> $null }
  Check 'index exits 0' ($LASTEXITCODE -eq 0)
} finally { Pop-Location }

# E1 -- arrays named like the members: all nine implied refs bind the intrinsic.
$target = @{ GetEnumerator = 'System.@intrinsic.ForIn.GetEnumerator'; MoveNext = 'System.@intrinsic.ForIn.MoveNext'; Current = 'System.@intrinsic.ForIn.Current' }
$arr = ImpliedRefs 'uFnArr.pas'
$ok1 = @($arr | Where-Object { $_.ext -eq $target[$_.n] -and $_.q -eq '' })
Check 'E1 9 implied refs over arrays named Current / MoveNext / GetEnumerator bind the intrinsic' (($arr.Count -eq 9) -and ($ok1.Count -eq 9)) "refs=$($arr.Count) intrinsic=$($ok1.Count)"

# E2 -- positive control: a class enumerator over a field named Current binds as any for-in.
$coll = ImpliedRefs 'uFnColl.pas'
$want = @{ GetEnumerator = 'uFnColl.TFnColl.GetEnumerator'; MoveNext = 'uFnColl.TFnEnum.MoveNext'; Current = 'uFnColl.TFnEnum.Current' }
$ok2 = @($coll | Where-Object { [int]$_.l -eq 27 -and $_.q -eq $want[$_.n] })
Check 'E2 `for I in Current` (TFnColl): the 3 implied refs bind the enumerator members' (($coll.Count -eq 3) -and ($ok2.Count -eq 3)) "refs=$($coll.Count) bound=$($ok2.Count)"

# E3 / NC2 -- rename the enumerator's Current.
$r3 = RenameOut 'uFnColl.TFnEnum.Current' 'Cur'
Check 'E3 rename TFnEnum.Current refused [for-in-site] at uFnColl.pas:27:12' ($r3 -match 'uFnColl\.pas:27:12: refused \[for-in-site\]')
Check 'NC2 the explicit E.Current at 30:29 is still a planned edit' ($r3 -match 'L30:C29\s+Current -> Cur')

# NC1 -- rename the FIELD the loop reads: its own read is not an implied site.
$r4 = RenameOut 'uFnColl.TFnHost.Current' 'Coll'
Check 'NC1 rename the field TFnHost.Current: no for-in-site refusal' (($r4 -notmatch 'for-in-site') -and ($r4 -match 'L16:C5\s+Current -> Coll'))
# F1 (EXT-PIN, EXTFIX follow-up) -- the implied Current row on the loop's token binds the
# enumerator's Current; it is no use of the field, so the token is the field's edit, not a
# [conflicting-binding] refusal (RenameProof.ClassifyOldToken skips implied for-in rows).
Check 'F1 rename the field TFnHost.Current: 27:12 is an edit, not a refusal' (($r4 -notmatch 'uFnColl\.pas:27:12: refused') -and ($r4 -match 'L27:C12\s+Current -> Coll'))

} finally {
  if (Test-Path $scratch) { try { [System.IO.Directory]::Delete($scratch, $true) } catch { } }
}
if ($script:fail) { Write-Host 'RESULT: FAIL'; exit 1 }
Write-Host 'RESULT: PASS'
exit 0