#Requires -Version 7.3
# dl:serial: compiles generated units with dcc64 in the temp tree -- one dcc build at a time
<#
  run_v165_ORMT_A1.ps1 -- 1.65 lane ORMT-A1 (ORM-redo E2b, T6 inside): `repo gen-orm`, `repo gen-dataservice` and
  `repo update-orm` honour a column the repository marks as an enumeration (ISENUM + ENUMTYPE).
  Fixture: table ORDERS with ID (key), STATUS (enum TOrderStatus stored as a byte, AsByte), KIND (enum TOrderKind
  stored as a SMALLINT, AsSmallInt), NOTE; table PLAIN without an enumeration (control).
    G1  region 3 (Initialize) sets each enumeration to Low(T)
    G2  region 2 (published): an enumeration property is stored False (the stream carries its byte, not its name)
    G3  region 16 declares DefineProperties + one Read/Write pair per enumeration, region 17 implements them as a byte
    G4  control: PLAIN has no region 16 / 17 and no stored False
    D1  gen-dataservice _SERVER: STATUS loaded with FromByte(Get1Byte), saved as AsByte + ToByte (legacy form)
    D2  KIND (SMALLINT) saved as its integer (AsSmallInt + ToInteger), symmetric with its FromInteger load
    D3  --save-form current: STATUS Set1Byte + ToByte, KIND AsSmallInt + ToInteger
    U1  update-orm over a unit whose regions 3 / 16 / 17 are stale regenerates them, exit 0; U2 a second run writes nothing
    R1  the generated units compile with the stub units of tests\fieldrepo\ormgen and OrmEnumRun passes
        (Initialize -> Low(T), TComponent stream by byte, WriteComponent / ReadComponent round trip)
  Run: pwsh -File tests\autotest\run_v165_ORMT_A1.ps1 [-Exe <drag-lint.exe>] [-SkipCompile]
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
Write-Host '== v165 ORMT-A1: gen-orm / gen-dataservice / update-orm honour enumeration columns ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$stubs = (Resolve-Path "$PSScriptRoot\..\fieldrepo\ormgen").Path
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-v165-ormt-a1-' + [guid]::NewGuid().ToString('N'))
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
function Field($table, $name, $varType, $asType, $pk, $isEnum, $enumType) {
  @("[DL_FIELDS_INFO $table|$name]", 'VISIBLE=true', 'TRIGGERED=false', 'BG_COLOR=false', 'FG_COLOR=false', 'UNIQUE_FLAG=false',
    'FIELD_KIND=1', "PRIMARY_KEY=$pk", 'CUSTOM_TYPE=false', 'ISCALCULATED=false', 'ISLOOKUP=false', "ISENUM=$isEnum",
    "VAR_TYPE=$varType", "FIELD_AS_TYPE=$asType") + $(if ($enumType) { "ENUMTYPE=$enumType" }) + @('')
}
try {
  # a repository made through the product's own text format
  $empty = Join-Path $work 'r.empty.dlrepo'
  $bk = Join-Path $work 'r.empty.txt'
  $null = Run @('repo', 'init', '--repo', $empty)
  $null = Run @('repo', 'backup', '--repo', $empty, '--output', $bk)
  $rows = (Field 'ORDERS' 'ID' 'Integer' 'AsInteger' 'true' 'false' '') + (Field 'ORDERS' 'STATUS' 'TOrderStatus' 'AsByte' 'false' 'true' 'TOrderStatus') +
    (Field 'ORDERS' 'KIND' 'TOrderKind' 'AsSmallInt' 'false' 'true' 'TOrderKind') + (Field 'ORDERS' 'NOTE' 'string' 'AsString' 'false' 'false' '') +
    (Field 'PLAIN' 'ID' 'Integer' 'AsInteger' 'true' 'false' '') + (Field 'PLAIN' 'NAME' 'string' 'AsString' 'false' 'false' '')
  $out = foreach ($l in [IO.File]::ReadAllLines($bk)) {
    if ($l -match '^#end DL_FIELDS_INFO 0$') { $rows; '#end DL_FIELDS_INFO 6' }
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
  $r = Run @('repo', 'gen-orm', '--repo', $rp, '--code-dir', $o, '--table', 'ORDERS,PLAIN', '--apply', '--no-backup')
  Check 'gen-orm wrote the units' (($r.Code -eq 0) -and (Test-Path (Join-Path $o 'uORDERS.PAS')) -and (Test-Path (Join-Path $o 'uPLAIN.PAS'))) $r.Out
  $u = ReadText (Join-Path $o 'uORDERS.PAS')
  $up = ReadText (Join-Path $o 'uPLAIN.PAS')

  $r3 = Region $u '3'
  Check 'G1 region 3 sets each enumeration to Low(T)' (($r3 -match '(?m)^    fSTATUS\s*:= Low\(TOrderStatus\);\r$') -and ($r3 -match '(?m)^    fKIND\s*:= Low\(TOrderKind\);\r$')) $r3
  $r2 = Region $u '2'
  Check 'G2 region 2: each enumeration property is stored False, NOTE is not' (($r2 -match '(?m)^    property STATUS\s*: TOrderStatus read GetSTATUS write SetSTATUS stored False;') -and
    ($r2 -match '(?m)^    property KIND\s*: TOrderKind read GetKIND write SetKIND stored False;') -and ($r2 -notmatch 'NOTE[^\r\n]*stored False')) $r2
  $r16 = Region $u '16'
  $r17 = Region $u '17'
  Check 'G3a region 16 declares DefineProperties and one Read/Write pair per enumeration' (($r16 -match 'procedure DefineProperties\(pFiler: TFiler\); override;') -and
    ($r16 -match 'procedure ReadSTATUSByte\(pReader: TReader\);') -and ($r16 -match 'procedure WriteSTATUSByte\(pWriter: TWriter\);') -and
    ($r16 -match 'procedure ReadKINDByte\(pReader: TReader\);') -and ($r16 -match 'procedure WriteKINDByte\(pWriter: TWriter\);') -and ($r16 -notmatch 'NOTE')) $r16
  Check 'G3b region 17 defines each enumeration as its byte' ($r17.Contains("pFiler.DefineProperty('STATUSByte', ReadSTATUSByte, WriteSTATUSByte, True);") -and
    $r17.Contains('fSTATUS:= TOrderStatus.FromByte(Byte(pReader.ReadInteger));') -and $r17.Contains('pWriter.WriteInteger(fSTATUS.ToByte);') -and
    $r17.Contains("pFiler.DefineProperty('KINDByte', ReadKINDByte, WriteKINDByte, True);") -and $r17.Contains('inherited DefineProperties(pFiler);')) $r17
  $i16 = $u.IndexOf("{`$REGION 'DB-RAD 16")
  Check 'G3c region 16 sits in the protected section of the class' (($i16 -gt $u.IndexOf('  protected')) -and ($i16 -lt $u.IndexOf('  public'))) ''
  Check 'G4 control: PLAIN has no region 16 / 17, no DefineProperties, no stored False' (($up -notmatch 'DB-RAD 1[67]') -and ($up -notmatch 'DefineProperties') -and ($up -notmatch 'stored False')) ''

  $r = Run @('repo', 'gen-dataservice', '--repo', $rp, '--server-dir', $s, '--client-dir', $c, '--code-dir', $o, '--table', 'ORDERS', '--apply', '--no-backup')
  $sv = ReadText (Join-Path $s 'uORDERS_SERVER.PAS')
  Check 'D1 _SERVER: STATUS loaded with FromByte(Get1Byte), saved as AsByte + ToByte' (($r.Code -eq 0) -and
    ($sv -match 'STATUS:= TOrderStatus\.FromByte\(Get1Byte\(') -and ($sv -match 'Params\[\d+\]\.AsByte:= pObj\.STATUS\.ToByte')) $r.Out
  Check 'D2 _SERVER: KIND (SMALLINT) loaded with FromInteger, saved as AsSmallInt + ToInteger' (($sv -match 'KIND:= TOrderKind\.FromInteger\(') -and
    ($sv -match 'Params\[\d+\]\.AsSmallInt:= pObj\.KIND\.ToInteger') -and ($sv -notmatch 'KIND\.ToByte')) ($sv -split "`n" | Select-String 'KIND' | Out-String)
  $s2 = Join-Path $work 'srv2'
  $c2 = Join-Path $work 'cli2'
  foreach ($d in $s2, $c2) { [IO.Directory]::CreateDirectory($d) | Out-Null }
  $r = Run @('repo', 'gen-dataservice', '--repo', $rp, '--server-dir', $s2, '--client-dir', $c2, '--code-dir', $o, '--table', 'ORDERS', '--save-form', 'current', '--apply', '--no-backup')
  $sv2 = ReadText (Join-Path $s2 'uORDERS_SERVER.PAS')
  Check 'D3 --save-form current: STATUS Set1Byte + ToByte, KIND AsSmallInt + ToInteger' (($r.Code -eq 0) -and ($sv2 -match 'Set1Byte\(\w+\.Params\[\d+\], pObj\.STATUS\.ToByte\)') -and
    ($sv2 -match 'Params\[\d+\]\.AsSmallInt:= pObj\.KIND\.ToInteger')) ($sv2 -split "`n" | Select-String 'STATUS|KIND' | Out-String)

  # update-orm: a copy of the generated units with stale bodies in regions 3, 16 and 17
  $uo = Join-Path $work 'upd'
  [IO.Directory]::CreateDirectory($uo) | Out-Null
  Copy-Item (Join-Path $o 'iORDERS.PAS') $uo
  $stale = $u
  foreach ($id in '3', '16', '17') {
    $stale = [regex]::Replace($stale, "(?s)(\{\`$REGION 'DB-RAD $id)(?: hash=[0-9a-f]{16})?('\}\r\n).*?(\{\`$ENDREGION 'DB-RAD $id'\})", "`$1`$2  // stale`r`n`$3")
  }
  WriteText (Join-Path $uo 'uORDERS.PAS') $stale
  # 1.66 ORMT2-E: '// stale' in a region without a hash is hand code now; --overwrite-edited all keeps this case about regeneration
  $r = Run @('repo', 'update-orm', '--repo', $rp, '--code-dir', $uo, '--table', 'ORDERS', '--no-backup', '--apply', '--overwrite-edited', 'all')
  $un = ReadText (Join-Path $uo 'uORDERS.PAS')
  Check 'U1 update-orm regenerates stale regions 3 / 16 / 17, exit 0' (($r.Code -eq 0) -and ($stale -match '// stale') -and ($un -notmatch '// stale') -and
    ((Region $un '3') -ceq $r3) -and ((Region $un '16') -ceq $r16) -and ((Region $un '17') -ceq $r17)) $r.Out
  $h = Hash (Join-Path $uo 'uORDERS.PAS')
  $r = Run @('repo', 'update-orm', '--repo', $rp, '--code-dir', $uo, '--table', 'ORDERS', '--no-backup', '--apply')
  Check 'U2 a second update-orm writes nothing' (($r.Code -eq 0) -and ($r.Out -match ' 0 changed, 2 unchanged') -and ((Hash (Join-Path $uo 'uORDERS.PAS')) -eq $h)) $r.Out

  if (-not $SkipCompile) {
    $bin = Join-Path $work 'bin'
    [IO.Directory]::CreateDirectory($bin) | Out-Null
    $cbat = Join-Path $work 'compile.bat'
    $clog = Join-Path $work 'compile.log'
    [IO.File]::WriteAllText($cbat, ("@echo off`r`ncall `"C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat`"`r`n" +
      "dcc64 -B -Q -NU`"$bin`" -E`"$bin`" -U`"$stubs;$o;$s`" -NSSystem;Winapi;System.Win;Data;Vcl `"$stubs\OrmEnumRun.dpr`"`r`necho BUILD_EXITCODE=%errorlevel%`r`n"), [Text.Encoding]::ASCII)
    Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $cbat + '" > "' + $clog + '" 2>&1"') -Wait -NoNewWindow
    $cl = Get-Content -LiteralPath $clog -Raw
    Check 'R1a the generated units compile with the stubs' ($cl -match 'BUILD_EXITCODE=0') (($cl -split "`n" | Select-String 'Error|Fatal' | Select-Object -First 6) -join ' | ')
    $gmsg = @($cl -split "`n" | Where-Object { $_ -match '(?i)uORDERS(_SERVER)?\.pas\(\d+\).*(Hint|Warning)' })
    Check 'R1b no compiler hint or warning in uORDERS / uORDERS_SERVER' ($gmsg.Count -eq 0) ($gmsg -join ' | ')
    $exe2 = Join-Path $bin 'OrmEnumRun.exe'
    if (Test-Path -LiteralPath $exe2) {
      $rl = @(& { $ErrorActionPreference = 'Continue'; & $exe2 2>&1 | ForEach-Object { "$_" } })
      $rl | Where-Object { $_ -match '^(PASS|FAIL)' } | ForEach-Object { Write-Host "  OrmEnumRun: $_" }
      Check 'R1c OrmEnumRun: Initialize Low(T), stream by byte, round trip' (@($rl | Where-Object { $_ -match '^SUMMARY pass=4 fail=0$' }).Count -eq 1) ($rl -join ' | ')
    } else { Check 'R1c OrmEnumRun built' $false $exe2 }
  }
  else {
    # ORMN166 N1: a skipped check is said, not silent, and the summary is no full PASS
    $script:skipped = 3
    Write-Host '[SKIPPED] R1a-R1c the generated units compile + run (-SkipCompile)' -ForegroundColor Yellow
  }
}
catch { Check 'no exception' $false $_.Exception.Message }
finally { try { [IO.Directory]::Delete($work, $true) } catch { } }
Write-Host ("v165 ORMT-A1: {0} PASS, {1} FAIL{2}" -f $script:pass, $script:fail, $(if ($script:skipped) { ", $($script:skipped) SKIPPED (-SkipCompile: not a full PASS)" } else { '' }))
if ($script:fail -gt 0) { exit 1 } else { exit 0 }
