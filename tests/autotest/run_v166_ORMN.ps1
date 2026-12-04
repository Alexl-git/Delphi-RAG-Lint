<#
  v166 ORMN166 (REV-165 deferred rows N2 and the gen-orm flag row): runner.
  N2: ApplyOrmChanges writes every unit through a temp file beside the target + one replace, so a failed write never leaves a
      half-written unit. Observable proof: a HARD LINK made to the unit before update-orm --apply keeps the OLD bytes (the target
      name now points to a new file); an in-place write would change both names. No *.tmp stays.
  Flags: gen-orm fails (exit 3, message "Unknown argument: <flag>") on a flag only other repo verbs take; update-orm keeps taking
      --overwrite-edited (positive control).
  Run: pwsh -File tests\autotest\run_v166_ORMN.ps1 [-Exe <drag-lint.exe>]
#>
param([string]$Exe = '')
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Continue'
$script:pass = 0
$script:fail = 0
function Check($n, $ok, $d = '') {
  if ($ok) { $script:pass++; Write-Host "[PASS] $n" -ForegroundColor Green } else { $script:fail++; Write-Host "[FAIL] $n $d" -ForegroundColor Red }
}
Write-Host '== v166 ORMN166: update-orm temp+replace, gen-orm unknown flags ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-v166-ormn-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
$ansi = [Text.Encoding]::GetEncoding(1252)
function Run([string[]]$a) {
  $o = & { $ErrorActionPreference = 'Continue'; '' | & $Exe @a 2>&1 | ForEach-Object { "$_" } }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = (($o | ForEach-Object { "$_" }) -join "`n") }
}
function Field($table, $name, $varType, $asType, $pk) {
  @("[DL_FIELDS_INFO $table|$name]", 'VISIBLE=true', 'TRIGGERED=false', 'BG_COLOR=false', 'FG_COLOR=false', 'UNIQUE_FLAG=false',
    'FIELD_KIND=1', "PRIMARY_KEY=$pk", 'CUSTOM_TYPE=false', 'ISCALCULATED=false', 'ISLOOKUP=false', 'ISENUM=false',
    "VAR_TYPE=$varType", "FIELD_AS_TYPE=$asType", '')
}
try {
  $empty = Join-Path $work 'r.empty.dlrepo'
  $bk = Join-Path $work 'r.empty.txt'
  $null = Run @('repo', 'init', '--repo', $empty)
  $null = Run @('repo', 'backup', '--repo', $empty, '--output', $bk)
  $rows = (Field 'ORDERS' 'ID' 'Integer' 'AsInteger' 'true') + (Field 'ORDERS' 'NOTE' 'string' 'AsString' 'false')
  $out = foreach ($l in [IO.File]::ReadAllLines($bk)) {
    if ($l -match '^#end DL_FIELDS_INFO 0$') { $rows; '#end DL_FIELDS_INFO 2' }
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
  [IO.Directory]::CreateDirectory($o) | Out-Null
  $r = Run @('repo', 'gen-orm', '--repo', $rp, '--code-dir', $o, '--table', 'ORDERS', '--apply', '--no-backup', '--no-manifest')
  $unit = Join-Path $o 'uORDERS.PAS'
  Check 'S0 gen-orm wrote the unit' (($r.Code -eq 0) -and (Test-Path -LiteralPath $unit)) $r.Out

  # N2: a stale region 3 in the unit, a hard link to it, update-orm --apply
  $good = [IO.File]::ReadAllText($unit, $ansi)
  $stale = [regex]::Replace($good, "(?s)(\{\`$REGION 'DB-RAD 3)(?: hash=[0-9a-f]{16})?('\}\r\n).*?(\{\`$ENDREGION 'DB-RAD 3'\})", "`$1`$2  // stale`r`n`$3")
  [IO.File]::WriteAllText($unit, $stale, $ansi)
  $link = Join-Path $o 'uORDERS.link'
  $null = New-Item -ItemType HardLink -Path $link -Target $unit
  $r = Run @('repo', 'update-orm', '--repo', $rp, '--code-dir', $o, '--table', 'ORDERS', '--no-backup', '--no-manifest', '--apply', '--overwrite-edited', 'all')
  $now = [IO.File]::ReadAllText($unit, $ansi)
  Check 'N2a update-orm rewrote the unit (stale region gone)' (($r.Code -eq 0) -and ($stale -match '// stale') -and ($now -notmatch '// stale')) $r.Out
  Check 'N2b the write went through a temp file + replace: the hard link still holds the old bytes' (([IO.File]::ReadAllText($link, $ansi)) -ceq $stale) 'the unit was overwritten in place'
  Check 'N2c no temp file stays beside the unit' (@(Get-ChildItem -LiteralPath $o -Filter '*.tmp').Count -eq 0) ((Get-ChildItem -LiteralPath $o | ForEach-Object Name) -join ' ')

  [IO.Directory]::CreateDirectory((Join-Path $work 'o2')) | Out-Null
  # flags: one the verb never reads fails loudly, naming the flag; the verb that reads it keeps working
  $r = Run @('repo', 'gen-orm', '--repo', $rp, '--code-dir', (Join-Path $work 'o2'), '--table', 'ORDERS', '--overwrite-edited', 'all')
  Check 'F1 gen-orm --overwrite-edited: exit 3 and the message names the flag' (($r.Code -eq 3) -and ($r.Out -match 'Unknown argument: --overwrite-edited')) "exit=$($r.Code) $($r.Out)"
  $r = Run @('repo', 'gen-orm', '--repo', $rp, '--code-dir', (Join-Path $work 'o2'), '--table', 'ORDERS', '--backup-dir', $work)
  Check 'F2 gen-orm --backup-dir (a repo backup flag): exit 3 and the message names the flag' (($r.Code -eq 3) -and ($r.Out -match 'Unknown argument: --backup-dir')) "exit=$($r.Code) $($r.Out)"
  $r = Run @('repo', 'gen-orm', '--repo', $rp, '--code-dir', (Join-Path $work 'o2'), '--table', 'ORDERS', '--bogus')
  Check 'F3 gen-orm --bogus (known before this change): exit 3' (($r.Code -eq 3) -and ($r.Out -match 'Unknown argument: --bogus')) "exit=$($r.Code) $($r.Out)"
  $r = Run @('repo', 'update-orm', '--repo', $rp, '--code-dir', $o, '--table', 'ORDERS', '--overwrite-edited', 'all')
  Check 'F4 control: update-orm still takes --overwrite-edited' (($r.Code -eq 0) -and ($r.Out -notmatch 'Unknown argument')) "exit=$($r.Code) $($r.Out)"
  $r = Run @('repo', 'gen-orm', '--repo', $rp, '--code-dir', (Join-Path $work 'o2'), '--table', 'ORDERS', '--no-backup', '--no-manifest', '--save-form', 'current')
  Check 'F5 control: gen-orm still takes its own flags (--no-backup --no-manifest --save-form), dry run exit 0' ($r.Code -eq 0) "exit=$($r.Code) $($r.Out)"
}
catch { Check 'no exception' $false $_.Exception.Message }
finally { try { [IO.Directory]::Delete($work, $true) } catch { } }
Write-Host ("v166 ORMN166: {0} PASS, {1} FAIL" -f $script:pass, $script:fail)
if ($script:fail -gt 0) { exit 1 } else { exit 0 }