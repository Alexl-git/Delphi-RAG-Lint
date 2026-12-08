# run_v167_MANIFEST_SAFE.ps1 -- 1.67 MANIFEST-SAFE (owner ruling 2026-12-06): the highest-precedence manifest wins
# WHOLE; sections are never merged across manifests. Incident 2026-12-05: a fixture's local .drag-lint.json with its
# own "indexes" was MERGED with the exe-side drag-lint.json, so `index --all` from the fixture folder also indexed the
# 39 real sections (5 real ORM3 DBs re-indexed by a lane engine).
#
# Everything runs on a COPY of the engine (drag-lint.exe + its DLLs, never the source folder's drag-lint.json) in a
# work folder outside C:\Projects, with APPDATA / LOCALAPPDATA pointed into the work folder and DRAGLINT_MANIFEST /
# DRAGLINT_LAYOUT removed. Every manifest is written here, every db / outDir lies under the work folder.
#
# Precedence pinned here: local .drag-lint.json that DECLARES an "indexes" block > explicit (DRAGLINT_MANIFEST /
# --manifest) > %APPDATA% (DRAGLINT_LAYOUT=v2 only) > beside the exe. A local file WITHOUT "indexes" (CLI defaults
# only, like C:\Projects\.drag-lint.json) shadows nothing. settings.* / docs.* keep their per-key inheritance.
#
# Verbs that walk the manifest's sections, all through TManifestIO.Load, checked here: index --all (--dry-run and a
# real run), impact --all-projects, resolve-dbs --platform.
param([string]$Exe = '', [string]$WorkDir = '')
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }
if (-not $WorkDir) { $WorkDir = Join-Path ([IO.Path]::GetTempPath()) ("dl-v167-manifest-safe-" + $PID) }
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\g8-common.ps1"
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$WorkDir = [IO.Path]::GetFullPath($WorkDir)
if ($WorkDir -like 'C:\Projects*') { Write-Host "FATAL: work dir under C:\Projects: $WorkDir" -ForegroundColor Red; exit 2 }
for ($d = $WorkDir; $d; $d = Split-Path $d -Parent) {
  if (Test-Path -LiteralPath (Join-Path $d '.drag-lint.json')) { Write-Host "FATAL: a .drag-lint.json above the work dir: $d" -ForegroundColor Red; exit 2 }
}
[void][IO.Directory]::CreateDirectory($WorkDir)

function Write-Text([string]$Path, [string]$Text) {
  [void][IO.Directory]::CreateDirectory((Split-Path $Path -Parent))
  [IO.File]::WriteAllText($Path, $Text.Replace("`r`n", "`n").Replace("`n", "`r`n"), [Text.Encoding]::ASCII)
}
function J([string]$Path) { return $Path.Replace('\', '\\') }
function Section([string]$Name, [string]$Root, [string]$Db = '') {
  $s = '{"name":"' + $Name + '","include":["' + (J $Root) + '"]'
  if ($Db) { $s += ',"db":"' + (J $Db) + '"' }
  return $s + '}'
}

try {
  $eng = Join-Path $WorkDir 'engine'; $appData = Join-Path $WorkDir 'appdata'; $localAppData = Join-Path $WorkDir 'localappdata'
  foreach ($d in $eng, $appData, $localAppData) { [void][IO.Directory]::CreateDirectory($d) }
  foreach ($f in Get-ChildItem (Split-Path $Exe -Parent) -File | Where-Object { ($_.Name -eq 'drag-lint.exe') -or ($_.Extension -eq '.dll') }) {
    [IO.File]::Copy($f.FullName, (Join-Path $eng $f.Name), $true)
  }
  $EngExe = Join-Path $eng 'drag-lint.exe'

  function Invoke-DL([string]$Cwd, [string[]]$DlArgs, [string]$Explicit = '') {
    $psi = New-Object Diagnostics.ProcessStartInfo $EngExe
    foreach ($a in $DlArgs) { $psi.ArgumentList.Add($a) }
    $psi.WorkingDirectory = $Cwd
    $psi.UseShellExecute = $false; $psi.RedirectStandardError = $true; $psi.RedirectStandardOutput = $true
    $psi.Environment['APPDATA'] = $appData; $psi.Environment['LOCALAPPDATA'] = $localAppData
    [void]$psi.Environment.Remove('DRAGLINT_LAYOUT'); [void]$psi.Environment.Remove('DRAGLINT_EXE')
    if ($Explicit) { $psi.Environment['DRAGLINT_MANIFEST'] = $Explicit } else { [void]$psi.Environment.Remove('DRAGLINT_MANIFEST') }
    $p = [Diagnostics.Process]::Start($psi)
    $outTask = $p.StandardOutput.ReadToEndAsync(); $err = $p.StandardError.ReadToEnd(); $p.WaitForExit()
    return [pscustomobject]@{ Out = $outTask.Result; Err = $err; Code = $p.ExitCode }
  }
  function Get-PlanSections([string]$Cwd, [string]$Explicit = '') {
    $r = Invoke-DL $Cwd @('index', '--all', '--dry-run', '--json') $Explicit
    try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { return [pscustomobject]@{ Names = '<no json>'; Json = $null; R = $r } }
    return [pscustomobject]@{ Names = (@($j.sections | ForEach-Object { $_.name }) -join ','); Json = $j; R = $r }
  }

  # --- fixture: one unit per section root ---------------------------------------------------------------------------
  $unit = "unit {0};`r`n`r`ninterface`r`n`r`nprocedure P{0};`r`n`r`nimplementation`r`n`r`nprocedure P{0};`r`nbegin`r`nend;`r`n`r`nend.`r`n"
  foreach ($n in 'UGlobal', 'ULocal', 'UExplicit') { Write-Text (Join-Path $WorkDir "src\$n\$n.pas") ($unit -f $n) }
  $gOut = Join-Path $WorkDir 'gout'                    # the exe-side manifest's outDir: a local section must never land here
  $gDb  = Join-Path $gOut 'GlobalA.sqlite'
  $eDb  = Join-Path $WorkDir 'eout\ExplicitC.sqlite'
  $globalPath   = Join-Path $eng 'drag-lint.json'
  $explicitPath = Join-Path $WorkDir 'explicit\drag-lint.json'
  Write-Text $globalPath ('{"settings":{"sizeGuardMB":777},"indexes":{"outDir":"' + (J $gOut) + '","exclude":["**\\gexcl\\**"],"sections":[' +
    (Section 'GlobalA' (Join-Path $WorkDir 'src\UGlobal') $gDb) + ']}}')
  Write-Text $explicitPath ('{"indexes":{"sections":[' + (Section 'ExplicitC' (Join-Path $WorkDir 'src\UExplicit') $eDb) + ']}}')
  # fx: a local manifest WITH its own sections; LocalB names no db, so its DB follows the WINNING manifest's outDir.
  $fx = Join-Path $WorkDir 'fx'; $localPath = Join-Path $fx '.drag-lint.json'
  Write-Text $localPath ('{"settings":{"maxJobs":3},"indexes":{"sections":[' + (Section 'LocalB' (Join-Path $WorkDir 'src\ULocal')) + ']}}')
  # plain: no local file at all.  defaults: a local file with CLI defaults / settings only (no "indexes").
  $plain = Join-Path $WorkDir 'plain'; [void][IO.Directory]::CreateDirectory($plain)
  $defaults = Join-Path $WorkDir 'defaults'
  Write-Text (Join-Path $defaults '.drag-lint.json') '{"settings":{"maxJobs":2}}'

  Write-Host 'Setup: the engine copy resolves OUR manifest' -ForegroundColor Cyan
  $r = Invoke-DL $plain @('manifest', 'where', '--json')
  Check 'setup: manifest where names the work-folder drag-lint.json' ($r.Out -match [regex]::Escape((J $globalPath))) $r.Out

  Write-Host 'Positive controls (unchanged behaviour)' -ForegroundColor Cyan
  $p = Get-PlanSections $plain
  Check 'P1 no local file: the exe-side sections are used' ($p.Names -eq 'GlobalA') "got='$($p.Names)' err=$($p.R.Err)"
  $p = Get-PlanSections $defaults
  Check 'P2 local file WITHOUT "indexes" (CLI defaults only) shadows nothing' ($p.Names -eq 'GlobalA') "got='$($p.Names)'"
  Check 'P2 ... and prints no shadow notice' ($p.R.Err -notmatch 'replaces') $p.R.Err
  $p = Get-PlanSections $plain $explicitPath
  Check 'P3 explicit manifest beats the exe-side one' ($p.Names -eq 'ExplicitC') "got='$($p.Names)'"

  Write-Host 'S: a local manifest with its own sections replaces the exe-side one WHOLE' -ForegroundColor Cyan
  $p = Get-PlanSections $fx
  Check 'S1 index --all --dry-run: the local sections ONLY' ($p.Names -eq 'LocalB') "got='$($p.Names)'"
  $localDb = if ($p.Json) { @($p.Json.sections | Where-Object { $_.name -eq 'LocalB' })[0].db } else { '' }
  Check 'S2 a local section without db does not inherit the exe-side outDir' (($localDb -ne '') -and ($localDb -notlike "$gOut*")) "db='$localDb'"
  Check 'S3 designed key inheritance kept: settings.sizeGuardMB from the exe-side file' ($p.Json -and ($p.Json.settings.sizeGuardMB -eq 777)) "got='$($p.Json.settings.sizeGuardMB)'"
  Check 'S3 ... and the local settings.maxJobs wins' ($p.Json -and ($p.Json.settings.maxJobs -eq 3)) "got='$($p.Json.settings.maxJobs)'"
  $notice = ($p.R.Err -match [regex]::Escape($localPath)) -and ($p.R.Err -match [regex]::Escape($globalPath))
  Check 'S4 one stderr notice names the local file and the file it replaces' $notice $p.R.Err
  $p = Get-PlanSections $fx $explicitPath
  Check 'S5 local beats an explicit manifest too (sections never merged)' ($p.Names -eq 'LocalB') "got='$($p.Names)'"

  Write-Host 'W: the other verbs that walk sections' -ForegroundColor Cyan
  $r = Invoke-DL $fx @('impact', '--qname', 'ULocal.PULocal', '--all-projects', '--format', 'json')
  $names = try { @(($r.Out | ConvertFrom-Json | ForEach-Object { $_ }).sections | ForEach-Object { $_.name }) -join ',' } catch { '<no json>' }
  Check 'W1 impact --all-projects asks the local sections only' ($names -eq 'LocalB') "got='$names' err=$($r.Err)"
  $r = Invoke-DL $fx @('resolve-dbs', '--platform', 'win64')
  Check 'W2 resolve-dbs --platform never names an exe-side section' (($r.Out + $r.Err) -notmatch 'GlobalA') ($r.Out + $r.Err)

  Write-Host 'F: follow-ups (controller GO 2026-12-06)' -ForegroundColor Cyan
  # fx2: two local sections, so --jobs 2 spawns one worker per section; the note must come from the parent only.
  $fx2 = Join-Path $WorkDir 'fx2'
  Write-Text (Join-Path $fx2 '.drag-lint.json') ('{"indexes":{"sections":[' + (Section 'LocalD' (Join-Path $WorkDir 'src\ULocal') (Join-Path $WorkDir 'out2\LocalD.sqlite')) + ',' +
    (Section 'LocalE' (Join-Path $WorkDir 'src\UExplicit') (Join-Path $WorkDir 'out2\LocalE.sqlite')) + ']}}')
  $r = Invoke-DL $fx2 @('index', '--all', '--jobs', '2')
  $notes = @([regex]::Matches($r.Err, 'drag-lint: note: .* replaces ')).Count
  Check 'F1 index --all --jobs 2: the shadow note prints ONCE (parent only, not per worker)' (($r.Code -eq 0) -and ($notes -eq 1)) "exit=$($r.Code) notes=$notes"
  Check 'F1 ... and both workers indexed their section' ((Test-Path -LiteralPath (Join-Path $WorkDir 'out2\LocalD.sqlite')) -and (Test-Path -LiteralPath (Join-Path $WorkDir 'out2\LocalE.sqlite'))) ''
  $r = Invoke-DL $plain @('selftest', 'manifest-merge')
  Check 'F2 selftest manifest-merge runs TManifestIO.Load (local indexes -> its sections only)' (($r.Code -eq 0) -and ($r.Out -match 'MERGE-OK') -and ($r.Out -match 'sections=Extra\b')) "$($r.Out) $($r.Err)"
  $r = Invoke-DL $fx @('manifest', 'where', '--json')
  $loc = try { ($r.Out | ConvertFrom-Json | ForEach-Object { $_ }).local } catch { $null }
  Check 'F3 manifest where --json names the local file that replaces the indexes block' (($null -ne $loc) -and ($loc.path -eq $localPath) -and ($loc.indexes -eq $true)) $r.Out
  $r = Invoke-DL $defaults @('manifest', 'where', '--json')
  $loc = try { ($r.Out | ConvertFrom-Json | ForEach-Object { $_ }).local } catch { $null }
  Check 'F3 ... a local file WITHOUT indexes is shown as settings-only' (($null -ne $loc) -and ($loc.path -eq (Join-Path $defaults '.drag-lint.json')) -and ($loc.indexes -eq $false)) $r.Out
  $r = Invoke-DL $plain @('manifest', 'where', '--json')
  $loc = try { ($r.Out | ConvertFrom-Json | ForEach-Object { $_ }).local } catch { $null }
  Check 'F3 ... no local file: local.path is empty' (($null -ne $loc) -and ($loc.path -eq '')) $r.Out
  $r = Invoke-DL $fx @('manifest', 'where')
  Check 'F3 ... and the text form has a local: line naming it' ($r.Out -match ('(?m)^local:\s+' + [regex]::Escape($localPath))) $r.Out

  Write-Host 'R: a real index --all from the fixture folder' -ForegroundColor Cyan
  $r = Invoke-DL $fx @('index', '--all', '--jobs', '1')
  $tail = if ($r.Code -eq 0) { '' } else { $r.Err.Substring([Math]::Max(0, $r.Err.Length - 600)) }
  Check 'R1 index --all exits 0' ($r.Code -eq 0) "exit=$($r.Code) $tail"
  Check 'R2 the exe-side section was NOT indexed (no GlobalA DB anywhere)' ((-not (Test-Path -LiteralPath $gDb)) -and (@(Get-ChildItem $WorkDir -Recurse -File -Filter 'GlobalA.sqlite').Count -eq 0)) "found=$(Test-Path -LiteralPath $gDb)"
  Check 'R3 nothing was written under the exe-side outDir' (-not (Test-Path -LiteralPath $gOut) -or (@(Get-ChildItem $gOut -Recurse -File).Count -eq 0)) $gOut
  Check 'R4 the local section WAS indexed' (($localDb -ne '') -and (Test-Path -LiteralPath $localDb)) "db='$localDb'"
} finally {
  if (Test-Path -LiteralPath $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
}
Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
