<#
  run_v165_GAPS_c14_sealed.ps1 -- 1.65 EXT165-GAPS: pins the two extractor facts the 1.66 readers
  R5 need, on the shapes those readers meet. Both facts already ship (no extractor change in 1.65):
    C14 variant-record-punning -> symbol_extras.variant_part / variant_tag / variant_path
         (1.56 EXT-A1, 1.63 FOLD-VREC; contract in run_v163_VREC_variant_path.ps1). Two fields of
         one record overlap iff their variant_path first differs at two NUMBER steps.
    is-never-true (sealed)     -> symbols.directives = 'sealed' on a class declaration.

  Indexes tests\fixtures\v165-c14-sealed (uC14Sealed.pas) into a scratch DB; checks via `sql --json`:
    V1  multi-name fields share a branch (TMulti.A, .B = 1); a multi-label branch is ONE branch (C = 2)
    V2  advanced record: fixed field before the part has no row (FId); tag Kind variant_tag 1, path NULL
    V3  record nested in a class (TOuter.TInner), generic record (TGen), packed record with a fixed
        head (TPacked.Head no row), anonymous record of a global var (GVar: GI, GS; matched by leaf
        name -- the owner naming of anonymous var records is not pinned here)
    S1  sealed on: TLeaf, TLeafNoParent, TOuter.TNestedLeaf, TGenLeaf
    S2  negative twin: TBase, TAbs (abstract), TPlainKid, TOuter carry no 'sealed'
  Positive control: -Fixture <a copy with 'sealed' removed and the case parts flattened> -- the
  V and S1 checks FAIL.

  Run from a NEUTRAL CWD (C:\TEMP), pwsh 7.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$Fixture = '', [switch]$KeepScratch)

$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'run_v165_GAPS_c14_sealed: needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
if ($Exe -eq '') {
  $Exe = Join-Path $repo 'src\cli\Win64\Debug\drag-lint.exe'
  if (-not (Test-Path $Exe)) { $Exe = Join-Path $repo 'third_party\dll-win64\drag-lint.exe' }
}
if (-not (Test-Path $Exe)) { Write-Host "run_v165_GAPS_c14_sealed: no engine at $Exe" -ForegroundColor Red; exit 2 }
$fxSrc = if ($Fixture -ne '') { $Fixture } else { Join-Path $repo 'tests\fixtures\v165-c14-sealed' }
$work  = Join-Path $env:TEMP ('dl-v165-c14s-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force $work | Out-Null

$script:fail = 0
$script:pass = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:pass++; Write-Host "  PASS  $Name  $Detail" -ForegroundColor Green }
  else     { $script:fail++; Write-Host "  FAIL  $Name  $Detail" -ForegroundColor Red }
}

# One SELECT -> array of PSCustomObject (rows are POSITIONAL arrays, mapped onto columns[].name).
function Lane-Sql([string]$Db, [string]$Query) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe sql --query $Query --db $Db --json 2>$null }
  if ($LASTEXITCODE -ne 0 -or -not $raw) { return }
  try { $j = ($raw -join "`n") | ConvertFrom-Json | ForEach-Object { $_ } } catch { return }
  $cols = @($j.columns | ForEach-Object { if ($_ -is [string]) { $_ } else { $_.name } })
  $out = New-Object System.Collections.Generic.List[object]
  foreach ($row in @($j.rows)) {
    $o = [ordered]@{}
    for ($i = 0; $i -lt $cols.Count; $i++) { $o[$cols[$i]] = $row[$i] }
    $out.Add([pscustomobject]$o)
  }
  return $out.ToArray()
}

try {
  $fx = Join-Path $work 'fx'
  Copy-Item -Recurse $fxSrc $fx
  $db = Join-Path $work 'c14s.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $fx --db $db *> (Join-Path $work 'index.log') }
  Check 'index exit 0' ($LASTEXITCODE -eq 0)

  $syms = @(Lane-Sql $db ("SELECT s.qualified_name AS qn, s.kind AS kind, s.directives AS dir, x.symbol_id AS xid, " +
    "x.variant_part AS vpart, x.variant_tag AS vtag, x.variant_path AS vpath FROM symbols s " +
    "LEFT JOIN symbol_extras x ON x.symbol_id = s.id WHERE s.kind IN ('field', 'class')"))
  Check 'rows read' ($syms.Count -gt 0) "n=$($syms.Count)"
  function One([string]$Qn) { $r = @($syms | Where-Object { $_.qn -eq $Qn }); if ($r.Count -eq 1) { return $r[0] } return $null }
  function Leaf([string]$Name) { $r = @($syms | Where-Object { $_.kind -eq 'field' -and $_.qn -like "*.$Name" }); if ($r.Count -eq 1) { return $r[0] } return $null }
  function Field([string]$Label, $Row, $Part, $Tag, $Path) {
    if ($null -eq $Row) { Check $Label $false 'no symbol'; return }
    if ($null -eq $Part) { Check $Label ($null -eq $Row.xid) "xid=$($Row.xid)"; return }
    Check $Label (($Row.vpart -eq $Part) -and ($Row.vtag -eq $Tag) -and ("$($Row.vpath)" -eq "$Path")) `
      "got part=$($Row.vpart) tag=$($Row.vtag) path='$($Row.vpath)'"
  }

  Write-Host 'V1 multi-name fields, multi-label branch'
  Field 'V1 TMulti.A part 1 path 1' (One 'uC14Sealed.TMulti.A') 1 0 '1'
  Field 'V1 TMulti.B part 1 path 1' (One 'uC14Sealed.TMulti.B') 1 0 '1'
  Field 'V1 TMulti.C part 2 path 2' (One 'uC14Sealed.TMulti.C') 2 0 '2'
  Write-Host 'V2 advanced record'
  Field 'V2 TAdv.FId no row'        (One 'uC14Sealed.TAdv.FId') $null $null $null
  Field 'V2 TAdv.Kind tag, path ""' (One 'uC14Sealed.TAdv.Kind') 0 1 ''
  Field 'V2 TAdv.I part 1'          (One 'uC14Sealed.TAdv.I') 1 0 '1'
  Field 'V2 TAdv.S part 2'          (One 'uC14Sealed.TAdv.S') 2 0 '2'
  Write-Host 'V3 nested / generic / packed / anonymous var record'
  Field 'V3 TOuter.TInner.P part 1' (One 'uC14Sealed.TOuter.TInner.P') 1 0 '1'
  Field 'V3 TOuter.TInner.N part 2' (One 'uC14Sealed.TOuter.TInner.N') 2 0 '2'
  Field 'V3 TGen.V part 1'          (One 'uC14Sealed.TGen.V') 1 0 '1'
  Field 'V3 TGen.Raw part 2'        (One 'uC14Sealed.TGen.Raw') 2 0 '2'
  Field 'V3 TPacked.Head no row'    (One 'uC14Sealed.TPacked.Head') $null $null $null
  Field 'V3 TPacked.Lo part 1'      (One 'uC14Sealed.TPacked.Lo') 1 0 '1'
  Field 'V3 TPacked.Hi part 1'      (One 'uC14Sealed.TPacked.Hi') 1 0 '1'
  Field 'V3 TPacked.Whole part 2'   (One 'uC14Sealed.TPacked.Whole') 2 0 '2'
  Field 'V3 GVar GI part 1'         (Leaf 'GI') 1 0 '1'
  Field 'V3 GVar GS part 2'         (Leaf 'GS') 2 0 '2'

  Write-Host 'S1 sealed'
  foreach ($q in 'TLeaf', 'TLeafNoParent', 'TOuter.TNestedLeaf', 'TGenLeaf') {
    $c = One "uC14Sealed.$q"
    Check "S1 $q sealed" (($null -ne $c) -and ("$($c.dir)" -match '(^|\s|,)sealed($|\s|,)')) "dir='$($c.dir)'"
  }
  Write-Host 'S2 negative twin'
  foreach ($q in 'TBase', 'TAbs', 'TPlainKid', 'TOuter') {
    $c = One "uC14Sealed.$q"
    Check "S2 $q not sealed" (($null -ne $c) -and ("$($c.dir)" -notmatch 'sealed')) "dir='$($c.dir)'"
  }
}
finally {
  if (-not $KeepScratch) { try { [IO.Directory]::Delete($work, $true) } catch { } }
  else { Write-Host "scratch kept: $work" }
}

Write-Host "run_v165_GAPS_c14_sealed: $($script:pass) pass, $($script:fail) fail"
if ($script:fail -gt 0) { exit 1 }
exit 0