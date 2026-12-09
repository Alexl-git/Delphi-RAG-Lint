<#
  run_cyclefix_c1_guarded_dcc.ps1 -- plan 2026-10-25 C1 (rest), `receiver-unknown` when `is`-guarded (lane X-CYC
  2026-10-26): a member hand-over (R2) plan whose consumer casts a receiver of UNKNOWN static type behind its own
  `is` guard (run_cyclefix_c1_guarded.ps1), followed, COMPILES and the program behaves exactly as before. Needs
  RAD Studio (msbuild via rsvars) and the platform library DB. The run_cyclefix_c7_typecast_dcc.ps1 pattern.

  Trees (tests\fixtures\cyclefix\memberwrite without its `with`-body write): guardedas (Attach: `if not (GetOwner
  is TDemoGagePort) then Exit; with GetOwner as TDemoGagePort do` -> `with TComponent(GetOwner) as
  IDemoGagePortSurface do`), guardedcast (OnData: the same guard, then `TDemoGagePort(GetOwner).Log.Add('g')`).
  Each: the untouched copy builds and its stdout is kept; `cycles --plan` on a second copy, follow-cycle-plan
  applies cycle 1, the followed copy builds and its stdout is byte-identical (the program prints the port's log).

  The engine never opens the real library: -LibraryDb is copied into the $PID scratch dir and the copy is
  passed with --library-db; check z1 compares size + mtime of the real library DBs.

  POSITIVE CONTROL: the followed guardedcast tree with the cast line's text changed ('g' -> 'g2') still compiles,
  but its stdout must DIFFER.
#>
[CmdletBinding()]
param(
  [string]$Exe       = '',
  [string]$WorkDir   = "$env:TEMP\drag-lint-cyclefix-c1-dcc-$PID",
  [string]$LibraryDb = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite',
  [switch]$KeepWorkDir
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = $(. "$PSScriptRoot\lib\FreshEngineExe.ps1"; Get-FreshEngineExe) }
$ErrorActionPreference = 'Stop'
$RsVars = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
if (-not (Test-Path $RsVars)) { Write-Host 'SKIP: RAD Studio not installed' -ForegroundColor Yellow; exit 0 }
if (-not (Test-Path $LibraryDb)) { Write-Host "SKIP: no platform library DB at $LibraryDb" -ForegroundColor Yellow; exit 0 }
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe   = (Resolve-Path $Exe).Path
$Repo  = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$Fx    = Join-Path $Repo 'tests\fixtures\cyclefix\memberwrite'
$Ascii = [Text.Encoding]::ASCII

function Get-LibStamp {
  return (@(Get-ChildItem 'C:\Projects\.drag-lint' -Filter 'library-*.sqlite' -ErrorAction SilentlyContinue |
    Sort-Object Name | ForEach-Object { '{0}={1}@{2:o}' -f $_.Name, $_.Length, $_.LastWriteTimeUtc }) -join ' ')
}

function Copy-Tree([string]$From, [string]$To) {
  New-Item -ItemType Directory -Force $To | Out-Null
  Get-ChildItem $From -File | Where-Object { $_.Extension -in '.pas', '.dpr', '.dproj' } |
    ForEach-Object { Copy-Item $_.FullName (Join-Path $To $_.Name) -Force }
}

function Set-Text([string]$Path, [string]$Text) {
  [IO.File]::WriteAllText($Path, ($Text -replace "`r?`n", "`r`n"), $Ascii)
}

# Replaces pOld by pNew in one file of a copy (CRLF); False when nothing changed.
function Edit-File([string]$Path, [string]$Old, [string]$New) {
  $t = [IO.File]::ReadAllText($Path)
  $n = $t.Replace(($Old -replace "`r?`n", "`r`n"), ($New -replace "`r?`n", "`r`n"))
  Set-Text $Path $n
  return ($n -ne $t)
}

function Invoke-Build([string]$Dproj) {
  $dir = Split-Path $Dproj
  $bat = Join-Path $WorkDir ('build-' + (Split-Path $dir -Leaf) + '.bat')
  $log = "$bat.log"
  $lines = @('@echo off', ('call "{0}"' -f $RsVars), ('cd /d "{0}"' -f $dir),
    ('msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal "{0}" > "{1}" 2>&1' -f $Dproj, $log),
    ('>> "{0}" echo BUILD_EXITCODE=%ERRORLEVEL%' -f $log))
  [IO.File]::WriteAllText($bat, (($lines -join "`r`n") + "`r`n"), $Ascii)
  # H04: F2039 ("could not create output file") is the demo exe/dcu held by a scanner or a just-exited
  # run under machine load -- environmental, fails identically on 1.50. Retry the build; if it persists,
  # SKIP with the named reason instead of a product FAIL (exit 0 runs the finally cleanup).
  for ($try = 1; $try -le 3; $try++) {
    Start-Process cmd.exe -ArgumentList '/c', "`"$bat`"" -NoNewWindow -Wait | Out-Null
    $text = if (Test-Path $log) { [IO.File]::ReadAllText($log) } else { '' }
    if ($text -notmatch '\bF2039\b') { break }
    if ($try -eq 3) { Write-Host "SKIP: dcc F2039 (output file locked, environmental) after 3 builds: $dir" -ForegroundColor Yellow; exit 0 }
    Start-Sleep -Seconds 5
  }
  $errors = @([regex]::Matches($text, '(?m)^.*\b(error|fatal) [EF]\d{4}\b.*$') | ForEach-Object { $_.Value.Trim() } | Select-Object -Unique)
  return @{ Ok = ($text -match 'BUILD_EXITCODE=0') -and ($errors.Count -eq 0); Errors = ($errors -join ' | ') }
}

function Invoke-Program([string]$Dproj) {
  $exeP = Join-Path (Split-Path $Dproj) 'Win64\Debug\MemberWrite.exe'
  if (-not (Test-Path $exeP)) { return '<no exe>' }
  $o = "$exeP.stdout"
  Start-Process -FilePath $exeP -WorkingDirectory (Split-Path $exeP) -NoNewWindow -Wait `
    -RedirectStandardOutput $o -RedirectStandardError "$exeP.stderr" | Out-Null
  return [Convert]::ToBase64String([IO.File]::ReadAllBytes($o))
}

function Get-PlanFile([string]$Dproj, [string]$Tag) {
  $db = Join-Path $WorkDir "$Tag.sqlite"
  & { $ErrorActionPreference = 'Continue'; & $Exe index --project $Dproj --db $db *> (Join-Path $WorkDir "index-$Tag.log") }
  $o = Join-Path $WorkDir "plan-$Tag.out"
  $p = Start-Process -FilePath $Exe -WorkingDirectory $WorkDir -NoNewWindow -Wait -PassThru `
    -ArgumentList @('cycles', '--db', ('"' + $db + '"'), '--plan', '--library-db', ('"' + $Lib + '"')) `
    -RedirectStandardOutput $o -RedirectStandardError (Join-Path $WorkDir "plan-$Tag.err"); $null = $p.Handle
  return @{ Exit = $p.ExitCode; File = $o }
}

# Untouched build + stdout, then plan / follow / build / run on a second copy; pEdits = @(@(old, new), ...).
function Test-Tree([string]$Tag, [object[]]$Edits, [string]$Rewritten) {
  Write-Host "== $Tag" -ForegroundColor Cyan
  $base = Join-Path $WorkDir "$Tag-base"; $edit = Join-Path $WorkDir "$Tag-edit"
  Copy-Tree $Fx $base; Copy-Tree $Fx $edit
  foreach ($d in $base, $edit) {
    $u = Join-Path $d 'DemoUIConnect.pas'
    $ok = Edit-File $u "    LastGage := 0; // <-- a WRITE through the with: an interface of reads cannot carry it`n" ''
    foreach ($e in $Edits) { $ok = $ok -and (Edit-File $u $e[0] $e[1]) }
    Check "$Tag prep the copy carries the guarded cast" $ok ''
  }
  $b0 = Invoke-Build (Join-Path $base 'MemberWrite.dproj')
  Check "$Tag 0 the untouched copy builds" $b0.Ok $b0.Errors
  $out0 = Invoke-Program (Join-Path $base 'MemberWrite.dproj')
  $plan = Get-PlanFile (Join-Path $edit 'MemberWrite.dproj') $Tag
  $planText = [IO.File]::ReadAllText($plan.File)
  Check "$Tag 1 planned (exit 0), cut by member hand-over, no refusal" (($plan.Exit -eq 0) -and $planText.Contains('by **member hand-over through an extracted interface**') -and ($planText -notmatch 'refused: ')) "exit=$($plan.Exit)"
  $fo = & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File (Join-Path $Repo 'tools\follow-cycle-plan.ps1') -PlanFile $plan.File -Cycle 1 -Root $edit 2>&1 | ForEach-Object { "$_" } } | Out-String
  Check "$Tag 2 the follower applies cycle 1 (exit 0)" ($LASTEXITCODE -eq 0) ($fo.Trim() -replace "`r?`n", ' | ')
  $ui = [IO.File]::ReadAllText((Join-Path $edit 'DemoUIConnect.pas'))
  $uiCode = (($ui -split "`r?`n") | ForEach-Object { ($_ -replace '//.*$', '') -replace '\{[^}]*\}', '' }) -join "`n"
  Check "$Tag 3 the consumer carries the rewritten cast and its code no longer names TDemoGagePort" ($ui.Contains($Rewritten) -and ($uiCode -notmatch '\bTDemoGagePort\b')) ''
  $b1 = Invoke-Build (Join-Path $edit 'MemberWrite.dproj')
  Check "$Tag 4 the followed copy builds (BUILD_EXITCODE=0, no error E / fatal F)" $b1.Ok $b1.Errors
  $out1 = Invoke-Program (Join-Path $edit 'MemberWrite.dproj')
  Check "$Tag 5 its stdout is byte-identical to the untouched build's" (($out0 -ne '<no exe>') -and ($out1 -ceq $out0)) ''
  return @{ Edit = $edit; Out0 = $out0 }
}

$Stamp0 = Get-LibStamp
New-Item -ItemType Directory -Force $WorkDir | Out-Null
try {
  $Lib = Join-Path $WorkDir 'library-copy.sqlite'
  Copy-Item $LibraryDb $Lib
  Check 's0 the platform library was copied into the scratch dir' ((Get-Item $Lib).Length -eq (Get-Item $LibraryDb).Length) $Lib
  $attachOld = "  if not (Owner is TDemoGagePort) then`n    Exit;`n  with Owner as TDemoGagePort do`n"
  $onDataOld = "  if not (Sender is TDemoGagePort) then`n    Exit;`n"
  $null = Test-Tree 'guardedas' @(, @($attachOld, "  if not (GetOwner is TDemoGagePort) then`n    Exit;`n  with GetOwner as TDemoGagePort do`n")) '  with TComponent(GetOwner) as IDemoGagePortSurface do'
  $cast = Test-Tree 'guardedcast' @(, @($onDataOld, ($onDataOld + "  if not (GetOwner is TDemoGagePort) then`n    Exit;`n  TDemoGagePort(GetOwner).Log.Add('g');`n"))) "  (TComponent(GetOwner) as IDemoGagePortSurface).Log.Add('g');"

  Write-Host '== positive control: the followed guardedcast tree with the cast line''s text changed' -ForegroundColor Cyan
  $u = Join-Path $cast.Edit 'DemoUIConnect.pas'
  Check 'pc0 the rewritten line was changed' (Edit-File $u "(TComponent(GetOwner) as IDemoGagePortSurface).Log.Add('g');" "(TComponent(GetOwner) as IDemoGagePortSurface).Log.Add('g2');") ''
  $bc = Invoke-Build (Join-Path $cast.Edit 'MemberWrite.dproj')
  Check 'pc1 it still compiles' $bc.Ok $bc.Errors
  $outC = Invoke-Program (Join-Path $cast.Edit 'MemberWrite.dproj')
  Check 'pc2 its stdout DIFFERS from the untouched build (the compare has teeth)' (($outC -ne '<no exe>') -and ($outC -cne $cast.Out0)) ''
} finally {
  . "$PSScriptRoot\lib\WorkDirCleanup.ps1"
  Remove-WorkDir $WorkDir -Keep:$KeepWorkDir   # retries a locked demo exe, then warns (H03 shape)
}
$Stamp1 = Get-LibStamp
Check 'z1 the real library DBs are unchanged (size + mtime)' ($Stamp0 -eq $Stamp1) "before [$Stamp0] after [$Stamp1]"

if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
