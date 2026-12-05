#Requires -Version 7.3
<#
  run_v166_ORMT2E.ps1 -- 1.66 ORMT2-E (ORM redo T3 for update-orm): a numbered region WITHOUT a hash (every legacy
  TableTools / pre-1.55 unit) whose body holds a line no generator form writes is hand code -- update-orm keeps it and
  lists 'REFUSED region <id>, hand code in a region without a hash' (owner rule 1.55, ORM-REDO-REQUIREMENTS item 3).
  Old generator output is no hand code: the OrmLegacyForm forms (identifier case, pX parameters, end tail comments,
  autodoc lines, legacy data-service field names, Inject spellings) plus the named TableTools line forms are accepted.
    E0  fixture: gen-orm + gen-dataservice ORDERS, region hashes stripped (= a legacy unit)
    E1  positive control: a hand line in unhashed region 3 -> REFUSED ... hand code in a region without a hash; --apply
        keeps the line and the marker stays unhashed
    E2  an unhashed region that equals the generator under the legacy forms is regenerated (no REFUSED, hash written)
    E3  the TableTools spellings of regions 2 / 4 / 6 / 10 / 11 / 3 are no hand code (no REFUSED)
    E4  --overwrite-edited 3 overwrites the hand-code region (the hand line is gone, the marker gets a hash)
    E5  a hand line in a HASHED region is still the hash rule's 'hand-edited' line (not the new one)
    E6  negative control: a string literal changed in an unhashed region is hand code (REFUSED)
  Run: pwsh -File tests\autotest\run_v166_ORMT2E.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param([string]$Exe = '')
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Continue'
$script:pass = 0
$script:fail = 0
function Check($n, $ok, $d = '') {
  if ($ok) { $script:pass++; Write-Host "[PASS] $n" -ForegroundColor Green } else { $script:fail++; Write-Host "[FAIL] $n $d" -ForegroundColor Red }
}
Write-Host '== v166 ORMT2-E: update-orm keeps hand code in unhashed regions, not legacy generator output ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-v166-ormt2e-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
$ansi = [Text.Encoding]::GetEncoding(1252)
function Run([string[]]$a) {
  $o = & { $ErrorActionPreference = 'Continue'; '' | & $Exe @a 2>&1 | ForEach-Object { "$_" } }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = (($o | ForEach-Object { "$_" }) -join "`n") }
}
function ReadText($f) { [IO.File]::ReadAllText($f, $ansi) }
function WriteText($f, $t) { [IO.File]::WriteAllText($f, $t, $ansi) }
# every ' hash=<16 hex>' of a DB-RAD start marker removed: the unit as a pre-1.55 generator left it
function Unhash($t) { [regex]::Replace($t, "(\{\`$REGION 'DB-RAD [^' ]+) hash=[0-9a-f]{16}'\}", '$1''}') }
function BodyOf($t, $id) { $m = [regex]::Match($t, "(?s)\{\`$REGION 'DB-RAD $id(?: hash=[0-9a-f]{16})?'\}(.*?)\{\`$ENDREGION 'DB-RAD $id'\}"); $m.Groups[1].Value }
function Marker($t, $id) { $m = [regex]::Match($t, "\{\`$REGION 'DB-RAD $id(?: hash=[0-9a-f]{16})?'\}"); $m.Value }
function SetBody($t, $id, $body) {
  [regex]::Replace($t, "(?s)(\{\`$REGION 'DB-RAD $id(?: hash=[0-9a-f]{16})?'\})(.*?)(\{\`$ENDREGION 'DB-RAD $id'\})", { param($m) $m.Groups[1].Value + $body + $m.Groups[3].Value })
}
try {  # a repository with one table ORDERS (ID key, NAME), made through the product's own text format
  $empty = Join-Path $work 'r.empty.dlrepo'
  $bk = Join-Path $work 'r.txt'
  $null = Run @('repo', 'init', '--repo', $empty)
  $null = Run @('repo', 'backup', '--repo', $empty, '--output', $bk)
  function FieldRows($name, $pk, $as, $var, $size) {
    @("[DL_FIELDS_INFO ORDERS|$name]", "DISPLAY_LABEL=$name", 'VISIBLE=true', 'TRIGGERED=false', 'DISPLAY_WIDTH=10',
      "FIELD_AS_TYPE=$as", "VAR_TYPE=$var", 'BG_COLOR=false', 'FG_COLOR=false', 'DEFAULTVAL=', "FIELD_SIZE=$size", 'STRING_SIZE=0',
      'NULL_FLAG=0', 'UNIQUE_FLAG=false', 'FIELD_KIND=1', "PRIMARY_KEY=$pk", 'CUSTOM_TYPE=false', 'ISCALCULATED=false',
      'ISLOOKUP=false', 'ISENUM=false', '')
  }
  $fields = (FieldRows 'ID' 'true' 'AsLargeInt' 'Int64' 8) + (FieldRows 'NAME' 'false' 'AsString' 'string' 40)
  $out = foreach ($l in [IO.File]::ReadAllLines($bk)) {
    if ($l -match '^#end DL_FIELDS_INFO 0$') { $fields; '#end DL_FIELDS_INFO 2' }
    elseif ($l -match '^#end DL_META (\d+)$') { '[DL_META schema_read_at_utc]', 'META_VALUE=2026-11-23T00:00:00Z', '', "#end DL_META $([int]$Matches[1] + 1)" }
    else { $l }
  }
  $txt = ($out -join "`n") + "`n"
  $m = [regex]::Match($txt, '(?s)(\[DL_META schema_version\].*?\n\n)(\[DL_META schema_read_at_utc\].*?\n\n)')
  if ($m.Success) { $txt = $txt.Replace($m.Value, $m.Groups[2].Value + $m.Groups[1].Value) }
  [IO.File]::WriteAllText($bk, $txt)
  $rp = Join-Path $work 'r.dlrepo'
  $r = Run @('repo', 'restore', '--repo', $rp, '--in', $bk)
  if ($r.Code -ne 0) { throw "restore failed: $($r.Out)" }
  $fresh = Join-Path $work 'fresh'
  [IO.Directory]::CreateDirectory($fresh) | Out-Null
  $r1 = Run @('repo', 'gen-orm', '--repo', $rp, '--code-dir', $fresh, '--table', 'ORDERS', '--apply', '--no-backup')
  $uf = Join-Path $fresh 'uORDERS.PAS'
  $gen = ReadText $uf
  $legacy = Unhash $gen
  Check 'E0 fixture: gen-orm wrote uORDERS.PAS; the legacy copy has no hash on any DB-RAD marker' (($r1.Code -eq 0) -and
    $gen.Contains("'DB-RAD 3 hash=") -and -not $legacy.Contains(' hash=') -and $legacy.Contains("{`$REGION 'DB-RAD 3'}")) $r1.Out

  function CaseOf($name, $text) {
    $d = Join-Path $work $name
    [IO.Directory]::CreateDirectory($d) | Out-Null
    foreach ($n in 'iORDERS.PAS', 'uORDERS.PAS') { [IO.File]::Copy((Join-Path $fresh $n), (Join-Path $d $n)) }
    WriteText (Join-Path $d 'uORDERS.PAS') $text
    return $d
  }
  function Upd($d, [string[]]$more) { Run (@('repo', 'update-orm', '--repo', $rp, '--code-dir', $d, '--table', 'ORDERS', '--no-backup') + $more) }
  $hand = "    fNAME := 'hand default';  // set by hand`r`n"

  # E1 positive control: a hand line in an unhashed region
  $b3 = BodyOf $legacy '3'
  $d = CaseOf 'e1' (SetBody $legacy '3' ($b3 + $hand))
  $r = Upd $d @()
  Check 'E1a dry run: REFUSED region 3, hand code in a region without a hash, the hand line named' (($r.Code -eq 0) -and
    ($r.Out -match "uORDERS\.PAS: REFUSED region 3, hand code in a region without a hash \(1 line\(s\) no generator form writes, the first: fNAME := 'hand default';")) $r.Out
  $r = Upd $d @('--apply')
  $t = ReadText (Join-Path $d 'uORDERS.PAS')
  Check 'E1b --apply (exit 1: a refused apply, as for a hand-edited region) keeps the hand line, region 3 stays unhashed' (($r.Code -eq 1) -and $t.Contains("'hand default'") -and
    ((Marker $t '3') -eq "{`$REGION 'DB-RAD 3'}")) "code=$($r.Code) hand=$($t.Contains("'hand default'")) marker=$(Marker $t '3')"

  # E2 legacy forms only: case, tail comment
  $b4 = BodyOf $legacy '4'
  $e2 = SetBody $legacy '4' ($b4.Replace('Self.fNAME', 'self.fname').Replace('LSource.ID ', 'lsource.id '))
  $d = CaseOf 'e2' $e2
  $r = Upd $d @('--apply')
  $t = ReadText (Join-Path $d 'uORDERS.PAS')
  Check 'E2 legacy forms only (identifier case): regenerated, no REFUSED, hash written' (($e2 -cne $legacy) -and ($r.Code -eq 0) -and
    ($r.Out -notmatch 'REFUSED') -and ((Marker $t '4') -match ' hash=[0-9a-f]{16}')) $r.Out

  # E3 the TableTools spellings
  $tt = SetBody $legacy '4' "`r`n      fID  := ID;`r`n      fNAME:= NAME;`r`n      "
  $tt = SetBody $tt '6' "`r`n      ID  := fID;`r`n      NAME:= fNAME;`r`n      "
  $tt = SetBody $tt '10' "`r`n  result:= result and AStream.WriteB(fID  );`r`n  result:= result and AStream.WriteB(fNAME);`r`n  "
  $tt = SetBody $tt '11' "`r`n  result:= result and AStream.read(fID  );`r`n  result:= result and AStream.read(fNAME);`r`n  "
  $tt = SetBody $tt '3' "`r`n  fID:= 0;`r`n  "
  $doc = "`r`n      {`$REGION 'Documentation'}`r`n      /// <summary>`r`n      /// Summary here`r`n      /// </summary>`r`n      /// <remarks>`r`n      /// Remarks here`r`n      /// </remarks>`r`n      {`$ENDREGION}`r`n"
  $tt = SetBody $tt '2' ($doc + "      property ID : Int64 read GetID write SetID;" + $doc + "      property NAME : string read GetNAME write SetNAME;`r`n      ")
  $d = CaseOf 'e3' $tt
  $r = Upd $d @()
  Check 'E3 TableTools spellings of regions 2 / 3 / 4 / 6 / 10 / 11: no REFUSED' (($r.Code -eq 0) -and ($r.Out -notmatch 'REFUSED') -and
    ($r.Out -match 'region 4: ')) $r.Out

  # E4 --overwrite-edited
  $d = CaseOf 'e4' (SetBody $legacy '3' ($b3 + $hand))
  $r = Upd $d @('--apply', '--overwrite-edited', '3')
  $t = ReadText (Join-Path $d 'uORDERS.PAS')
  Check 'E4 --overwrite-edited 3 overwrites the hand-code region' (($r.Code -eq 0) -and -not $t.Contains("'hand default'") -and
    ((Marker $t '3') -match ' hash=[0-9a-f]{16}') -and ($r.Out -notmatch 'REFUSED region 3')) $r.Out

  # E5 a hashed region keeps the hash rule's line
  $d = CaseOf 'e5' (SetBody $gen '3' ((BodyOf $gen '3') + $hand))
  $r = Upd $d @()
  Check 'E5 a hand line in a hashed region: the hash rule''s hand-edited line' (($r.Code -eq 0) -and
    ($r.Out -match 'REFUSED region 3, hand-edited \(its body does not match the hash') -and ($r.Out -notmatch 'without a hash')) $r.Out

  # E6 negative control: a changed string literal
  $d = CaseOf 'e6' (SetBody $legacy '3' ($b3.Replace("fNAME                     := '';", "fNAME                     := 'x';")))
  $r = Upd $d @()
  Check 'E6 a changed string literal in an unhashed region is hand code' ((BodyOf (ReadText (Join-Path $d 'uORDERS.PAS')) '3').Contains("'x'") -and
    ($r.Out -match 'REFUSED region 3, hand code in a region without a hash')) $r.Out
}
catch { Check 'runner' $false "$_" }
finally { try { [IO.Directory]::Delete($work, $true) } catch { } }
Write-Host ("== v166 ORMT2-E: {0} passed, {1} failed ==" -f $script:pass, $script:fail)
if ($script:fail -gt 0) { exit 1 } else { exit 0 }
