# positive-control: used-as-enum
<#
  run_v164_enumcand.ps1 -- 1.64 lane ENUMCAND (PLAN-163 addendum E1 + E5, ORM3 enum tools) on
  tests\fixtures\v164\enumcand.

  E5 RULE used-as-enum (hint, OFF by default): a fixture line that must report carries
    "// FIRE used-as-enum"; every other line must stay silent. EnumPos.pas holds the positive controls
    (a dataset field by FieldByName / ['X'] / [1] in [..], a persistent TField in a case, a string field),
    EnumNeg.pas the near misses (count, free text, compare with a variable, 0/1 flag, arithmetic, call
    results, one literal, case range, values beyond a byte). Default OFF and the catalog row are checked.
  E1 VERB repo enum-candidates: (a) code sites + (b) the DFM value list of EnumPos.dfm, JSON and text,
    --fields; (c)+(d) with a private embedded Firebird 4 (lib\FirebirdEmbed.ps1, a database the test
    creates): column type from RDB$ metadata, distinct values + counts, NULLs, the out-of-set value, and a
    refused connection key. The Firebird section is the only allowed SKIP, and only without Firebird 4.
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -WorkDir.
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v164-enumcand-$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$saved = @($env:FIREBIRD, $env:PATH)
try {
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib\FirebirdEmbed.ps1')
$script:Failed = $false
$script:Checks = 0
function Check($n, $ok, $d = '') {
  $script:Checks++
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $(if ($ok) { '' } else { $d })) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v164\enumcand").Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Src = Join-Path $WorkDir 'src'
New-Item -ItemType Directory $Src | Out-Null
Copy-Item "$Fix\*" $Src
$Db = Join-Path $WorkDir 'p.sqlite'
$Cfg = Join-Path $WorkDir 'cfg.json'
[IO.File]::WriteAllText($Cfg, '{}', [Text.Encoding]::ASCII)
& { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db 2>&1 | ForEach-Object { "$_" } } | Out-Null
$Rule = 'used-as-enum'

function Get-Raw([string[]]$Argv) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @Argv 2>$null }
  return (($raw | Where-Object { $_ -is [string] }) -join "`n")
}
function Get-Lint([string[]]$Argv) {
  $txt = Get-Raw ($Argv + @('--json'))
  $i = $txt.IndexOf('['); if ($i -lt 0) { return @() }
  return ,@($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ })
}
function RuleOf($f) { if ($f.rule_id) { $f.rule_id } else { $f.rule } }
function Short($f) { $p = if ($f.file_path) { $f.file_path } elseif ($f.path) { $f.path } else { $f.file }; "{0}:{1} {2}" -f (Split-Path $p -Leaf), $f.start_line, (RuleOf $f) }

Write-Host 'E5 THE RULE used-as-enum' -ForegroundColor Cyan
$want = @(Get-ChildItem $Src -Filter *.pas | ForEach-Object { $f = $_; $n = 0
  [IO.File]::ReadAllLines($f.FullName) | ForEach-Object { $n++; if ($_ -match "// FIRE $Rule\b") { "{0}:{1} {2}" -f $f.Name, $n, $Rule } } })
$found = Get-Lint @('lint-all', '--db', $Db, '--config', $Cfg, '--rule', $Rule)
$got = @($found | ForEach-Object { Short $_ })
Check "$Rule has firing controls (3)" ($want.Count -eq 3) "($($want.Count))"
foreach ($w in $want) { Check "fires $w" ($got -contains $w) "(got: $($got -join ', '))" }
$extra = @($got | Where-Object { $want -notcontains $_ })
Check "$Rule is silent elsewhere (EnumNeg near misses included)" ($extra.Count -eq 0) ($extra -join ', ')
$st = @($found | Where-Object { $_.message -match 'STATUS' }) | Select-Object -First 1
Check "E5-M the STATUS finding names the closed set 'A', 'R', 'X' and the column" (($null -ne $st) -and ($st.message -match "'A', 'R', 'X'") -and ($st.message -match 'column STATUS: D_BYTETAG') -and ($st.severity -eq 'hint')) "($($st | ConvertTo-Json -Compress))"
$cl = @($found | Where-Object { $_.message -match "'OP', 'CL'" }).Count
Check "E5-C a #67'L' char-code literal counts as 'CL'" ($cl -eq 1) "($cl)"
$one = Get-Lint @('lint', (Join-Path $Src 'EnumPos.pas'), '--db', $Db, '--config', $Cfg, '--rule', $Rule)
Check 'E5-L lint <file> --rule reports the same three' (@($one | Where-Object { (RuleOf $_) -eq $Rule }).Count -eq 3) "($(@($one).Count))"

Write-Host 'E5 DEFAULT OFF + CATALOG' -ForegroundColor Cyan
$all = Get-Lint @('lint-all', '--db', $Db, '--config', $Cfg)
$leak = @($all | Where-Object { (RuleOf $_) -eq $Rule })
Check "$Rule does not fire without --rule / --enable (the plain run did report other rules)" (($leak.Count -eq 0) -and (@($all).Count -gt 0)) "($(@($all).Count) findings, $($leak.Count) leaked)"
$cat = (Get-Raw @('rules', '--json')) | ConvertFrom-Json | ForEach-Object { $_ }
$row = @($cat.rules | Where-Object { $_.id -eq $Rule })
Check "rules lists $Rule as a refactoring hint, OFF by default" (($row.Count -eq 1) -and ($row[0].category -eq 'refactoring') -and ($row[0].default_severity -eq 'hint') -and (-not $row[0].default_enabled)) "($($row | ConvertTo-Json -Compress))"

Write-Host 'E1 repo enum-candidates (code + DFM)' -ForegroundColor Cyan
$j = $null; try { $j = (Get-Raw @('repo', 'enum-candidates', '--db', $Db, '--json')) | ConvertFrom-Json | ForEach-Object { $_ } } catch { $j = $null }
Check 'E1-0 --json answers, format enum-candidates/1, 2 units scanned' (($null -ne $j) -and ($j.format -eq 'enum-candidates/1') -and ($j.units -eq 2)) "($($j | ConvertTo-Json -Compress -Depth 2))"
$ids = if ($null -ne $j) { @($j.candidates | ForEach-Object { $_.identity }) } else { @() }
$status = if ($null -ne $j) { @($j.candidates | Where-Object { $_.identity -eq 'FIELD:STATUS' }) | Select-Object -First 1 } else { $null }
Check 'E1-1 FIELD:STATUS is HIGH with values A, R, X (code + dfm + name)' (($null -ne $status) -and ($status.confidence -eq 'high') -and (($status.values -join ',') -eq 'A,R,X') -and ($status.literalKind -eq 'text') -and ($status.sites.Count -eq 5)) "($($status | ConvertTo-Json -Compress -Depth 4))"
$dl = if ($null -ne $status) { @($status.dfm) | Select-Object -First 1 } else { $null }
Check 'E1-2 its DFM list: rgStatus TDBRadioGroup, values A,R,X, captions Active,Retired,Expired' (($null -ne $dl) -and ($dl.component -eq 'rgStatus') -and (($dl.values -join ',') -eq 'A,R,X') -and (($dl.captions -join ',') -eq 'Active,Retired,Expired')) "($($dl | ConvertTo-Json -Compress))"
$kind = if ($null -ne $j) { @($j.candidates | Where-Object { $_.identity -eq 'FIELD:KIND' }) | Select-Object -First 1 } else { $null }
Check 'E1-3 FIELD:KIND (persistent QKIND through its DFM FieldName): integer 1,2,3,4' (($null -ne $kind) -and ($kind.literalKind -eq 'integer') -and (($kind.codeValues -join ',') -eq '1,2,3,4')) "($($kind | ConvertTo-Json -Compress -Depth 3))"
$mode = if ($null -ne $j) { @($j.candidates | Where-Object { $_.identity -match 'FMode$' }) | Select-Object -First 1 } else { $null }
Check 'E1-4 the field FMode (resolved symbol) with OP, CL' (($null -ne $mode) -and ($mode.identity -like 'SYM:*') -and (($mode.codeValues -join ',') -eq 'OP,CL')) "(ids: $($ids -join ', '))"
$bad = @($ids | Where-Object { $_ -match '(FCount|FName|FCode|FFlag|FLevel|FBig|AOther)$' })
Check 'E1-5 no near miss of EnumNeg is a candidate' ($bad.Count -eq 0) ($bad -join ', ')
$jf = $null; try { $jf = (Get-Raw @('repo', 'enum-candidates', '--db', $Db, '--fields', 'kind', '--json')) | ConvertFrom-Json | ForEach-Object { $_ } } catch { $jf = $null }
Check 'E1-6 --fields kind keeps exactly FIELD:KIND' (($null -ne $jf) -and (@($jf.candidates).Count -eq 1) -and ($jf.candidates[0].identity -eq 'FIELD:KIND')) "($(@($jf.candidates | ForEach-Object { $_.identity }) -join ', '))"
$txt = Get-Raw @('repo', 'enum-candidates', '--db', $Db)
Check 'E1-7 text: HIGH line for FIELD:STATUS and the dfm line' (($txt -match "HIGH\s+FIELD:STATUS\s+values 'A', 'R', 'X'") -and ($txt -match 'dfm .*EnumPos\.dfm:\d+ rgStatus: TDBRadioGroup A, R, X')) "($txt)"
$rc = & { $ErrorActionPreference = 'Continue'; & $Exe repo enum-candidates --db (Join-Path $WorkDir 'none.sqlite') 2>&1 | Out-Null; $LASTEXITCODE }
Check 'E1-8 a missing index is exit 1' ($rc -eq 1) "(rc $rc)"

Write-Host 'INT-FIX-A single-value candidates and --repo' -ForegroundColor Cyan
$only = if ($null -ne $j) { @($j.candidates | Where-Object { $_.identity -eq 'FIELD:ONLY_CODE' }) } else { @() }
Check 'E1-9 a one-value candidate (FIELD:ONLY_CODE, one DFM value Y) is dropped: an enum needs 2 distinct values' ($null -ne $j -and $only.Count -eq 0) "($($only | ConvertTo-Json -Compress -Depth 3))"
Check 'E1-9c control: the two-value candidates are still there (STATUS, KIND)' (($null -ne $status) -and ($null -ne $kind))
$repoFile = Join-Path $WorkDir 'r.dlrepo'
$ddl = Join-Path $WorkDir 's.sql'
[IO.File]::WriteAllText($ddl, "CREATE TABLE ORDERS (ID INTEGER NOT NULL PRIMARY KEY, STATUS CHAR(1), KIND SMALLINT);`r`n", [Text.Encoding]::ASCII)
$null = Get-Raw @('repo', 'init', '--repo', $repoFile)
$null = Get-Raw @('repo', 'seed-fb', '--ddl', $ddl, '--repo', $repoFile, '--apply')
$errR = & { $ErrorActionPreference = 'Continue'; & $Exe repo enum-candidates --db $Db --repo $repoFile --json 2>&1 | ForEach-Object { "$_" } }
$rcR = $LASTEXITCODE
$jr = $null; try { $jr = (($errR | Where-Object { $_ -notmatch '^\(loaded' }) -join "`n") | ConvertFrom-Json | ForEach-Object { $_ } } catch { $jr = $null }
Check 'E1-10 --repo <x.dlrepo> reads the boolean ISENUM column: exit 0, valid JSON' (($rcR -eq 0) -and ($null -ne $jr) -and ($jr.format -eq 'enum-candidates/1')) "(rc $rcR) $($errR -join ' ')"
$sr = if ($null -ne $jr) { @($jr.candidates | Where-Object { $_.identity -eq 'FIELD:STATUS' }) | Select-Object -First 1 } else { $null }
$cr = if ($null -ne $sr) { @($sr.columns | Where-Object { $_.table -eq 'ORDERS' }) | Select-Object -First 1 } else { $null }
Check 'E1-11 the repository column type reaches the candidate: ORDERS CHAR(1), not ISENUM yet' (($null -ne $cr) -and ($cr.sqlType -eq 'CHAR(1)') -and (-not $cr.isEnum)) "($($cr | ConvertTo-Json -Compress -Depth 3))"
Write-Host 'E1 repo enum-candidates --connection (embedded Firebird 4)' -ForegroundColor Cyan
$embed = New-FirebirdEmbed (Join-Path $WorkDir 'fb')
if (-not $embed) {
  Write-Host '  [SKIP] no Firebird 4 installed: the database section did not run' -ForegroundColor Yellow
} else {
  $env:FIREBIRD = $embed
  $env:PATH = "$embed;$($saved[1])"
  $fdb = Join-Path $WorkDir 'enum.fdb'
  $sql = Join-Path $WorkDir 'make.sql'
  $rows = @("(1,'A',1)", "(2,'A',1)", "(3,'A',2)", "(4,'R',3)", "(5,'R',3)", "(6,'X',4)", "(7,'Z',4)", "(8,NULL,1)") |
    ForEach-Object { "INSERT INTO ORDERS (ID, STATUS, KIND) VALUES $_;" }
  $script = @("SET SQL DIALECT 3;", "CREATE DATABASE '$fdb' USER 'SYSDBA' PASSWORD 'masterkey' DEFAULT CHARACTER SET UTF8;",
    'CREATE TABLE ORDERS (ID INTEGER NOT NULL PRIMARY KEY, STATUS CHAR(1), KIND SMALLINT, NOTE VARCHAR(40));') + $rows + @('COMMIT;')
  [IO.File]::WriteAllText($sql, ($script -join "`r`n") + "`r`n", [Text.Encoding]::ASCII)
  & { $ErrorActionPreference = 'Continue'; & (Join-Path $embed 'isql.exe') -q -i $sql 2>&1 | Out-Null }
  Check 'E1-D0 the test database was created' (Test-Path $fdb)
  $conn = "Database=$fdb;User_Name=SYSDBA;Password=masterkey;CharacterSet=UTF8"
  $jd = $null; try { $jd = (Get-Raw @('repo', 'enum-candidates', '--db', $Db, '--connection', $conn, '--json')) | ConvertFrom-Json | ForEach-Object { $_ } } catch { $jd = $null }
  $s2 = if ($null -ne $jd) { @($jd.candidates | Where-Object { $_.identity -eq 'FIELD:STATUS' }) | Select-Object -First 1 } else { $null }
  $col = if ($null -ne $s2) { @($s2.columns | Where-Object { $_.table -eq 'ORDERS' }) | Select-Object -First 1 } else { $null }
  Check 'E1-D1 STATUS column ORDERS CHAR(1) from the database' (($null -ne $col) -and ($col.sqlType -eq 'CHAR(1)') -and ($col.source -eq 'database') -and $col.dbChecked) "($($col | ConvertTo-Json -Compress -Depth 3))"
  $vals = if ($null -ne $col) { (@($col.dbValues | ForEach-Object { "$($_.value)=$($_.count)" }) -join ' ') } else { '' }
  Check 'E1-D2 distinct values most rows first: A=3 R=2 X=1 Z=1, NULL=1' (($vals -eq 'A=3 R=2 X=1 Z=1') -and ($col.dbNulls -eq 1)) "($vals; nulls $($col.dbNulls))"
  $oos = if ($null -ne $col) { (@($col.outOfSet | ForEach-Object { "$($_.value)=$($_.count)" }) -join ' ') } else { '' }
  Check 'E1-D3 the value outside the code / DFM set is reported: Z=1' ($oos -eq 'Z=1') "($oos)"
  Check 'E1-D4 type + db evidence raise the score above the code-only run' (($null -ne $s2) -and ($null -ne $status) -and ($s2.score -gt $status.score)) "($($s2.score) vs $($status.score))"
  $k2 = if ($null -ne $jd) { @($jd.candidates | Where-Object { $_.identity -eq 'FIELD:KIND' }) | Select-Object -First 1 } else { $null }
  $kc = if ($null -ne $k2) { @($k2.columns | Where-Object { $_.table -eq 'ORDERS' }) | Select-Object -First 1 } else { $null }
  Check 'E1-D5 KIND column SMALLINT, values 1..4, nothing out of set' (($null -ne $kc) -and ($kc.sqlType -eq 'SMALLINT') -and (@($kc.dbValues).Count -eq 4) -and (@($kc.outOfSet).Count -eq 0)) "($($kc | ConvertTo-Json -Compress -Depth 3))"
  $td = Get-Raw @('repo', 'enum-candidates', '--db', $Db, '--connection', $conn, '--fields', 'STATUS')
  Check 'E1-D6 text names the out-of-set value' ($td -match "OUT OF SET 'Z'=1") "($td)"
  $rcBad = & { $ErrorActionPreference = 'Continue'; & $Exe repo enum-candidates --db $Db --connection "Database=$fdb;CreateDatabase=Yes" 2>&1 | Out-Null; $LASTEXITCODE }
  Check 'E1-D7 a refused connection key (CreateDatabase) is exit 1 and opens nothing' ($rcBad -eq 1) "(rc $rcBad)"
  $rows2 = & { $ErrorActionPreference = 'Continue'; "SELECT COUNT(*) FROM ORDERS;" | & (Join-Path $embed 'isql.exe') -q -u SYSDBA -p masterkey $fdb 2>&1 | Out-String }
  Check 'E1-D8 the database still holds its 8 rows (read-only run)' ($rows2 -match '\b8\b') "($rows2)"
}

if ($script:Failed) { Write-Host ("FAIL ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("PASS ({0} checks)" -f $script:Checks) -ForegroundColor Green
exit 0
} finally {
  $env:FIREBIRD = $saved[0]
  $env:PATH = $saved[1]
  if (($WorkDir -like "$env:TEMP\drag-lint-v164-enumcand-$PID*") -and (Test-Path -LiteralPath $WorkDir)) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { Write-Host "note: scratch folder kept: $WorkDir" } }
}
