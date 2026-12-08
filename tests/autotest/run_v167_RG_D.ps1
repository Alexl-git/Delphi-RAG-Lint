#Requires -Version 7.3
<#
  run_v167_RG_D.ps1 -- lane v167 RG-D: database regeneration (repo regen-plan / regen-build / regen-verify) is a PUBLIC
  verb set (owner "RG public yes", 2026-12-04). Two sections:

  P  the public surface (no Firebird): the three --help lines are there and none says "internal"; the regen-build line
     says the swap stays an owner step; the registry entry repo-regen-db is status shipped with questions / access;
     README.md and docs\AI-USAGE.md carry the verbs without "(internal)" / "experimental" and list regen-build among the
     repo subs; the wiki page is not marked internal.
  L  live, on a PRIVATE embedded Firebird 4 (lib\FirebirdEmbed.ps1; Providers = Engine13, local files only):
       L1 POSITIVE CONTROL: a plan from a small DDL (seed-fb --ddl) builds a NEW file A (--apply, exit 0); isql then
          puts 2 + 2 rows into it -- A plays the live database
       L3 dry run of a plan whose source is A: exit 0, "DRY RUN", the target is NOT created
       L4 --apply onto a NEW file C: exit 0, verified 0 findings, and the owner's next steps are printed (backup,
          regen-verify --for-swap) with "never replaces"
       L5 refusal: --target = the source A                      -> exit 2
       L6 refusal: --target = an EXISTING copy B of A           -> exit 2, "exists"
       L7 refusal: --discard of the built and verified C        -> exit 2, C still there
       L8 refusal: regen-verify --for-swap without a backup     -> exit 2, a reason naming the backup
       L9 POSITIVE CONTROL: --for-swap with a verified backup   -> exit 0, the SWAP CARD printed
       L10 --apply --json onto a NEW file D: stdout is ONE JSON object (the next steps do not break --json)
     Every refusal leaves the database it named byte-identical (sha256; Firebird rewrites the header page of any file it
     attaches, so bytes are compared only across steps that must not open the file); B is never opened at all; at the
     end A, B, C and D are still at their names and no *pre-regen* file exists: no verb renamed or replaced a database.

  The runner fails when fewer checks ran than expected, so a section that stops checking cannot pass. A machine without
  Firebird 4 runs section P only and exits 77 (SKIP) for L.
  Usage: pwsh -File tests\autotest\run_v167_RG_D.ps1 [-Exe <drag-lint.exe>] [-Repo <repo root>]
#>
[CmdletBinding()]
param([string]$Exe = '',
      [string]$Repo = '',
      [string]$WorkDir = '')
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }
if (-not $WorkDir) { $WorkDir = Join-Path ([IO.Path]::GetTempPath()) ('drag-lint-v167-rgd-' + [guid]::NewGuid().ToString('N')) }
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\g8-common.ps1"
. (Join-Path $PSScriptRoot 'lib\FirebirdEmbed.ps1')
Write-Host '== v167 RG-D: database regeneration is public ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "V167 RG-D: FAIL -- exe not found: $Exe" -ForegroundColor Red; exit 1 }
$script:Checks = 0
function Test-Step([string]$Name, [bool]$Ok, [string]$Detail = '') { $script:Checks++; Check $Name $Ok $Detail }
function Invoke-Dl([string[]]$DlArgs) {
  $o = & { $ErrorActionPreference = 'Continue'; & $Exe @DlArgs 2>&1 | ForEach-Object { "$_" } }
  return [pscustomobject]@{ Code = $LASTEXITCODE; Text = ($o -join "`n") }
}
function Invoke-DlStdout([string[]]$DlArgs) {
  $o = & { $ErrorActionPreference = 'Continue'; & $Exe @DlArgs 2>$null | ForEach-Object { "$_" } }
  return [pscustomobject]@{ Code = $LASTEXITCODE; Text = ($o -join "`n") }
}
function Get-Sha([string]$Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }

# ---------------------------------------------------------------- P: the public surface
$subs = @('regen-plan', 'regen-verify', 'regen-build')
$help = (Invoke-DlStdout @('--help')).Text -split "`n"
foreach ($s in $subs) {
  $lines = @($help | Where-Object { $_ -match "drag-lint repo $s\b" })
  Test-Step "P1 --help lists repo $s" ($lines.Count -ge 1) "($($lines.Count) line(s))"
  $bad = @($lines | Where-Object { $_ -match '\binternal\b|experimental' })
  Test-Step "P2 --help line of repo $s does not say internal / experimental" (($lines.Count -ge 1) -and ($bad.Count -eq 0)) "($($bad.Count) such line(s))"
}
$build = @($help | Where-Object { $_ -match 'drag-lint repo regen-build\b' }) -join ' '
Test-Step 'P3 --help regen-build: never replaces a database, the swap stays an owner step' `
  (($build -match 'never replaces') -and ($build -match 'owner step'))
$entryPath = Join-Path $Repo 'features\entries\repo-regen-db.json'
$entry = Get-Content -LiteralPath $entryPath -Raw | ConvertFrom-Json | ForEach-Object { $_ }
Test-Step 'P4 registry repo-regen-db: status shipped' ($entry.status -eq 'shipped') "(status $($entry.status))"
Test-Step 'P5 registry repo-regen-db: questions and access present' ((@($entry.questions).Count -ge 3) -and ($entry.access -eq 'cli-only'))
foreach ($doc in @('README.md', 'docs\AI-USAGE.md')) {
  $text = Get-Content -LiteralPath (Join-Path $Repo $doc)
  $regenLines = @($text | Where-Object { $_ -match 'regen-(plan|build|verify)' })
  $stale = @($regenLines | Where-Object { $_ -match '\(internal\)|internal,|experimental: plan' })
  Test-Step "P6 $doc names the regen verbs without (internal) / experimental" (($regenLines.Count -ge 1) -and ($stale.Count -eq 0)) "($($stale.Count) stale line(s))"
  $subList = @($text | Where-Object { $_ -match '^\| `repo( <sub>)?` \|' } | Where-Object { $_ -match '`regen-plan`' })
  Test-Step "P7 $doc lists regen-build among the repo subs" (@($subList | Where-Object { $_ -match '`regen-build`' }).Count -ge 1)
}
$wiki = Get-Content -LiteralPath (Join-Path $Repo 'docs\wiki\repo-regen-db.md') -Raw
Test-Step 'P8 wiki repo-regen-db: not marked internal, says drag-lint never replaces a live database' `
  (($wiki -notmatch 'Status: \*\*internal') -and ($wiki -match 'never replaces a live database'))

# ---------------------------------------------------------------- L: live, embedded Firebird 4
$expected = 38
New-Item -ItemType Directory -Force $WorkDir | Out-Null
$saved = $env:FIREBIRD
$skipLive = $false
try {
  $embed = New-FirebirdEmbed (Join-Path $WorkDir 'fb')
  if (-not $embed) { Write-Host 'SKIP: no Firebird 4 client on this machine (section L)'; $skipLive = $true }
  else {
    $env:FIREBIRD = $embed
    # seed-fb --ddl reads ';'-terminated DDL (the '^'-separated regen\verify\source.sql is the Delphi tests' format)
    $ddl = Join-Path $WorkDir 'source.sql'
    [IO.File]::WriteAllText($ddl, ((
      'CREATE DOMAIN D_CODE AS VARCHAR(20) CHARACTER SET UTF8 NOT NULL;',
      'CREATE SEQUENCE G_ORD;',
      'CREATE TABLE CUSTOMER (ID INTEGER NOT NULL, CODE D_CODE, NAME VARCHAR(40) CHARACTER SET UTF8, CONSTRAINT PK_CUSTOMER PRIMARY KEY (ID));',
      'CREATE TABLE ORD (ID BIGINT NOT NULL, CUST_ID INTEGER, QTY SMALLINT DEFAULT 0 NOT NULL, PRICE NUMERIC(9,2), CONSTRAINT PK_ORD PRIMARY KEY (ID), CONSTRAINT FK_ORD_CUST FOREIGN KEY (CUST_ID) REFERENCES CUSTOMER (ID));',
      'CREATE INDEX IX_ORD_QTY ON ORD (QTY);') -join "`r`n") + "`r`n", [Text.Encoding]::ASCII)
    $isql = Join-Path $embed 'isql.exe'
    function Invoke-Isql([string]$Db, [string]$Sql) {
      $f = Join-Path $WorkDir ('isql-' + [guid]::NewGuid().ToString('N') + '.sql')
      [IO.File]::WriteAllText($f, $Sql, [Text.Encoding]::ASCII)
      $o = & { $ErrorActionPreference = 'Continue'; & $isql -q -user SYSDBA -password masterkey -i $f $Db 2>&1 | ForEach-Object { "$_" } }
      return [pscustomobject]@{ Code = $LASTEXITCODE; Text = ($o -join "`n") }
    }
    function Conn([string]$File) { "Database=$File;User_Name=SYSDBA;Password=masterkey" }
    $a = Join-Path $WorkDir 'live-a.fdb'
    $b = Join-Path $WorkDir 'live-b.fdb'
    $c = Join-Path $WorkDir 'regen-c.fdb'
    $d = Join-Path $WorkDir 'regen-d.fdb'
    $r0 = Join-Path $WorkDir 'r0.dlrepo'
    $r1 = Join-Path $WorkDir 'r1.dlrepo'
    $p0 = Join-Path $WorkDir 'plan0'
    $p1 = Join-Path $WorkDir 'plan1'
    Test-Step 'L0 repo init + seed-fb --ddl + regen-plan (no source)' `
      ((((Invoke-Dl @('repo', 'init', '--repo', $r0)).Code -eq 0) -and
        ((Invoke-Dl @('repo', 'seed-fb', '--repo', $r0, '--ddl', $ddl, '--apply')).Code -eq 0) -and
        ((Invoke-Dl @('repo', 'regen-plan', '--repo', $r0, '--output', $p0)).Code -eq 0)))
    $l1 = Invoke-Dl @('repo', 'regen-build', '--plan-dir', $p0, '--target', (Conn $a), '--apply')
    Test-Step 'L1 POSITIVE CONTROL: --apply builds a NEW file (exit 0)' (($l1.Code -eq 0) -and (Test-Path -LiteralPath $a)) "(exit $($l1.Code))"
    if (($l1.Code -ne 0) -or -not (Test-Path -LiteralPath $a)) { Write-Host $l1.Text; throw 'L1 built nothing: the live section cannot continue' }
    $ins = Invoke-Isql $a ("INSERT INTO CUSTOMER VALUES (1, 'C1', 'Alice');`r`nINSERT INTO CUSTOMER VALUES (2, 'C2', 'Bob');`r`n" +
      "INSERT INTO ORD VALUES (10, 1, 3, 9.50);`r`nINSERT INTO ORD VALUES (11, 2, 1, 1.25);`r`nCOMMIT;`r`n")
    if ($ins.Code -ne 0) { Write-Host $ins.Text; throw 'isql could not fill A: the live section cannot continue' }
    Copy-Item -LiteralPath $a -Destination $b
    $shaB = Get-Sha $b   # B is never opened by anything below: every byte must stay
    Test-Step 'L2 seed a repository from A + regen-plan --source A' `
      ((((Invoke-Dl @('repo', 'init', '--repo', $r1)).Code -eq 0) -and
        ((Invoke-Dl @('repo', 'seed-fb', '--repo', $r1, '--connection', (Conn $a), '--apply')).Code -eq 0) -and
        ((Invoke-Dl @('repo', 'regen-plan', '--repo', $r1, '--source', (Conn $a), '--output', $p1)).Code -eq 0)))
    # Firebird rewrites the header page (transaction counters) of any file it attaches, even read only, so the source's
    # bytes are compared only across steps that must not open it at all: the refusals.
    $l3 = Invoke-Dl @('repo', 'regen-build', '--plan-dir', $p1, '--source', (Conn $a), '--target', (Conn $c))
    Test-Step 'L3 dry run: exit 0 and says DRY RUN' (($l3.Code -eq 0) -and ($l3.Text -match 'DRY RUN')) "(exit $($l3.Code))"
    Test-Step 'L3 dry run: the target was NOT created' (-not (Test-Path -LiteralPath $c))
    $l4 = Invoke-Dl @('repo', 'regen-build', '--plan-dir', $p1, '--source', (Conn $a), '--target', (Conn $c), '--apply')
    Test-Step 'L4 --apply onto a NEW file: exit 0, created' (($l4.Code -eq 0) -and (Test-Path -LiteralPath $c)) "(exit $($l4.Code))"
    Test-Step 'L4 --apply: verified with 0 findings' ($l4.Text -match 'VERIFIED 0 findings')
    Test-Step 'L4 --apply: prints the owner''s next steps (never replaces; the swap is the owner''s)' `
      (($l4.Text -match 'next \(owner steps') -and ($l4.Text -match 'never replaces a database'))
    Test-Step 'L4 --apply: next step 1 = a verified repo backup of the source' ($l4.Text -match 'drag-lint repo backup --connection "<source connection>" --verify full')
    Test-Step 'L4 --apply: next step 2 = regen-verify --for-swap on this plan directory' `
      ($l4.Text.Contains("drag-lint repo regen-verify --plan-dir $p1 --source `"<source connection>`" --target `"<target connection>`" --for-swap"))
    Test-Step 'L4 --apply: no password echoed in the next steps' ($l4.Text -notmatch 'next \(owner steps[\s\S]*masterkey')
    $cnt = Invoke-Isql $c "SELECT 'N=' || ((SELECT COUNT(*) FROM CUSTOMER) * 10 + (SELECT COUNT(*) FROM ORD)) FROM RDB`$DATABASE;`r`n"
    Test-Step 'L4 the new file holds the source rows (isql, not drag-lint: 2 customers, 2 orders)' ($cnt.Text -match 'N=22\b') $cnt.Text.Trim()
    $shaA = Get-Sha $a
    $shaC = Get-Sha $c
    $l5 = Invoke-Dl @('repo', 'regen-build', '--plan-dir', $p1, '--source', (Conn $a), '--target', (Conn $a), '--apply')
    Test-Step 'L5 refusal: --target = the source -> exit 2' ($l5.Code -eq 2) "(exit $($l5.Code))"
    Test-Step 'L5 the source A is byte-identical' ((Get-Sha $a) -eq $shaA)
    $l6 = Invoke-Dl @('repo', 'regen-build', '--plan-dir', $p1, '--source', (Conn $a), '--target', (Conn $b), '--apply')
    Test-Step 'L6 refusal: --target = an EXISTING database -> exit 2, "exists"' (($l6.Code -eq 2) -and ($l6.Text -match 'exists')) "(exit $($l6.Code))"
    Test-Step 'L6 the existing database B is byte-identical' ((Get-Sha $b) -eq $shaB)
    $l7 = Invoke-Dl @('repo', 'regen-build', '--plan-dir', $p1, '--target', (Conn $c), '--discard')
    Test-Step 'L7 refusal: --discard of a built and verified target -> exit 2' ($l7.Code -eq 2) "(exit $($l7.Code))"
    Test-Step 'L7 the built target C is still there, byte-identical' ((Test-Path -LiteralPath $c) -and ((Get-Sha $c) -eq $shaC))
    $noManifest = Join-Path $WorkDir 'no-such-manifest.json'
    $l8 = Invoke-Dl @('repo', 'regen-verify', '--plan-dir', $p1, '--source', (Conn $a), '--target', (Conn $c), '--for-swap', '--backup-manifest', $noManifest)
    Test-Step 'L8 refusal: --for-swap without a verified backup -> exit 2, names the backup' (($l8.Code -eq 2) -and ($l8.Text -match 'backup')) "(exit $($l8.Code))"
    Test-Step 'L8 no SWAP CARD without a backup' ($l8.Text -notmatch 'SWAP CARD')
    $manifest = Join-Path $WorkDir 'db-backups.json'
    $now = [DateTime]::UtcNow.AddMinutes(1).ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
    $json = '{"version": 1, "backups": [{"file": "' + ((Join-Path $WorkDir 'live-a.fbk') -replace '\\', '\\') + '", "database": "' +
      ($a -replace '\\', '\\') + '", "size": 1, "modified_utc": "' + $now + '", "created_utc": "' + $now + '", "verified": "full"}]}'
    [IO.File]::WriteAllText($manifest, $json, [Text.Encoding]::ASCII)
    $l9 = Invoke-Dl @('repo', 'regen-verify', '--plan-dir', $p1, '--source', (Conn $a), '--target', (Conn $c), '--for-swap', '--backup-manifest', $manifest)
    Test-Step 'L9 POSITIVE CONTROL: --for-swap with a verified backup -> exit 0, SWAP CARD' (($l9.Code -eq 0) -and ($l9.Text -match 'SWAP CARD \(owner steps')) "(exit $($l9.Code))"
    Test-Step 'L9 the card says drag-lint runs none of its steps' ($l9.Text -match 'drag-lint runs none of them')
    $l10 = Invoke-DlStdout @('repo', 'regen-build', '--plan-dir', $p1, '--source', (Conn $a), '--target', (Conn $d), '--apply', '--json')
    $parsed = $null
    try { $parsed = $l10.Text | ConvertFrom-Json | ForEach-Object { $_ } } catch { $parsed = $null }
    Test-Step 'L10 --apply --json: exit 0 and stdout is ONE JSON object' (($l10.Code -eq 0) -and ($null -ne $parsed) -and ($parsed.verified -eq $true)) "(exit $($l10.Code))"
    Test-Step 'L11 no verb renamed or replaced a database: A, B, C, D at their names, B byte-identical, nothing *pre-regen*' `
      ((Test-Path -LiteralPath $a) -and (Test-Path -LiteralPath $c) -and (Test-Path -LiteralPath $d) -and
       ((Get-Sha $b) -eq $shaB) -and (@(Get-ChildItem -LiteralPath $WorkDir -Filter '*pre-regen*').Count -eq 0))
  }
} catch {
  Check "live section stopped: $($_.Exception.Message)" $false
} finally {
  $env:FIREBIRD = $saved
  try { [IO.Directory]::Delete($WorkDir, $true) } catch { Write-Host "note: scratch kept: $WorkDir" }
}
Write-Host ''
if (-not $skipLive) {
  Test-Step "count: $expected checks expected" ($script:Checks -eq $expected) "(ran $($script:Checks))"
}
if ($script:Failed) { Write-Host 'V167 RG-D: FAIL' -ForegroundColor Red; exit 1 }
if ($skipLive) { Write-Host 'V167 RG-D: SKIP (section L needs Firebird 4; section P passed)'; exit 77 }
Write-Host 'V167 RG-D: PASS' -ForegroundColor Green
exit 0
