<#
run_v160_RACE_readdfm.ps1 -- lane RACE (1.60): `repo read-dfm` must not die with "The specified path was not found"
when a folder of the project tree it walks for ancestor / module DFMs disappears while it walks.

Root cause (1.59 INT, 3 read-dfm runners red under -Jobs): TDfmrModuleFinder.Collect (DfmReadInherit.pas) lists a
folder's sub-folders, then calls TDirectory.GetFiles on each; GetFiles raises EDirectoryNotFoundException
(SPathNotFound) for a folder deleted in between. The project folder is the nearest one, up to 3 levels above the form,
holding a .dpr/.dproj/.dpk -- for a form under %TEMP%\<work>\forms that is %TEMP% itself whenever ANY project file
sits in %TEMP%, so the walk covered every other runner's work dir while they were created and deleted.

R1 (deterministic): a dangling junction under the project folder (a folder listed whose target is gone).
R2 (the race): a churn process creates and deletes sub-folders of the project folder during 20 reads.
Released 1.59 engine: R1a, R1b, R2 FAIL (5 of 20 reads); fixed: PASS.
#>
[CmdletBinding()]
param([string]$Exe = '', [int]$Reads = 20)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$Repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$ErrorActionPreference = 'Continue'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  Write-Host ("[{0}] {1} {2}" -f (@('FAIL','PASS')[[int][bool]$ok]), $n, $(if ($ok) { '' } else { $d })) -ForegroundColor (@('Red','Green')[[int][bool]$ok])
  if (-not $ok) { $script:Failed = $true }
}
Write-Host '== v160 RACE: read-dfm survives a changing project tree ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-race-' + [guid]::NewGuid().ToString('N'))
$fixSrc = Join-Path $Repo 'tests\fixtures\fieldrepo\ancdfm'
$stop = Join-Path $work 'churn.stop'
$churn = $null
function Read-Dfm([string]$pRepo, [string]$pDfm) {
  $o = (& { $ErrorActionPreference = 'Continue'; & $Exe repo read-dfm --repo $pRepo --dfm $pDfm --direction dfm-to-repo 2>&1 | ForEach-Object { "$_" } }) -join "`n"
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = $o }
}
function New-Project([string]$pRoot) {
  $f = Join-Path $pRoot 'forms'
  [IO.Directory]::CreateDirectory($f) | Out-Null
  Get-ChildItem $fixSrc -File | ForEach-Object { [IO.File]::Copy($_.FullName, (Join-Path $f $_.Name)) }
  [IO.File]::WriteAllText((Join-Path $pRoot 'p.dproj'), "<Project/>`r`n")
  $x = Join-Path $pRoot 'x.dlrepo'
  $null = & { $ErrorActionPreference = 'Continue'; & $Exe repo init --repo $x 2>&1 }
  [pscustomobject]@{ Dfm = (Join-Path $f 'uForm.dfm'); Repo = $x }
}
$ANCESTOR = 'memOrders \(TFDMemTable\) -> ORDERS \(via CopyDataSet dmDerived\.tblOrders\)'
try {
  [IO.Directory]::CreateDirectory($work) | Out-Null
  # ---- R1: dangling junction ----
  $p1 = New-Project (Join-Path $work 'r1')
  $target = Join-Path $work 'r1-target'
  [IO.Directory]::CreateDirectory($target) | Out-Null
  $null = & { $ErrorActionPreference = 'Continue'; & cmd.exe /c ('mklink /J "' + (Join-Path $work 'r1\gone') + '" "' + $target + '"') 2>&1 }
  [IO.Directory]::Delete($target)
  $r = Read-Dfm $p1.Repo $p1.Dfm
  Check 'R1a a dangling junction in the project tree: the read runs' (($r.Code -eq 0) -and ($r.Out -notmatch 'specified path was not found')) "exit=$($r.Code)`n$($r.Out)"
  Check 'R1b ... and still follows the ancestor' ([regex]::IsMatch($r.Out, $ANCESTOR)) $r.Out
  # ---- R2: churn ----
  $p2 = New-Project (Join-Path $work 'r2')
  $churnRoot = Join-Path $work 'r2'
  $script = @'
param($root, $stop)
$i = 0
while (-not (Test-Path -LiteralPath $stop) -and $i -lt 200000) {
  $d = Join-Path $root ('c' + ($i % 40)); $i++
  try { [IO.Directory]::CreateDirectory((Join-Path $d 'a\b')) | Out-Null } catch { }
  try { [IO.Directory]::Delete($d, $true) } catch { }
}
'@
  $churnPs1 = Join-Path $work 'churn.ps1'
  [IO.File]::WriteAllText($churnPs1, $script)
  $churn = Start-Process -FilePath powershell.exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $churnPs1, $churnRoot, $stop) -PassThru -WindowStyle Hidden
  $null = $churn.Handle
  $bad = @()
  for ($k = 1; $k -le $Reads; $k++) {
    $r = Read-Dfm $p2.Repo $p2.Dfm
    if (($r.Code -ne 0) -or -not [regex]::IsMatch($r.Out, $ANCESTOR)) { $bad += "read $k exit=$($r.Code): " + (($r.Out -split "`n") | Select-Object -Last 2) -join ' | ' }
  }
  [IO.File]::WriteAllText($stop, 'stop')
  if (-not $churn.WaitForExit(30000)) { try { $churn.Kill() } catch { } }
  Check "R2 $Reads reads while sub-folders come and go: every one runs and follows the ancestor ($($bad.Count) bad)" ($bad.Count -eq 0) ($bad -join "`n")
  # ---- R3: a stray project file in the system temp folder is never the project folder ----
  # Layout: <tmpRoot>\stray.dproj, <tmpRoot>\w\forms\uForm.*, the module DFMs in <tmpRoot>\other (NOT beside the form).
  $tmpRoot = Join-Path $work 'r3tmp'
  [IO.Directory]::CreateDirectory((Join-Path $tmpRoot 'w\forms')) | Out-Null
  [IO.Directory]::CreateDirectory((Join-Path $tmpRoot 'other')) | Out-Null
  Get-ChildItem $fixSrc -File | ForEach-Object {
    $dest = if ($_.BaseName -in @('uForm')) { 'w\forms' } else { 'other' }
    [IO.File]::Copy($_.FullName, (Join-Path (Join-Path $tmpRoot $dest) $_.Name))
  }
  [IO.File]::WriteAllText((Join-Path $tmpRoot 'stray.dproj'), "<Project/>`r`n")
  $x3 = Join-Path $work 'r3.dlrepo'
  $null = & { $ErrorActionPreference = 'Continue'; & $Exe repo init --repo $x3 2>&1 }
  $dfm3 = Join-Path $tmpRoot 'w\forms\uForm.dfm'
  $r = Read-Dfm $x3 $dfm3
  Check 'R3c control: stray .dproj two levels up in an ordinary folder: the module beside it IS found' ([regex]::IsMatch($r.Out, $ANCESTOR)) $r.Out
  $oldTemp = $env:TEMP; $oldTmp = $env:TMP
  try { $env:TEMP = $tmpRoot; $env:TMP = $tmpRoot; $r = Read-Dfm $x3 $dfm3 } finally { $env:TEMP = $oldTemp; $env:TMP = $oldTmp }
  Check 'R3a the same tree with that folder as the system temp folder: the walk stays in the form folder (module not found)' (-not [regex]::IsMatch($r.Out, $ANCESTOR)) $r.Out
  Check 'R3b ... and the read still runs' ($r.Code -eq 0) "exit=$($r.Code)"
  # ---- R4: a junction loop ----
  $r4 = Join-Path $work 'r4'
  [IO.Directory]::CreateDirectory((Join-Path $r4 'forms')) | Out-Null
  [IO.Directory]::CreateDirectory((Join-Path $r4 'mods')) | Out-Null
  Get-ChildItem $fixSrc -File | ForEach-Object {
    $dest = if ($_.BaseName -in @('uForm')) { 'forms' } else { 'mods' }
    [IO.File]::Copy($_.FullName, (Join-Path (Join-Path $r4 $dest) $_.Name))
  }
  [IO.File]::WriteAllText((Join-Path $r4 'p.dproj'), "<Project/>`r`n")
  $null = & { $ErrorActionPreference = 'Continue'; & cmd.exe /c ('mklink /J "' + (Join-Path $r4 'mods\loop') + '" "' + $r4 + '"') 2>&1 }
  $x4 = Join-Path $work 'r4.dlrepo'
  $null = & { $ErrorActionPreference = 'Continue'; & $Exe repo init --repo $x4 2>&1 }
  $outF = Join-Path $work 'r4.out'
  $proc = Start-Process -FilePath $Exe -ArgumentList @('repo', 'read-dfm', '--repo', $x4, '--dfm', (Join-Path $r4 'forms\uForm.dfm'), '--direction', 'dfm-to-repo') -PassThru -WindowStyle Hidden -RedirectStandardOutput $outF -RedirectStandardError ($outF + '.err')
  $null = $proc.Handle
  $done = $proc.WaitForExit(60000)
  if (-not $done) { try { $proc.Kill() } catch { } }
  $o4 = if (Test-Path -LiteralPath $outF) { [IO.File]::ReadAllText($outF) } else { '' }
  Check 'R4a a junction loop in the project tree: the read completes within 60 s, exit 0' ($done -and ($proc.ExitCode -eq 0)) "done=$done"
  Check 'R4b ... and the module DFM (one real copy, the loop is not walked) is found: ancestor followed' ([regex]::IsMatch($o4, $ANCESTOR)) $o4
} finally {
  if ($churn -and -not $churn.HasExited) { try { $churn.Kill() } catch { } }
  try { [IO.Directory]::Delete($work, $true) } catch { }
}
if ($script:Failed) { Write-Host 'RESULT: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'RESULT: PASS' -ForegroundColor Green
exit 0
