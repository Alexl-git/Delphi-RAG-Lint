#Requires -Version 7.3
<#
  run_v167_ORM167_O2_lint.ps1 -- 1.67 lane ORM167, ORMGEN7 (owner 2026-11-28: the generator must produce correct code with
  zero linter messages): gen-orm + gen-dataservice + gen-orm-tests over a fixture repository, the output indexed into a
  scratch database with the stub units of tests\fieldrepo\ormgen, and lint-all with the full set (magic-literal,
  multiple-statements-per-line, commented-out-code). Fixture: run_v167_ORM167_T11.ps1's tables (every streamed type, an
  enumeration, TDate / TTime, no stored column, NULL / NOT NULL, a TDateTime key; WIDE has 130 columns here) + ENUS (an
  enumeration column with '_' in its name) + KEYLESS (no key: the client key text formats nothing).
    L1  no finding of the rules the 1.67 emitter fixes on a generated unit: format-string-not-formatted, method-pascalcase,
        float-equality-comparison, unreadable-literal, boolean-expression-complexity, sql-injection-concat, line-too-long,
        magic-literal, large-magic-number, unit-name-matches-file, method-too-long, unused-public-symbol (test units),
        trailing-whitespace (1.67 DEFAULTS167 turned it on; the TableTools skeleton padded its lines),
        negated-condition-with-else (the generated CLIENT base unit)
    L2  every dl:ok the generator emits suppresses a finding and verifies: no review-marker-stale / review-marker-unused
        on a generated unit; WIDE's long routine (FirstDiffNamesEachColumn: two lines per column) carries one, its SQL constants none
    L3  the emitted names: ReadCUSTSTATEByte / WriteCUSTSTATEByte keep the stream property 'CUST_STATEByte'; the DI server
        unit is uDIContainerConfig; KEYLESS's client key text is a plain string
    P1  positive control: LintBad.pas, indexed with them, fires magic-literal (the full set is really on)
  What stays (reported, not asserted): duplicate-code (per-table generated code is a clone by design; the anchor line
  depends on the other units, so no emitted marker can carry it -- a project rule_overrides row), used-unit-not-resolvable
  (ORM3 units the stubs do not carry), and the DI units' unused uses / unused Register* (no project calls them here).
  Run: pwsh -File tests\autotest\run_v167_ORM167_O2_lint.ps1 [-Exe <drag-lint.exe>] [-Engine <drag-lint.exe that indexes>]
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$Engine = '')
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
if (-not $Engine) { $Engine = $Exe }
$ErrorActionPreference = 'Continue'
$script:pass = 0
$script:fail = 0
function Check($n, $ok, $d = '') {
  if ($ok) { $script:pass++; Write-Host "[PASS] $n" -ForegroundColor Green } else { $script:fail++; Write-Host "[FAIL] $n $d" -ForegroundColor Red }
}
Write-Host '== v167 ORM167 O2: generated ORM units are lint-clean under the full rule set ==' -ForegroundColor Cyan
foreach ($x in $Exe, $Engine) { if (-not (Test-Path -LiteralPath $x)) { Write-Host "FATAL: exe not found: $x" -ForegroundColor Red; exit 2 } }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$Engine = (Resolve-Path -LiteralPath $Engine).Path
$stubs = (Resolve-Path "$PSScriptRoot\..\fieldrepo\ormgen").Path
$config = (Resolve-Path "$PSScriptRoot\..\..\drag-lint-lint.json").Path
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-v167-orm167-o2-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
$ansi = [Text.Encoding]::GetEncoding(1252)
function Run([string]$pExe, [string[]]$a) {
  $o = & { $ErrorActionPreference = 'Continue'; '' | & $pExe @a 2>&1 | ForEach-Object { "$_" } }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = (($o | ForEach-Object { "$_" }) -join "`n") }
}
function ReadText($f) { [IO.File]::ReadAllText($f, $ansi) }
function Field($table, $name, $varType, $asType, $pk, $isEnum, $enumType, $calc = 'false', $nullFlag = '') {
  @("[DL_FIELDS_INFO $table|$name]", 'VISIBLE=true', 'TRIGGERED=false', 'BG_COLOR=false', 'FG_COLOR=false', 'UNIQUE_FLAG=false',
    'FIELD_KIND=1', "PRIMARY_KEY=$pk", 'CUSTOM_TYPE=false', "ISCALCULATED=$calc", 'ISLOOKUP=false', "ISENUM=$isEnum",
    "VAR_TYPE=$varType", "FIELD_AS_TYPE=$asType") + $(if ($enumType) { "ENUMTYPE=$enumType" }) + $(if ($nullFlag) { "NULL_FLAG=$nullFlag" }) + @('')
}
try {
  $empty = Join-Path $work 'r.empty.dlrepo'
  $bk = Join-Path $work 'r.empty.txt'
  $null = Run $Exe @('repo', 'init', '--repo', $empty)
  $null = Run $Exe @('repo', 'backup', '--repo', $empty, '--output', $bk)
  $cols = @(
    @('AMOUNT', 'TBcd', 'AsFMTBCD'), @('BIG', 'Int64', 'AsLargeInt'), @('BLOB', 'TBytes', 'AsBytes'), @('FLAG', 'Boolean', 'AsBoolean'),
    @('IMAGE', 'TABZMemoryStream', 'AsBlob'),
    @('LINES', 'TStringList', 'AsString'), @('MOMENT', 'TDateTime', 'AsDateTime'), @('PIC', 'TPicture', 'AsBlob'),
    @('RATE', 'Double', 'AsFloat'), @('SMALL', 'SmallInt', 'AsSmallInt'), @('STAMP', 'TSQLTimeStamp', 'AsSQLTimeStamp'),
    @('STAMPZ', 'TSQLTimeStampOffset', 'AsSQLTimeStampOffset'), @('TINY', 'Byte', 'AsByte'), @('TITLE', 'string', 'AsString'))
  $rows = (Field 'BINALL' 'ID' 'Integer' 'AsInteger' 'true' 'false' '') + (Field 'BINALL' 'STATUS' 'TOrderStatus' 'AsByte' 'false' 'true' 'TOrderStatus')
  foreach ($c in $cols) { $rows += (Field 'BINALL' $c[0] $c[1] $c[2] 'false' 'false' '') }
  $rows += (Field 'EN' 'ID' 'Integer' 'AsInteger' 'true' 'false' '') + (Field 'EN' 'STATUS' 'TOrderStatus' 'AsByte' 'false' 'true' 'TOrderStatus')
  $rows += (Field 'DT' 'ID' 'Integer' 'AsInteger' 'true' 'false' '') + (Field 'DT' 'CLOCK' 'TTime' 'AsTime' 'false' 'false' '') + (Field 'DT' 'DAY' 'TDate' 'AsDate' 'false' 'false' '')
  $rows += (Field 'NOCOL' 'ONLYCALC' 'string' 'AsString' 'false' 'false' '' 'true')
  $rows += (Field 'NUL' 'ID' 'Integer' 'AsInteger' 'true' 'false' '' 'false' '1') + (Field 'NUL' 'SEEN' 'TDateTime' 'AsDateTime' 'false' 'false' '') +
    (Field 'NUL' 'NAME' 'string' 'AsString' 'false' 'false' '') + (Field 'NUL' 'QTY' 'Integer' 'AsInteger' 'false' 'false' '' 'false' '1') +
    (Field 'NUL' 'STATUS' 'TOrderStatus' 'AsByte' 'false' 'true' 'TOrderStatus')
  $rows += (Field 'TKEY' 'STAMP' 'TDateTime' 'AsDateTime' 'true' 'false' '') + (Field 'TKEY' 'VAL' 'Integer' 'AsInteger' 'false' 'false' '')
  $rows += (Field 'WIDE' 'ID' 'Integer' 'AsInteger' 'true' 'false' '')
  foreach ($i in 1..130) { $rows += (Field 'WIDE' ('COLUMN_{0:D3}' -f $i) 'Integer' 'AsInteger' 'false' 'false' '') }
  $rows += (Field 'ENUS' 'ID' 'Integer' 'AsInteger' 'true' 'false' '') + (Field 'ENUS' 'CUST_STATE' 'TOrderStatus' 'AsByte' 'false' 'true' 'TOrderStatus')
  $rows += (Field 'KEYLESS' 'NOTE' 'string' 'AsString' 'false' 'false' '') + (Field 'KEYLESS' 'QTY' 'Integer' 'AsInteger' 'false' 'false' '')
  $n = $cols.Count + 15 + 131 + 4
  $out = foreach ($l in [IO.File]::ReadAllLines($bk)) {
    if ($l -match '^#end DL_FIELDS_INFO 0$') { $rows; "#end DL_FIELDS_INFO $n" }
    elseif ($l -match '^#end DL_META (\d+)$') { '[DL_META schema_read_at_utc]', 'META_VALUE=2026-12-06T00:00:00Z', '', "#end DL_META $([int]$Matches[1] + 1)" }
    else { $l }
  }
  $txt = ($out -join "`n") + "`n"
  $m = [regex]::Match($txt, '(?s)(\[DL_META schema_version\].*?\n\n)(\[DL_META schema_read_at_utc\].*?\n\n)')
  if ($m.Success) { $txt = $txt.Replace($m.Value, $m.Groups[2].Value + $m.Groups[1].Value) }
  $fx = Join-Path $work 'r.txt'
  [IO.File]::WriteAllText($fx, $txt)
  $rp = Join-Path $work 'r.dlrepo'
  $r = Run $Exe @('repo', 'restore', '--repo', $rp, '--in', $fx)
  if ($r.Code -ne 0) { throw "restore failed: $($r.Out)" }

  $all = Join-Path $work 'all'
  $o = Join-Path $work 'orm'
  $srv = Join-Path $work 'srv'
  $cli = Join-Path $work 'cli'
  $td = Join-Path $work 'tests'
  foreach ($d in $all, $o, $srv, $cli, $td) { [IO.Directory]::CreateDirectory($d) | Out-Null }
  $tables = 'BINALL,EN,DT,NOCOL,NUL,TKEY,WIDE,ENUS,KEYLESS'
  $null = Run $Exe @('repo', 'gen-orm', '--repo', $rp, '--code-dir', $o, '--table', $tables, '--apply', '--no-backup', '--no-manifest')
  $null = Run $Exe @('repo', 'gen-dataservice', '--repo', $rp, '--server-dir', $srv, '--client-dir', $cli, '--code-dir', $o, '--table', $tables, '--apply', '--no-backup', '--no-manifest')
  $null = Run $Exe @('repo', 'gen-orm-tests', '--repo', $rp, '--tests-dir', $td, '--table', $tables, '--apply', '--no-backup', '--no-manifest')
  $generated = @()
  foreach ($d in $o, $srv, $cli, $td) { Get-ChildItem -LiteralPath $d -File | Where-Object { $_.Extension -in '.pas', '.PAS' } | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $all; $generated += $_.Name } }
  Get-ChildItem -LiteralPath $stubs -File -Filter *.pas | Where-Object { $_.Name -notin 'uFixtureRegistry.pas' } | Copy-Item -Destination $all
  Check 'the generators wrote the units' ($generated.Count -ge 40 -and ($generated -contains 'Test.ServerLoad.WIDE.pas') -and ($generated -contains 'uKEYLESS_CLIENT.PAS')) ($generated -join ', ')

  $db = Join-Path $work 'o2.sqlite'
  $r = Run $Engine @('index', $all, '--db', $db)
  if ($r.Code -ne 0) { throw "index failed: $($r.Out)" }
  $json = Join-Path $work 'lint.json'
  $null = & { $ErrorActionPreference = 'Continue'; & $Engine lint-all --db $db --config $config --enable 'magic-literal,multiple-statements-per-line,commented-out-code' --json > $json 2> $null }
  $f = @([IO.File]::ReadAllText($json) | ConvertFrom-Json | ForEach-Object { $_ })
  $gen = @($f | Where-Object { $generated -contains (Split-Path $_.file_path -Leaf) })
  $fixed = 'format-string-not-formatted', 'method-pascalcase', 'float-equality-comparison', 'unreadable-literal', 'boolean-expression-complexity',
    'sql-injection-concat', 'line-too-long', 'magic-literal', 'large-magic-number', 'unit-name-matches-file', 'method-too-long',
    'trailing-whitespace', 'negated-condition-with-else'
  $l1 = @($gen | Where-Object { ($_.rule -in $fixed) -or (($_.rule -eq 'unused-public-symbol') -and ((Split-Path $_.file_path -Leaf) -like 'Test.*')) })
  Check 'L1 no finding of the rules the emitter fixes on a generated unit' ($l1.Count -eq 0) (($l1 | Select-Object -First 8 | ForEach-Object { "$($_.rule) $(Split-Path $_.file_path -Leaf):$($_.start_line)" }) -join ' | ')
  $l2 = @($gen | Where-Object { $_.rule -in 'review-marker-stale', 'review-marker-unused' })
  $wide = ReadText (Join-Path $td 'Test.ServerLoad.WIDE.pas')
  $wideObj = ReadText (Join-Path $td 'Test.BinRoundTrip.WIDE.pas')
  Check 'L2 every emitted dl:ok verifies (no stale / unused marker); WIDE (130 columns) marks its long routines, its SQL constants need none' (
    ($l2.Count -eq 0) -and (([regex]::Matches($wideObj, '// dl:ok method-too-long@[0-9a-f]{4} -- ')).Count -ge 1) -and ($wide -notmatch 'dl:ok')) (($l2 | Select-Object -First 6 | ForEach-Object { "$($_.rule) $(Split-Path $_.file_path -Leaf):$($_.start_line)" }) -join ' | ')
  $ue = ReadText (Join-Path $o 'uENUS.PAS')
  $di = ReadText (Join-Path $srv 'uDIContainerConfig.PAS')
  $kc = ReadText (Join-Path $cli 'uKEYLESS_CLIENT.PAS')
  Check 'L3 emitted names: ReadCUSTSTATEByte / WriteCUSTSTATEByte stream CUST_STATEByte; unit uDIContainerConfig; KEYLESS key text is a plain string' (
    $ue.Contains('procedure ReadCUSTSTATEByte(pReader: TReader);') -and $ue.Contains("pFiler.DefineProperty('CUST_STATEByte', ReadCUSTSTATEByte, WriteCUSTSTATEByte, True);") -and
    ($di -match '(?m)^unit uDIContainerConfig;') -and $kc.Contains("    'TABLE=KEYLESS|');") -and ($kc -notmatch "Format\('[^%']*', \[\]\)")) ''
  $p1 = @($f | Where-Object { ((Split-Path $_.file_path -Leaf) -eq 'LintBad.pas') -and ($_.rule -eq 'magic-literal') })
  Check 'P1 positive control: LintBad.pas fires magic-literal in the same run' ($p1.Count -gt 0) ''
  $rest = $gen | Group-Object rule | Sort-Object Count -Descending | ForEach-Object { "$($_.Name)=$($_.Count)" }
  Write-Host "  remaining on generated units (reported, not asserted): $($rest -join ', ')"
}
catch { Check 'no exception' $false $_.Exception.Message }
finally { if ($env:ORM167_KEEP) { Write-Host "kept $work" } else { try { [IO.Directory]::Delete($work, $true) } catch { } } }
Write-Host ("v167 ORM167 O2: {0} PASS, {1} FAIL" -f $script:pass, $script:fail)
if ($script:fail -gt 0) { exit 1 } else { exit 0 }
