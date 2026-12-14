#Requires -Version 7.3
<#
  run_v161_FIBINV.ps1 -- lane FIBINV (1.61): the FIB$ reader inventory, `repo fib-readers`.
  Part K: builds and runs tests\fieldrepo\FibReadersTests.dpr (classifier, grouping, text + JSON; no DB).
  Part R: indexes tests\fixtures\v161\FIBINV into a NEW temp DB with -Engine and runs the verb on it:
    R1 JSON: exactly the planted readers (TReaderA.LoadSql read, TReaderA.SaveSql write, PipeSpec pipe,
       GeneratorSql name, FailNoRow message, the DFM TableName name) and nothing from uFbClean / uFbMention;
    R2 --all adds uFbMention as mention;  R3 text summary line;  R4 --output writes the file, stdout empty;
    R5 the index DB size and mtime are unchanged by the verb (read-only);
    R6 no --db and no --project -> exit 2;  R7 a missing --db file -> exit 1.
  A missing toolchain or exe is a FAIL, never a skip. Exit 0 only when every part passes.
  Parameters: -Repo <root> (default: two levels above this script); -OutDir <dir> (default: a temp dir);
              -SkipBuild  run the test exe already in -OutDir;
              -Engine <drag-lint.exe> an engine that HAS the fib-readers sub-verb (default: lib\DefaultEngineExe.ps1).
#>
[CmdletBinding()]
param([string]$Repo = '', [string]$OutDir = '', [switch]$SkipBuild, [string]$Engine = '')
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
if (-not $Engine) { $Engine = $(& "$PSScriptRoot\lib\DefaultEngineExe.ps1") }
$ownOut = -not $OutDir
if (-not $OutDir) { $OutDir = Join-Path $env:TEMP "dl-fibinv-$PID" }
$ErrorActionPreference = 'Stop'
$script:Fails = 0
function Test-Case([string]$Name, [bool]$Cond, [string]$Detail = '') {
  if ($Cond) { Write-Host "  PASS $Name" } else { $script:Fails++; Write-Host "  FAIL $Name $Detail" -ForegroundColor Red }
}
Write-Host '== FIBINV FIB$ reader inventory ==' -ForegroundColor Cyan
New-Item -ItemType Directory -Path $OutDir -Force | Out-Null

# ---- Part K: unit tests ----
$bat = Join-Path $Repo 'build\_build_fieldrepo_fibreaders_tests_local.bat'
$bin = Join-Path $OutDir 'FibReadersTests.exe'
if (-not $SkipBuild) {
  $blog = Join-Path $OutDir 'build.log'
  $p = Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $bat + '" "' + $OutDir + '" > "' + $blog + '" 2>&1"') -PassThru -NoNewWindow; $null = $p.Handle
  try { $p.PriorityClass = 'BelowNormal' } catch { Write-Verbose 'priority not set' }
  $p.WaitForExit()
  $bl = Get-Content -LiteralPath $blog -Raw
  if (($bl -notmatch 'BUILD_EXITCODE=0') -or ($bl -match '\[dcc\w*\] Error|Error: E\d+')) {
    Write-Host "FIBINV: FAIL -- the test runner did not build (log: $blog)" -ForegroundColor Red; exit 1 }
}
if (-not (Test-Path -LiteralPath $bin)) { Write-Host "FIBINV: FAIL -- test exe not found: $bin" -ForegroundColor Red; exit 1 }
$klog = Join-Path $OutDir 'run.log'
& { $ErrorActionPreference = 'Continue'; & $bin *> $klog }
$kcode = $LASTEXITCODE
$ksum = Select-String -LiteralPath $klog -Pattern '^SUMMARY ' | Select-Object -Last 1
Select-String -LiteralPath $klog -Pattern '^FAIL' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
Test-Case 'K unit tests' (($kcode -eq 0) -and $ksum -and ($ksum.Line -match 'fail=0\b') -and ($ksum.Line -notmatch 'pass=0\b')) "$($ksum.Line)"

# ---- Part R: the verb on a real index of the fixture ----
if (-not (Test-Path -LiteralPath $Engine)) { Write-Host "FIBINV: FAIL -- engine not found: $Engine" -ForegroundColor Red; exit 1 }
$fixture = Join-Path $Repo 'tests\fixtures\v161\FIBINV'
$fxDb = Join-Path $OutDir 'fibinv-fixture.sqlite'
if (Test-Path -LiteralPath $fxDb) { [IO.File]::Delete($fxDb) }
& { $ErrorActionPreference = 'Continue'; & $Engine index $fixture --db $fxDb *> (Join-Path $OutDir 'index.log') }
if (($LASTEXITCODE -ne 0) -or -not (Test-Path -LiteralPath $fxDb)) { Write-Host "FIBINV: FAIL -- the fixture did not index (log: $OutDir\index.log)" -ForegroundColor Red; exit 1 }
$before = Get-Item -LiteralPath $fxDb; $sizeBefore = $before.Length; $timeBefore = $before.LastWriteTimeUtc

$json = & { $ErrorActionPreference = 'Continue'; & $Engine repo fib-readers --db $fxDb --json 2>$null }
$jcode = $LASTEXITCODE
$doc = $null; try { $doc = ($json -join "`n") | ConvertFrom-Json | ForEach-Object { $_ } } catch { $doc = $null }
Test-Case 'R1a exit 0 + JSON' (($jcode -eq 0) -and $doc) "exit=$jcode out=$json"
if ($doc) {
  $r = @($doc.readers)
  function Find-Reader([string]$Routine) { @($r | Where-Object { $_.routine -like "*$Routine" }) }
  $want = [ordered]@{ 'TReaderA.LoadSql' = 'read'; 'TReaderA.SaveSql' = 'write'; 'PipeSpec' = 'pipe';
                      'GeneratorSql' = 'name'; 'FailNoRow' = 'message' }
  foreach ($k in $want.Keys) {
    $hit = Find-Reader $k
    Test-Case "R1b $k is $($want[$k])" (($hit.Count -eq 1) -and (@($hit[0].classes) -join ',') -eq $want[$k]) (($hit | ConvertTo-Json -Compress -Depth 4))
  }
  $dfm = @($r | Where-Object { $_.file -like '*uFbForm.dfm' })
  Test-Case 'R1c DFM TableName is a name reader' (($dfm.Count -eq 1) -and ((@($dfm[0].classes) -join ',') -eq 'name') -and ((@($dfm[0].tables) -join ',') -eq 'FIB$FIELDS_INFO') -and ($dfm[0].routine -eq 'FbForm.tblFields.TableName'))(($dfm | ConvertTo-Json -Compress -Depth 4))
  Test-Case 'R1d nothing from uFbClean / uFbMention' (@($r | Where-Object { $_.file -match 'uFbClean|uFbMention' }).Count -eq 0)
  Test-Case 'R1e exactly 6 readers, not capped' (($r.Count -eq 6) -and ($doc.counts.readers -eq 6) -and (-not $doc.capped)) "count=$($r.Count)"
  Test-Case 'R1f tables of the write reader' ((@((Find-Reader 'TReaderA.SaveSql')[0].tables) -join ',') -eq 'FIB$FIELDS_INFO')
}
$allJson = & { $ErrorActionPreference = 'Continue'; & $Engine repo fib-readers --db $fxDb --json --all 2>$null }
$all = $null; try { $all = ($allJson -join "`n") | ConvertFrom-Json | ForEach-Object { $_ } } catch { $all = $null }
$men = @($all.readers | Where-Object { $_.file -like '*uFbMention.pas' })
Test-Case 'R2 --all adds the mention' ($all -and ($men.Count -eq 1) -and ((@($men[0].classes) -join ',') -eq 'mention')) "$allJson"

$text = @(& { $ErrorActionPreference = 'Continue'; & $Engine repo fib-readers --db $fxDb 2>$null })
Test-Case 'R3 text summary' (($LASTEXITCODE -eq 0) -and ($text -contains 'readers: 6 (write 1, read 1, pipe 1, name 2, message 1, mention 0)')) ($text -join ' | ')

$outFile = Join-Path $OutDir 'report.txt'
if (Test-Path -LiteralPath $outFile) { [IO.File]::Delete($outFile) }
$quiet = @(& { $ErrorActionPreference = 'Continue'; & $Engine repo fib-readers --db $fxDb --output $outFile 2>$null })
Test-Case 'R4 --output writes the file' (($LASTEXITCODE -eq 0) -and ($quiet.Count -eq 0) -and (Test-Path -LiteralPath $outFile) -and ((Get-Content -LiteralPath $outFile) -contains 'readers: 6 (write 1, read 1, pipe 1, name 2, message 1, mention 0)'))

$after = Get-Item -LiteralPath $fxDb
Test-Case 'R5 index unchanged (size + mtime)' (($after.Length -eq $sizeBefore) -and ($after.LastWriteTimeUtc -eq $timeBefore)) "$sizeBefore/$($after.Length) $timeBefore/$($after.LastWriteTimeUtc)"

& { $ErrorActionPreference = 'Continue'; & $Engine repo fib-readers *> $null }
Test-Case 'R6 no --db / --project -> exit 2' ($LASTEXITCODE -eq 2) "exit=$LASTEXITCODE"
& { $ErrorActionPreference = 'Continue'; & $Engine repo fib-readers --db (Join-Path $OutDir 'missing.sqlite') *> $null }
Test-Case 'R7 missing --db file -> exit 1' ($LASTEXITCODE -eq 1) "exit=$LASTEXITCODE"

if ($script:Fails -gt 0) { Write-Host "FIBINV: FAIL ($script:Fails)" -ForegroundColor Red; exit 1 }
# 1.69 TEMPLEAK2 (INBOX-test-temp-dl-folder-leak): a passing run takes its default work folder with it (a failing run keeps it for diagnosis).
if ($ownOut) { try { [IO.Directory]::Delete($OutDir, $true) } catch { Write-Host "NOTE work folder not deleted: $OutDir" } }
Write-Host 'FIBINV: PASS' -ForegroundColor Green
exit 0
