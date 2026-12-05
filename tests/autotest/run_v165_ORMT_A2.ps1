#Requires -Version 7.3
# dl:serial: compiles generated units with dcc64 in the temp tree -- one dcc build at a time
<#
  run_v165_ORMT_A2.ps1 -- 1.65 lane ORMT-A2 (ORM-redo T1): `repo gen-orm` / `repo gen-dataservice` / `repo update-orm`
  emit the Template spec 1.3 items held since 1.55 (TRANSFER-AUDIT rows A5, A7, A9, A10, A11, A13, A14, A15, A16).
  Fixture: table SHAPES (ID key, NAME, QTY, FLAG, AMOUNT, WHENAT TDateTime default '0:0:0', STAMP, NOTES TStringList,
  RAW TBytes size 144, PIC TPicture, STATUS enumeration); table EK whose key KIND is an enumeration.
    A5   region 7: an owned TStringList setter copies the content (Assign / Clear), never the pointer
    A7   region 7: TBytes setter takes Copy(Value); region 10 writes a length before the bytes; region 11 reads it back
    A9   regions 14 / 15 create and free the TPicture; region 7 assigns it; regions 4 / 5 / 6 copy it by content
    A10  region 11: a TStringList is read into a temporary list and assigned (MStreams creates a new list)
    A11  region 11: an enumeration is read into its FIELD, and only when the read succeeded
    A13  region 3: one line per column
    A14  region 3: a zero-time TDateTime default is 0, not StrToDateTime('0:0:0')
    A15  base Load: Result:= not IsEmpty, the row is read only when there is one
    A16  region 8K: an enumeration key is never tested with Ord(..) > 0 (its first value is a valid key)
    U1   update-orm regenerates stale regions 3 / 7 / 10 / 11 / 14 / 15, U2 a second run writes nothing
    R1   the generated units compile with the stubs of tests\fieldrepo\ormgen, OrmTemplateRun passes
  Run: pwsh -File tests\autotest\run_v165_ORMT_A2.ps1 [-Exe <drag-lint.exe>] [-SkipCompile]
#>
[CmdletBinding()]
param([string]$Exe = '', [switch]$SkipCompile)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Continue'
$script:pass = 0
$script:fail = 0
function Check($n, $ok, $d = '') {
  if ($ok) { $script:pass++; Write-Host "[PASS] $n" -ForegroundColor Green } else { $script:fail++; Write-Host "[FAIL] $n $d" -ForegroundColor Red }
}
Write-Host '== v165 ORMT-A2: gen-orm Template spec 1.3 fold (A5, A7, A9-A11, A13-A16) ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$stubs = (Resolve-Path "$PSScriptRoot\..\fieldrepo\ormgen").Path
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-v165-ormt-a2-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
$ansi = [Text.Encoding]::GetEncoding(1252)
function Run([string[]]$a) {
  $o = & { $ErrorActionPreference = 'Continue'; '' | & $Exe @a 2>&1 | ForEach-Object { "$_" } }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = (($o | ForEach-Object { "$_" }) -join "`n") }
}
function ReadText($f) { [IO.File]::ReadAllText($f, $ansi) }
function WriteText($f, $t) { [IO.File]::WriteAllText($f, $t, $ansi) }
function Hash($f) { (Get-FileHash -LiteralPath $f).Hash }
# the body of region <id> of a unit text ('' when the region is absent)
function Region($t, $id) {
  $e = [regex]::Escape($id)
  $m = [regex]::Match($t, "(?s)\{\`$REGION 'DB-RAD $e(?: hash=[0-9a-f]{16})?'\}\r\n(.*?)\{\`$ENDREGION 'DB-RAD $e'\}")
  if ($m.Success) { $m.Groups[1].Value } else { '' }
}
# the text of one routine of region 7 (from its header to the next blank-ish line)
function Routine($t, $head) {
  $m = [regex]::Match($t, "(?s)" + [regex]::Escape($head) + ".*?\r\nend;")
  if ($m.Success) { $m.Value } else { '' }
}
function Field($table, $name, $varType, $asType, $pk, $isEnum, $enumType, $def = '', $size = '') {
  @("[DL_FIELDS_INFO $table|$name]", 'VISIBLE=true', 'TRIGGERED=false', 'BG_COLOR=false', 'FG_COLOR=false', 'UNIQUE_FLAG=false',
    'FIELD_KIND=1', "PRIMARY_KEY=$pk", 'CUSTOM_TYPE=false', 'ISCALCULATED=false', 'ISLOOKUP=false', "ISENUM=$isEnum",
    "VAR_TYPE=$varType", "FIELD_AS_TYPE=$asType") + $(if ($enumType) { "ENUMTYPE=$enumType" }) + $(if ($def) { "DEFAULTVAL=$def" }) +
    $(if ($size) { "FIELD_SIZE=$size" }) + @('')
}
try {
  # a repository made through the product's own text format
  $empty = Join-Path $work 'r.empty.dlrepo'
  $bk = Join-Path $work 'r.empty.txt'
  $null = Run @('repo', 'init', '--repo', $empty)
  $null = Run @('repo', 'backup', '--repo', $empty, '--output', $bk)
  $rows = (Field 'SHAPES' 'ID' 'Integer' 'AsInteger' 'true' 'false' '') + (Field 'SHAPES' 'NAME' 'string' 'AsString' 'false' 'false' '') +
    (Field 'SHAPES' 'QTY' 'Integer' 'AsInteger' 'false' 'false' '') + (Field 'SHAPES' 'FLAG' 'Boolean' 'AsBoolean' 'false' 'false' '') +
    (Field 'SHAPES' 'AMOUNT' 'Double' 'AsFloat' 'false' 'false' '') + (Field 'SHAPES' 'WHENAT' 'TDateTime' 'AsDateTime' 'false' 'false' '' "'0:0:0'") +
    (Field 'SHAPES' 'STAMP' 'TSQLTimeStamp' 'AsSQLTimeStamp' 'false' 'false' '') + (Field 'SHAPES' 'NOTES' 'TStringList' 'AsString' 'false' 'false' '') +
    (Field 'SHAPES' 'RAW' 'TBytes' 'AsBytes' 'false' 'false' '' '' '144') + (Field 'SHAPES' 'PIC' 'TPicture' 'AsBlob' 'false' 'false' '') +
    (Field 'SHAPES' 'STATUS' 'TOrderStatus' 'AsByte' 'false' 'true' 'TOrderStatus') +
    (Field 'EK' 'KIND' 'TOrderKind' 'AsByte' 'true' 'true' 'TOrderKind') + (Field 'EK' 'NAME' 'string' 'AsString' 'false' 'false' '')
  $out = foreach ($l in [IO.File]::ReadAllLines($bk)) {
    if ($l -match '^#end DL_FIELDS_INFO 0$') { $rows; '#end DL_FIELDS_INFO 13' }
    elseif ($l -match '^#end DL_META (\d+)$') { '[DL_META schema_read_at_utc]', 'META_VALUE=2026-12-02T00:00:00Z', '', "#end DL_META $([int]$Matches[1] + 1)" }
    else { $l }
  }
  $txt = ($out -join "`n") + "`n"
  $m = [regex]::Match($txt, '(?s)(\[DL_META schema_version\].*?\n\n)(\[DL_META schema_read_at_utc\].*?\n\n)')
  if ($m.Success) { $txt = $txt.Replace($m.Value, $m.Groups[2].Value + $m.Groups[1].Value) }
  $fx = Join-Path $work 'r.txt'
  [IO.File]::WriteAllText($fx, $txt)
  $rp = Join-Path $work 'r.dlrepo'
  $r = Run @('repo', 'restore', '--repo', $rp, '--in', $fx)
  if ($r.Code -ne 0) { throw "restore failed: $($r.Out)" }

  $o = Join-Path $work 'orm'
  $s = Join-Path $work 'srv'
  $c = Join-Path $work 'cli'
  foreach ($d in $o, $s, $c) { [IO.Directory]::CreateDirectory($d) | Out-Null }
  $r = Run @('repo', 'gen-orm', '--repo', $rp, '--code-dir', $o, '--table', 'SHAPES,EK', '--apply', '--no-backup')
  Check 'gen-orm wrote the units' (($r.Code -eq 0) -and (Test-Path (Join-Path $o 'uSHAPES.PAS')) -and (Test-Path (Join-Path $o 'uEK.PAS'))) $r.Out
  $u = ReadText (Join-Path $o 'uSHAPES.PAS')
  $r7 = Region $u '7'
  $setNotes = Routine $r7 'procedure TmcSHAPES.SetNOTES('
  Check 'A5 SetNOTES copies the content (Assign / Clear), never the pointer' (($setNotes -match 'fNOTES\.Assign\(Value\)') -and
    ($setNotes -match 'fNOTES\.Clear;') -and ($setNotes -notmatch 'fNOTES:= Value;') -and ($setNotes -match 'fModified:= True;')) $setNotes
  $setRaw = Routine $r7 'procedure TmcSHAPES.SetRAW('
  Check 'A7a SetRAW takes a copy of the array' (($setRaw -match 'fRAW:= Copy\(Value\);') -and ($setRaw -notmatch 'fRAW:= Value;')) $setRaw
  $r10 = Region $u '10'
  $r11 = Region $u '11'
  Check 'A7b region 10 writes the byte count before the bytes' (($r10 -match 'StreamOut\(Result, AStream, Integer\(Length\(fRAW\)\)\)') -and
    ($r10 -match '(?m)^  if Length\(fRAW\) > 0 then\r$')) $r10
  Check 'A7c region 11 reads the byte count, then that many bytes (no fixed 144)' (($r11 -match 'StreamIn\(Result, AStream, RAWLen\)') -and
    ($r11 -match 'AStream\.Read\(fRAW, RAWLen\)') -and ($r11 -notmatch 'Read\(fRAW, 144\)')) $r11
  Check 'A9a regions 14 / 15 create and free the TPicture' (((Region $u '14') -match 'fPIC:= TPicture\.Create;') -and ((Region $u '15') -match 'fPIC\.Free;')) ''
  $setPic = Routine $r7 'procedure TmcSHAPES.SetPIC('
  Check 'A9b SetPIC assigns into the own picture' (($setPic -match 'fPIC\.Assign\(Value\)') -and ($setPic -notmatch 'fPIC:= Value;')) $setPic
  Check 'A9c regions 4 / 5 / 6 copy the picture by content' (((Region $u '4') -match 'Self\.fPIC\.Assign\(LSource\.PIC\)') -and
    ((Region $u '5') -match 'Self\.fPIC\.Assign\(LPIC\)') -and ((Region $u '6') -match 'LDest\.PIC\.Assign\(Self\.fPIC\)')) ''
  Check 'A10 region 11 reads the list into a temporary and assigns it' (($r11 -notmatch 'StreamIn\(Result, AStream, fNOTES\)') -and
    ($r11 -match 'StreamIn\(Result, AStream, LNOTES\)') -and ($r11 -match 'fNOTES\.Assign\(LNOTES\)') -and ($r11 -match 'LNOTES\.Free;')) $r11
  Check 'A11 region 11 reads the enumeration into its field, only when the read succeeded' (($r11 -match '(?m)^  if Result then\r\n    fSTATUS:= TOrderStatus\.FromByte\(EnumByte\);') -and
    ($r11 -notmatch '(?m)^  STATUS:=')) $r11
  $r3 = Region $u '3'
  $want3 = @('fID\s*:= 0;', "fNAME\s*:= '';", 'fQTY\s*:= 0;', 'fFLAG\s*:= False;', 'fAMOUNT\s*:= 0;', 'fSTAMP\s*:= NullSQLTimeStamp;',
    'fNOTES\.Clear;', 'fRAW\s*:= nil;', 'fPIC\.Graphic:= nil;', 'fSTATUS\s*:= Low\(TOrderStatus\);', 'fWHENAT\s*:= 0;')
  $miss3 = @($want3 | Where-Object { $r3 -notmatch $_ })
  Check 'A13 region 3 resets every column (one line each)' (($miss3.Count -eq 0) -and (([regex]::Matches($r3, '(?m)^    \S')).Count -eq 11)) ("missing: $($miss3 -join ', ') | $r3")
  Check 'A14 region 3: no StrToDateTime for a zero time' ($r3 -notmatch 'StrToDateTime') $r3

  $r = Run @('repo', 'gen-dataservice', '--repo', $rp, '--server-dir', $s, '--client-dir', $c, '--code-dir', $o, '--table', 'SHAPES,EK', '--apply', '--no-backup')
  $base = ReadText (Join-Path $s 'uMicServerDataService.PAS')
  Check 'A15 base Load: Result:= not IsEmpty; the row is read only when there is one' (($r.Code -eq 0) -and
    ($base -match 'Result:= not FQryLoad\.IsEmpty;\r\n\s+if Result then\r\n\s+ReadRow\(pObj\);') -and ($base -notmatch 'RecordCount > 0')) $r.Out
  $ek = ReadText (Join-Path $s 'uEK_SERVER.PAS')
  $r8k = Region $ek '8K'
  Check 'A16 EK region 8K: no Ord(..) > 0 test on the enumeration key' (($r8k -ne '') -and ($r8k -notmatch 'Ord\(') -and
    ($r8k -match "ParamByName\('KIND'\)\.AsByte:= pObj\.KIND\.ToByte;")) $r8k

  # update-orm: a copy of the generated units with stale bodies in regions 3, 7, 10, 11, 14 and 15
  $uo = Join-Path $work 'upd'
  [IO.Directory]::CreateDirectory($uo) | Out-Null
  Copy-Item (Join-Path $o 'iSHAPES.PAS') $uo
  $stale = $u
  foreach ($id in '3', '7', '10', '11', '14', '15') {
    $stale = [regex]::Replace($stale, "(?s)(\{\`$REGION 'DB-RAD $id)(?: hash=[0-9a-f]{16})?('\}\r\n).*?(\{\`$ENDREGION 'DB-RAD $id'\})", "`$1`$2  // stale`r`n`$3")
  }
  WriteText (Join-Path $uo 'uSHAPES.PAS') $stale
  # 1.66 ORMT2-E: '// stale' in a region without a hash is hand code now; --overwrite-edited all keeps this case about regeneration
  $r = Run @('repo', 'update-orm', '--repo', $rp, '--code-dir', $uo, '--table', 'SHAPES', '--no-backup', '--apply', '--overwrite-edited', 'all')
  $un = ReadText (Join-Path $uo 'uSHAPES.PAS')
  $same = @('3', '7', '10', '11', '14', '15' | Where-Object { (Region $un $_) -cne (Region $u $_) })
  Check 'U1 update-orm regenerates the stale regions as gen-orm writes them, exit 0' (($r.Code -eq 0) -and ($stale -match '// stale') -and
    ($un -notmatch '// stale') -and ($same.Count -eq 0)) ("differ: $($same -join ',') | $($r.Out)")
  $h = Hash (Join-Path $uo 'uSHAPES.PAS')
  $r = Run @('repo', 'update-orm', '--repo', $rp, '--code-dir', $uo, '--table', 'SHAPES', '--no-backup', '--apply')
  Check 'U2 a second update-orm writes nothing' (($r.Code -eq 0) -and ($r.Out -match ' 0 changed, 2 unchanged') -and ((Hash (Join-Path $uo 'uSHAPES.PAS')) -eq $h)) $r.Out

  if (-not $SkipCompile) {
    $bin = Join-Path $work 'bin'
    [IO.Directory]::CreateDirectory($bin) | Out-Null
    $cbat = Join-Path $work 'compile.bat'
    $clog = Join-Path $work 'compile.log'
    [IO.File]::WriteAllText($cbat, ("@echo off`r`ncall `"C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat`"`r`n" +
      "dcc64 -B -Q -NU`"$bin`" -E`"$bin`" -U`"$stubs;$o;$s`" -NSSystem;Winapi;System.Win;Data;Vcl `"$stubs\OrmTemplateRun.dpr`"`r`necho BUILD_EXITCODE=%errorlevel%`r`n"), [Text.Encoding]::ASCII)
    Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $cbat + '" > "' + $clog + '" 2>&1"') -Wait -NoNewWindow
    $cl = Get-Content -LiteralPath $clog -Raw
    Check 'R1a the generated units compile with the stubs (object units and the _SERVER units)' ($cl -match 'BUILD_EXITCODE=0') (($cl -split "`n" | Select-String 'Error|Fatal' | Select-Object -First 6) -join ' | ')
    $gmsg = @($cl -split "`n" | Where-Object { $_ -match '(?i)u(SHAPES|EK)(_SERVER)?\.pas\(\d+\).*(Hint|Warning)' })
    Check 'R1b no compiler hint or warning in the generated units' ($gmsg.Count -eq 0) ($gmsg -join ' | ')
    $exe2 = Join-Path $bin 'OrmTemplateRun.exe'
    if (Test-Path -LiteralPath $exe2) {
      $rl = @(& { $ErrorActionPreference = 'Continue'; & $exe2 2>&1 | ForEach-Object { "$_" } })
      $rl | Where-Object { $_ -match '^(PASS|FAIL)' } | ForEach-Object { Write-Host "  OrmTemplateRun: $_" }
      Check 'R1c OrmTemplateRun: setters, stream round trip, Initialize' (@($rl | Where-Object { $_ -match '^SUMMARY pass=20 fail=0$' }).Count -eq 1) ($rl -join ' | ')
    } else { Check 'R1c OrmTemplateRun built' $false $exe2 }
  }
  else {
    # ORMN166 N1: a skipped check is said, not silent, and the summary is no full PASS
    $script:skipped = 3
    Write-Host '[SKIPPED] R1a-R1c the generated units compile + run (-SkipCompile)' -ForegroundColor Yellow
  }
}
catch { Check 'no exception' $false $_.Exception.Message }
finally { try { [IO.Directory]::Delete($work, $true) } catch { } }
Write-Host ("v165 ORMT-A2: {0} PASS, {1} FAIL{2}" -f $script:pass, $script:fail, $(if ($script:skipped) { ", $($script:skipped) SKIPPED (-SkipCompile: not a full PASS)" } else { '' }))
if ($script:fail -gt 0) { exit 1 } else { exit 0 }
