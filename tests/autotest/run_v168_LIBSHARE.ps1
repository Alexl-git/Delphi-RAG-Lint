<#
  run_v168_LIBSHARE.ps1 -- a library index whose file is ReadOnly is read without one write.

  WHY (1.68 LIBSHARE): every lane copied the 3.5 GB platform library per lane. The owner's rule is ONE
  shared, read-only copy per library schema version (C:\TEMP\claude\lanes\_shared\lib\s<schema>\).
  THE DEFECT (measured 2026-12-06 on 1dfa2c9fb): every verb WORKED on a ReadOnly library and never
  changed the main file, but the first open created <lib>-wal (0 B) and <lib>-shm (32 KB) beside it,
  and they stayed: a read-only last closer can neither checkpoint nor delete them. Opens from two
  lanes at once then share a -shm in a folder nobody owns.
  THE FIX: a file with the ReadOnly attribute and no non-empty -wal is opened IMMUTABLE
  (file:<path>?immutable=1, SQLITE_OPEN_READONLY): no lock, no -wal, no -shm, no -journal.

  Cases (each verb with --library-db <lib>, or the library as a second --db where the verb takes no
  --library-db): V1 index --project, V2 lint, V3 lint-all, V4 query, V5 find-unit, V6 context.
  After EACH verb: no <lib>-wal / -shm / -journal, the library's length + mtime unchanged, still ReadOnly.
  Functional: V1 names the library as attached, V4 and V5 answer from it (place=library).
  Positive controls: P1 the side-file probe sees a planted -wal; P2 the mtime probe sees a touched
  copy; P3 query and P4 find-unit WITHOUT the library do not resolve the library symbol (V4 and V5
  depend on the library).

  -Library <file>: run against an existing ReadOnly library (e.g. the shared s28 copy) instead of the
  fixture library; the runner never changes that file's attributes and refuses one that is writable.
  Exit code: 0 on full pass, 1 on any failure.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$Library = '', [string]$LibSymbol = '')
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $s = if ($Ok) { 'PASS' } else { 'FAIL' }
  $c = if ($Ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $Name, $Detail) -ForegroundColor $c
  if (-not $Ok) { $script:Failed = $true }
}
function Invoke-Dl([string[]]$DlArgs) {
  $o = & { $ErrorActionPreference = 'Continue'; & $Exe @DlArgs 2>&1 | ForEach-Object { "$_" } }
  [pscustomobject]@{ Exit = $LASTEXITCODE; Text = ($o | Out-String) }
}
function Get-SideFiles([string]$Path) {
  @('-wal', '-shm', '-journal') | ForEach-Object { $Path + $_ } | Where-Object { Test-Path -LiteralPath $_ } |
    ForEach-Object { Split-Path $_ -Leaf }
}
function Get-Stamp([string]$Path) {
  $f = Get-Item -LiteralPath $Path
  '{0}|{1}' -f $f.Length, $f.LastWriteTimeUtc.Ticks
}
Write-Host '== ReadOnly library: every verb reads it, nothing writes beside it ==' -ForegroundColor Cyan
$Exe = (Resolve-Path $Exe).Path
$work = Join-Path ([IO.Path]::GetTempPath()) ("draglint-libshare-" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $work | Out-Null
Push-Location $work
$ownLib = ''
try {
  $rc = Join-Path $work 'rc'
  Copy-Item (Resolve-Path "$PSScriptRoot\..\fixtures\refactor\redcastlib").Path $rc -Recurse
  if ($Library) {
    $lib = (Resolve-Path $Library).Path
    if (-not $LibSymbol) { $LibSymbol = 'TStringList' }
    $isRo = ((Get-Item -LiteralPath $lib).Attributes -band [IO.FileAttributes]::ReadOnly) -ne 0
    Check 'SANITY: the given library is ReadOnly (never changed by this runner)' $isRo $lib
    if (-not $isRo) { throw 'refusing a writable -Library' }
  } else {
    if (-not $LibSymbol) { $LibSymbol = 'TLibCls' }
    $lib = Join-Path $work 'lib\library-Win64.sqlite'
    New-Item -ItemType Directory -Force -Path (Split-Path $lib) | Out-Null
    $r = Invoke-Dl @('index', (Join-Path $rc 'lib'), '--db', $lib, '--library-db', 'none')
    Check 'SANITY: fixture library indexed' ($r.Exit -eq 0) "exit=$($r.Exit)"
    $ownLib = $lib
    (Get-Item -LiteralPath $lib).Attributes = (Get-Item -LiteralPath $lib).Attributes -bor [IO.FileAttributes]::ReadOnly
  }
  $pre = @(Get-SideFiles $lib)
  Check 'SANITY: no side file beside the library before the run' ($pre.Count -eq 0) ($pre -join ',')
  $stamp0 = Get-Stamp $lib
  $db = Join-Path $work 'p.sqlite'
  $unit = Join-Path $rc 'RcLibUse.pas'
  $verbs = @(
    @{ Id = 'V1 index --project'; Ok = @(0);    Args = @('index', '--project', (Join-Path $rc 'RcLib.dproj'), '--db', $db, '--library-db', $lib) },
    @{ Id = 'V2 lint';            Ok = @(0, 1); Args = @('lint', $unit, '--db', $db, '--library-db', $lib) },
    @{ Id = 'V3 lint-all';        Ok = @(0, 1); Args = @('lint-all', '--db', $db, '--library-db', $lib, '--output', (Join-Path $work 'lint-all.txt')) },
    @{ Id = 'V4 query';           Ok = @(0);    Args = @('query', '--name', $LibSymbol, '--exact', '--db', $db, '--db', $lib) },
    @{ Id = 'V5 find-unit';       Ok = @(0);    Args = @('find-unit', '--name', $LibSymbol, '--in', $unit, '--db', $db, '--db', $lib) },
    @{ Id = 'V6 context';         Ok = @(0);    Args = @('context', '--task', 'modify RcLibUse.VarArg', '--db', $db, '--library-db', $lib, '--format', 'md') }
  )
  # The fixture project already uses LibTypes, which only the library declares: find-unit then says so.
  $unitFound = 'place=library|"LibTypes" is already in the uses clause'
  $bad = 'readonly database|read-only database|unable to open|disk I/O|database is locked|library-db skipped|failed to open library'
  foreach ($v in $verbs) {
    $r = Invoke-Dl $v.Args
    Check "$($v.Id): exit in ($($v.Ok -join ','))" ($v.Ok -contains $r.Exit) "exit=$($r.Exit)"
    $hit = [regex]::Match($r.Text, $bad, 'IgnoreCase')
    Check "$($v.Id): no open/write error" (-not $hit.Success) $hit.Value
    $side = @(Get-SideFiles $lib)
    Check "$($v.Id): no -wal / -shm / -journal beside the library" ($side.Count -eq 0) ($side -join ',')
    Check "$($v.Id): library length + mtime unchanged" ((Get-Stamp $lib) -eq $stamp0) (Get-Stamp $lib)
    $ro = ((Get-Item -LiteralPath $lib).Attributes -band [IO.FileAttributes]::ReadOnly) -ne 0
    Check "$($v.Id): library still ReadOnly" $ro
    switch -Wildcard ($v.Id) {
      'V1*' { Check 'V1: the library is attached' ($r.Text -match [regex]::Escape("+ library-db $lib")) }
      'V4*' { Check "V4: $LibSymbol answered from the library" ($r.Text -match "$LibSymbol\b.*place=library") }
      'V5*' { Check "V5: the declaring unit comes from the library" ($r.Text -match $unitFound) $r.Text.Trim() }
    }
  }
  # Positive controls: the probes above can fail.
  $ctl = Join-Path $work 'ctl\copy.sqlite'
  New-Item -ItemType Directory -Force -Path (Split-Path $ctl) | Out-Null
  Copy-Item -LiteralPath $lib $ctl
  (Get-Item -LiteralPath $ctl).Attributes = [IO.FileAttributes]::Normal
  [IO.File]::WriteAllBytes($ctl + '-wal', [byte[]]@())
  $p1 = @(Get-SideFiles $ctl)
  Check 'P1 positive control: a planted -wal is seen by the side-file probe' ($p1 -contains 'copy.sqlite-wal') ($p1 -join ',')
  $c0 = Get-Stamp $ctl
  (Get-Item -LiteralPath $ctl).LastWriteTimeUtc = (Get-Date).ToUniversalTime()
  Check 'P2 positive control: a touched copy is seen by the mtime probe' ((Get-Stamp $ctl) -ne $c0)
  $r = Invoke-Dl @('query', '--name', $LibSymbol, '--exact', '--db', $db)
  Check "P3 positive control: without the library $LibSymbol is not answered place=library" ($r.Text -notmatch "$LibSymbol\b.*place=library")
  $r = Invoke-Dl @('find-unit', '--name', $LibSymbol, '--in', $unit, '--db', $db)
  Check 'P4 positive control: without the library find-unit does not resolve it' ($r.Text -notmatch $unitFound) $r.Text.Trim()
} finally {
  Pop-Location
  if ($ownLib -and (Test-Path -LiteralPath $ownLib)) { (Get-Item -LiteralPath $ownLib).Attributes = [IO.FileAttributes]::Normal }
  try { [IO.Directory]::Delete($work, $true) } catch { Write-Host "  (work dir kept: $work)" }
}
if ($script:Failed) { Write-Host 'RESULT: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'RESULT: PASS' -ForegroundColor Green
exit 0
