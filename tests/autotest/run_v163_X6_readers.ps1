# dl:serial: may build V163FactReadersTests.exe with dcc64 when it is missing -- one dcc build at a time
<#
  run_v163_X6_readers.ps1 -- 1.63 EXT163-FACTS (CONTRACTS-163 C1, rule R1 b / c): one READER per new fact,
  each with a positive control (the same fixture WITHOUT the decisive line gives the other answer) and
  the pre-1.63 answer (DOUBT, never a proof).
    X6-1  MemberOnlyRead('Filtered')          x61: doubt (written at line 30); reads-only copy: proved
    X6-2  ParamAfterMarker(BuildKey, 'TABLE=') x62: proved 0, 'WHERE=' proved 1, BuildSql ' WHERE ' 1;
                                              copy with a non-literal format: doubt
    X6-3  MemberStringValues('Q.SQL.Text')    x63: doubt (lines 25/26 not foldable); copy without them:
                                              proved, the four folded texts in order
    X6-5  ArgCountAt(uArgCount.pas, 30, 5)    x65: proved 1; copy with `Q.Open;` there: proved 0;
                                              a position with no call: doubt
  Pre-1.63: (a) min-extractor 99.0.0 on the 1.63 DB -> doubt (the version gate); (b) with -OldExe <a
  1.61 / 1.62 engine> the same questions on ITS index -> doubt (no tables, read-only open).
  Lane mode: until EXT-PIN bumps DRAGLINT_EXTRACTOR_VERSION the lane engine stamps v=1.61.x, so the
  "proved" questions pass that stamp as min-extractor and the runner prints LANE MODE; after the
  bump they use the default (V163_FACTS_MIN_EXTRACTOR).
  Needs tests\V163FactReadersTests.exe (build\_build_v163_fact_readers_tests_local.bat). pwsh 7.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$OldExe = '', [string]$Reader = '', [switch]$KeepScratch)
if (-not $OldExe -and $env:DRAGLINT_OLD_EXE) { $OldExe = $(& "$PSScriptRoot\lib\OldEngineBelow.ps1" -Below '1.63.0') }   # v164 BATTFIX2: the battery's previous release is 1.63 now; these checks need a PRE-1.63 engine   # battery: INT sets DRAGLINT_OLD_EXE to a pre-1.63 engine (the battery passes no -OldExe)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if ($Reader -eq '') { $Reader = Join-Path $repo 'tests\V163FactReadersTests.exe' }
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
if (-not (Test-Path $Reader)) {
  # 1.64 TESTINFRA5c: build the reader exe when it is missing (untracked artefact) instead of failing for a state the battery cannot see.
  # At most 3 dcc machine-wide: counted before the build; a full box SKIPs (exit 77, a SKIP: line the battery prints) -- never a silent pass.
  $bat = Join-Path $repo 'build\_build_v163_fact_readers_tests_local.bat'
  if (-not (Test-Path $bat)) { Write-Host "no reader exe at $Reader and no build script $bat" -ForegroundColor Red; exit 2 }
  if (@(Get-Process dcc32, dcc64 -ErrorAction SilentlyContinue).Count -ge 3) { Write-Host 'SKIP: V163FactReadersTests.exe is not built and 3 dcc processes already run (machine-wide limit); build it with build\_build_v163_fact_readers_tests_local.bat'; exit 77 }
  $blog = Join-Path ([IO.Path]::GetTempPath()) "x6-readers-build-$PID.log"
  Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $bat + '" > "' + $blog + '" 2>&1"') -Wait -NoNewWindow
  $bl = Get-Content -LiteralPath $blog -Raw -ErrorAction SilentlyContinue
  if (($bl -notmatch 'BUILD_EXITCODE=0') -or ($bl -match '\[dcc\w*\] Error|: error ') -or -not (Test-Path $Reader)) { Write-Host "reader exe did not build (log: $blog)" -ForegroundColor Red; exit 2 }
}$work = V163-NewWork 'x6r'
$env:PATH = (Split-Path -Parent $Exe) + ';' + $env:PATH   # the reader exe loads sqlite3.dll from the engine folder

function Ask([string]$Db, [string]$Min, [string[]]$A) {
  $out = & { $ErrorActionPreference = 'Continue'; & $Reader $Db $Min @A 2>&1 }
  $line = "$(@($out) | Select-Object -Last 1)"
  $f = $line -split "`t"
  return [pscustomobject]@{ V = $f[0]; Val = $(if ($f.Count -gt 1) { $f[1] } else { '' }); Why = $(if ($f.Count -gt 2) { $f[2] } else { $line }) }
}
function Variant([string]$Fixture, [string]$File, [scriptblock]$Edit, [string]$Name) {
  $dir = Join-Path $work ($Name + '-src')
  Copy-Item -Recurse (Join-Path $repo "tests\fixtures\v163\$Fixture") $dir
  $p = Join-Path $dir $File
  $lines = [Collections.Generic.List[string]]([IO.File]::ReadAllLines($p))
  & $Edit $lines
  [IO.File]::WriteAllText($p, (($lines -join "`r`n") + "`r`n"))
  return V163-Index $Exe $dir $work $Name
}
function Stamp([string]$Db) {
  $r = V163-Sql $Exe $Db "SELECT value AS v FROM schema_meta WHERE key = 'indexer_fingerprint'"
  if (-not $r) { return '' }
  foreach ($limb in ("$($r[0].v)" -split ';')) { if ($limb -like 'v=*') { return $limb.Substring(2) } }
  return ''
}

try {
  $x61 = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v163\x61-member-mode') $work 'x61'
  $ver = Stamp $x61.Db
  $num = [version](($ver -split '-')[0])
  $min = '-'
  if ($num -lt [version]'1.63.0') { $min = $ver; Write-Host "LANE MODE: engine stamps v=$ver (< 1.63.0-alpha) -- proved questions use min-extractor $ver until EXT-PIN" -ForegroundColor Yellow }

  Write-Host 'X6-1 MemberOnlyRead'
  $a = Ask $x61.Db $min @('member', 'Filtered')
  V163-Check 'X6-1 x61 Filtered is written -> doubt' ($a.V -eq 'doubt' -and $a.Why -match 'write') "got=$($a.V) $($a.Why)"
  $ro = Variant 'x61-member-mode' 'uMode.pas' { param($l) foreach ($n in 39, 38, 37, 34, 33, 32, 31, 30) { $l.RemoveAt($n - 1) } } 'x61ro'
  $a = Ask $ro.Db $min @('member', 'Filtered')
  V163-Check 'X6-1 positive control: reads-only copy -> proved' ($a.V -eq 'proved') "got=$($a.V) $($a.Why)"

  Write-Host 'X6-2 ParamAfterMarker'
  $x62 = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v163\x62-concat') $work 'x62'
  $a = Ask $x62.Db $min @('param', 'BuildKey', 'TABLE=')
  V163-Check 'X6-2 BuildKey TABLE= -> parameter 0' ($a.V -eq 'proved' -and $a.Val -eq '0') "got=$($a.V)/$($a.Val) $($a.Why)"
  $a = Ask $x62.Db $min @('param', 'BuildKey', 'WHERE=')
  V163-Check 'X6-2 BuildKey WHERE= -> parameter 1' ($a.V -eq 'proved' -and $a.Val -eq '1') "got=$($a.V)/$($a.Val) $($a.Why)"
  $a = Ask $x62.Db $min @('param', 'BuildSql', ' WHERE ')
  V163-Check 'X6-2 BuildSql '' WHERE '' -> parameter 1' ($a.V -eq 'proved' -and $a.Val -eq '1') "got=$($a.V)/$($a.Val) $($a.Why)"
  $nf = Variant 'x62-concat' 'uConcat.pas' { param($l) $l[22] = '  Result := Format(T, [W]);' } 'x62nf'
  $a = Ask $nf.Db $min @('param', 'BuildKey', 'TABLE=')
  V163-Check 'X6-2 positive control: non-literal format -> doubt' ($a.V -eq 'doubt') "got=$($a.V)/$($a.Val) $($a.Why)"

  Write-Host 'X6-3 MemberStringValues'
  $x63 = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v163\x63-sql-text') $work 'x63'
  $a = Ask $x63.Db $min @('sqltext', 'Q.SQL.Text')
  V163-Check 'X6-3 x63 has unfoldable writes -> doubt' ($a.V -eq 'doubt' -and $a.Why -match ':25$') "got=$($a.V) $($a.Why)"
  $fo = Variant 'x63-sql-text' 'uSqlText.pas' { param($l) $l.RemoveAt(25); $l.RemoveAt(24) } 'x63fo'
  $a = Ask $fo.Db $min @('sqltext', 'Q.SQL.Text')
  $want = 'SELECT * FROM ORDERS|SELECT ID, NAME FROM CUSTOMER|SELECT ID, NAME FROM CUSTOMER WHERE ID = 1|SELECT A FROM ITEMS WHERE A > 0'
  V163-Check 'X6-3 positive control: foldable-only copy -> proved, four texts' ($a.V -eq 'proved' -and $a.Val -eq $want) "got=$($a.V)/$($a.Val)"

  Write-Host 'X6-5 ArgCountAt'
  $x65 = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v163\x65-argcount') $work 'x65'
  $a = Ask $x65.Db $min @('argcount', 'uArgCount.pas', '30', '5')
  V163-Check 'X6-5 Q.Open(sql) at 30:5 -> 1' ($a.V -eq 'proved' -and $a.Val -eq '1') "got=$($a.V)/$($a.Val) $($a.Why)"
  $a = Ask $x65.Db $min @('argcount', 'uArgCount.pas', '29', '3')
  V163-Check 'X6-5 negative: no call at 29:3 -> doubt (never 0)' ($a.V -eq 'doubt') "got=$($a.V)/$($a.Val)"
  $pl = Variant 'x65-argcount' 'uArgCount.pas' { param($l) $l[29] = '  Q.Open;' } 'x65pl'
  $a = Ask $pl.Db $min @('argcount', 'uArgCount.pas', '30', '5')
  V163-Check 'X6-5 positive control: `Q.Open;` at 30:5 -> 0' ($a.V -eq 'proved' -and $a.Val -eq '0') "got=$($a.V)/$($a.Val)"

  Write-Host 'pre-1.63 answers'
  $q = @(@($x61.Db, 'member', 'Filtered'), @($x62.Db, 'param', 'BuildKey', 'TABLE='), @($x63.Db, 'sqltext', 'Q.SQL.Text'), @($x65.Db, 'argcount', 'uArgCount.pas', '30', '5'))
  foreach ($one in $q) {
    $a = Ask $one[0] '99.0.0' @($one[1..($one.Count - 1)])
    V163-Check "pre-1.63 (version gate) $($one[1]) -> doubt" ($a.V -eq 'doubt' -and $a.Why -match 'pre-1.63') "got=$($a.V) $($a.Why)"
  }
  if ($OldExe -ne '') {
    $saved = $Exe; $Exe = $OldExe
    $o61 = V163-Index $OldExe (Join-Path $repo 'tests\fixtures\v163\x61-member-mode') $work 'o61'
    $o65 = V163-Index $OldExe (Join-Path $repo 'tests\fixtures\v163\x65-argcount') $work 'o65'
    $Exe = $saved
    foreach ($one in @(@($o61.Db, 'member', 'Filtered'), @($o65.Db, 'argcount', 'uArgCount.pas', '30', '5'))) {
      $a = Ask $one[0] '-' @($one[1..($one.Count - 1)])
      V163-Check "pre-1.63 (index of $(Split-Path -Leaf $OldExe) copy) $($one[1]) -> doubt" ($a.V -eq 'doubt' -and $a.Why -match 'pre-1.63') "got=$($a.V) $($a.Why)"
    }
  }
  else { Write-Host '  SKIP  pre-1.63 engine index (pass -OldExe <1.61/1.62 drag-lint.exe>)' -ForegroundColor Yellow }
}
finally { }
V163-Finish 'run_v163_X6_readers' $work -Keep:$KeepScratch
