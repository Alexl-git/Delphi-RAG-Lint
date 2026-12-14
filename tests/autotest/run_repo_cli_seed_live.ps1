<#
  run_repo_cli_seed_live.ps1 -- `drag-lint repo seed-fb` / `refresh-schema` against a live
  Firebird (lane TTE, 1.52). SKIPs (exit 0, prints SKIP) unless $env:DL_TEST_FB_CONNECTION is
  set. Firebird is only READ.

  CASES
    S1  init, then seed-fb (no --apply = DRY RUN, 1.53) -> exit 0, "dry run", repository still 0 rows
    S2  seed-fb --apply                     -> exit 0, DL_FIELDS_INFO > 0, DL_DATASETS_INFO > 0, meta source_database set
    S3  seed-fb --apply again (not empty)     -> exit 1, counts unchanged
    S4  refresh-schema (dry run) -> exit 0, counts unchanged; refresh-schema --apply -> exit 0,
        the field count does not change (nothing new in the schema)
    S5  the stdout / stderr of every call never contains the Password value

  SET UP (live run): copy a Firebird 4 database to a private folder, start/keep a local FB4 server, then
    $env:DL_TEST_FB_CONNECTION = 'Database=localhost:<path-to-copy>.fdb;User_Name=<user>;Password=<pw>;DriverID=FB'
  and put the folder holding fbclient.dll (64-bit) on PATH. Never point it at a production database.
  Run: pwsh -File tests\autotest\run_repo_cli_seed_live.ps1 -Exe <drag-lint.exe>
#>
[CmdletBinding()]
param(
  [string]$Exe = ''
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
# No DL_TEST_FB_CONNECTION: use a SCRATCH database on a private embedded Firebird 4 (tests/autotest/lib/FirebirdScratch.ps1);
# SKIP only on a machine without any Firebird 4. Firebird is only READ either way.
$script:ScratchWork = $null
if ([string]::IsNullOrWhiteSpace($env:DL_TEST_FB_CONNECTION)) {
  . "$PSScriptRoot\lib\FirebirdScratch.ps1"
  $script:ScratchWork = Join-Path ([IO.Path]::GetTempPath()) ('dl-fbscratch-' + [guid]::NewGuid().ToString('N'))
  [IO.Directory]::CreateDirectory($script:ScratchWork) | Out-Null
  $env:DL_TEST_FB_CONNECTION = New-ScratchFbConnection $script:ScratchWork (Resolve-Path "$PSScriptRoot\..\..").Path
  if ([string]::IsNullOrWhiteSpace($env:DL_TEST_FB_CONNECTION)) { Write-Host 'SKIP live Firebird seed (DL_TEST_FB_CONNECTION not set and no Firebird 4 installed for an embedded scratch)'; exit 0 }
  $null = Register-EngineEvent -SourceIdentifier PowerShell.Exiting -MessageData $script:ScratchWork -Action { try { [IO.Directory]::Delete($Event.MessageData, $true) } catch { $null = $_ } }
}
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
. "$PSScriptRoot\lib\HermeticEngine.ps1"; $Exe = Get-HermeticEngine $Exe
$ErrorActionPreference = 'Continue'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  Write-Host ("[{0}] {1} {2}" -f (@('FAIL','PASS')[[int][bool]$ok]), $n, $d) -ForegroundColor (@('Red','Green')[[int][bool]$ok])
  if (-not $ok) { $script:Failed = $true }
}
$Work = Join-Path ([IO.Path]::GetTempPath()) ('dl-repo-live-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($Work) | Out-Null
function Run([string[]]$a) {
  $errFile = Join-Path $Work ('err-' + [guid]::NewGuid().ToString('N') + '.txt')
  $out = (& { $ErrorActionPreference = 'Continue'; $dlErrFile = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($errFile); [IO.File]::WriteAllText($dlErrFile, ''); & $Exe @a 2>&1 | ForEach-Object { if ($_ -is [Management.Automation.ErrorRecord]) { [IO.File]::AppendAllText($dlErrFile, "$_" + [Environment]::NewLine) } else { $_ } } }) -join "`n"
  $code = $LASTEXITCODE
  $err = if (Test-Path $errFile) { [IO.File]::ReadAllText($errFile) } else { '' }
  [pscustomobject]@{ Code = $code; Out = $out; Err = $err }
}
function Tables($repo) { $r = Run @('repo', 'info', '--json', '--repo', $repo); if ($r.Code -ne 0) { return $null }; ($r.Out | ConvertFrom-Json | ForEach-Object { $_ }).tables }
$repo = Join-Path $Work 'seed.dlrepo'
$cn = $env:DL_TEST_FB_CONNECTION
$pw = [regex]::Match($cn, '(?i)Password=([^;]*)').Groups[1].Value
$all = New-Object System.Text.StringBuilder
function Rec($r) { [void]$all.AppendLine($r.Out); [void]$all.AppendLine($r.Err); $r }
$r = Rec (Run @('repo', 'init', '--repo', $repo))
$r = Rec (Run @('repo', 'seed-fb', '--connection', $cn, '--repo', $repo))
Write-Host "  raw dry-run output:`n$($r.Out)"
Check 'S1 seed-fb --dry-run -> exit 0, nothing written' (($r.Code -eq 0) -and ($r.Out -match 'dry run') -and ((Tables $repo).DL_FIELDS_INFO -eq 0)) "exit=$($r.Code) err=$($r.Err.Trim())"
$r = Rec (Run @('repo', 'seed-fb', '--connection', $cn, '--repo', $repo, '--apply'))
$t = Tables $repo
$meta = (Run @('repo', 'info', '--json', '--repo', $repo)).Out | ConvertFrom-Json | ForEach-Object { $_ }
Check 'S2 seed-fb -> exit 0, fields + datasets filled, source_database set' (($r.Code -eq 0) -and ($t.DL_FIELDS_INFO -gt 0) -and ($t.DL_DATASETS_INFO -gt 0) -and ($meta.meta.source_database)) "exit=$($r.Code) err=$($r.Err.Trim())"
$r = Rec (Run @('repo', 'seed-fb', '--connection', $cn, '--repo', $repo, '--apply'))
Check 'S3 seed-fb on a filled repo -> exit 1, counts unchanged' (($r.Code -eq 1) -and ((Tables $repo).DL_FIELDS_INFO -eq $t.DL_FIELDS_INFO)) "exit=$($r.Code)"
$r = Rec (Run @('repo', 'refresh-schema', '--connection', $cn, '--repo', $repo))
Check 'S4 refresh-schema --dry-run -> exit 0, counts unchanged' (($r.Code -eq 0) -and ((Tables $repo).DL_FIELDS_INFO -eq $t.DL_FIELDS_INFO)) "exit=$($r.Code)"
$r = Rec (Run @('repo', 'refresh-schema', '--connection', $cn, '--repo', $repo, '--apply'))
Check 'S4b refresh-schema -> exit 0, field count unchanged' (($r.Code -eq 0) -and ((Tables $repo).DL_FIELDS_INFO -eq $t.DL_FIELDS_INFO)) "exit=$($r.Code)"
if ($pw) { Check 'S5 the password never appears in any output' (-not $all.ToString().Contains($pw)) } else { Write-Host 'S5 skipped: the connection string has no Password=' }
# 1.69 TEMPLEAK2 (INBOX-test-temp-dl-folder-leak): the work folder goes with the run.
foreach ($d in @($Work, $script:ScratchWork)) { if ($d -and (Test-Path -LiteralPath $d)) { try { [IO.Directory]::Delete($d, $true) } catch { Write-Host "NOTE work folder not deleted: $d" } } }
if ($script:Failed) { Write-Host 'REPO CLI SEED LIVE: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'REPO CLI SEED LIVE: PASS' -ForegroundColor Green
exit 0