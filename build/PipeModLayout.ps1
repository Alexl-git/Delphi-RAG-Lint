<#
  PipeModLayout.ps1 -- dot-source it. The ONE description of where the data modules (1.67 PIPEMOD, SPEC-PIPEMOD
  sections 5.6 and 9) live beside an engine, and the checks every staging / packing / installer step runs on it.

    <engine dir>\modules\dl-data-<kind>.exe        PE32+ (x64)  firebird, csv, excel
    <engine dir>\modules\x86\dl-data-paradox.exe   PE32  (x86)  BDE is 32-bit only

  dl-data-fake.exe is TEST-ONLY: never staged, packed or installed. Engine discovery (SPEC 5.6) probes exactly these two
  folders after the manifest, never PATH, so a module anywhere else is dead weight -- or worse, in third_party\dll-win32\
  or third_party\dll\, the folders that win bare-name resolution ahead of dll-win64\ (DLTester DLT.T4fs8.NoEngineBesideBpl).

    Get-PipeModShipped                          the shipped set: Kind, Platform (Win32|Win64), Machine (x86|x64), Rel
    Get-PipeModBuildOutput <repo> <m> [config]  src\tools\data-modules\<kind>\<Platform>\<config>\dl-data-<kind>.exe
    Test-PipeModLayout <engine dir> [-RequireAll]   problems (strings) in <engine dir>\modules; empty = valid
    Test-PipeModForbiddenDirs <repo>            problems: a dl-data-*.exe or a 32-bit drag-lint*.exe in the 32-bit folders
    Copy-PipeModules <engine dir> <stage>       the pack step: validate, copy the shipped set, hash + bitness assert; throws

  Used by build\stage-pipemod.ps1, build\pack-lint-release.ps1, installer\Build-Installer.ps1 and guarded by
  tests\autotest\run_pipemod_layout_guard.ps1 (which also checks build_pipemod_all.bat builds this same set).
#>
. (Join-Path $PSScriptRoot 'PeImports.ps1')

$script:PipeModShipped = @(
  [pscustomobject]@{ Kind = 'firebird'; Platform = 'Win64'; Machine = 'x64'; Rel = 'modules\dl-data-firebird.exe' }
  [pscustomobject]@{ Kind = 'csv';      Platform = 'Win64'; Machine = 'x64'; Rel = 'modules\dl-data-csv.exe' }
  [pscustomobject]@{ Kind = 'excel';    Platform = 'Win64'; Machine = 'x64'; Rel = 'modules\dl-data-excel.exe' }
  [pscustomobject]@{ Kind = 'paradox';  Platform = 'Win32'; Machine = 'x86'; Rel = 'modules\x86\dl-data-paradox.exe' }
)
$script:PipeModTestOnly = 'dl-data-fake'

function Get-PipeModShipped { $script:PipeModShipped }

function Get-PipeModBuildOutput([string]$Repo, $Module, [string]$Config = 'Debug') {
  Join-Path $Repo ("src\tools\data-modules\{0}\{1}\{2}\dl-data-{0}.exe" -f $Module.Kind, $Module.Platform, $Config)
}

function Get-PipeModMachineOrError([string]$Path) {
  try { Get-PeMachine $Path } catch { "unreadable ($($_.Exception.Message))" }
}

function Test-PipeModLayout([string]$EngineDir, [switch]$RequireAll) {
  $problems = @()
  $mods = Join-Path $EngineDir 'modules'
  $x86 = Join-Path $mods 'x86'
  if (-not (Test-Path -LiteralPath $mods -PathType Container)) {
    if ($RequireAll) { $problems += "missing folder $mods" }
    return $problems
  }
  foreach ($f in @(Get-ChildItem -LiteralPath $mods -Recurse -File -Filter '*.exe')) {
    $dir = $f.DirectoryName.TrimEnd('\')
    $base = [IO.Path]::GetFileNameWithoutExtension($f.Name)
    if ($base -ieq $script:PipeModTestOnly) { $problems += "$($f.FullName): the test-only module is staged"; continue }
    if ($f.Name -notmatch '^dl-data-[a-z0-9]+\.exe$') { $problems += "$($f.FullName): not a dl-data-<kind>.exe"; continue }
    if ($dir -ieq $mods.TrimEnd('\')) { $want = 'x64' }
    elseif ($dir -ieq $x86.TrimEnd('\')) { $want = 'x86' }
    else { $problems += "$($f.FullName): outside modules\ and modules\x86\ (engine discovery never looks there)"; continue }
    $m = Get-PipeModMachineOrError $f.FullName
    if ($m -ne $want) { $problems += "$($f.FullName): is $m, expected $want" }
  }
  if ($RequireAll) {
    foreach ($s in $script:PipeModShipped) {
      $p = Join-Path $EngineDir $s.Rel
      if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { $problems += "missing shipped module $p" }
    }
  }
  $problems
}

function Test-PipeModForbiddenDirs([string]$Repo) {
  $problems = @()
  foreach ($d in 'third_party\dll-win32', 'third_party\dll') {
    $root = Join-Path $Repo $d
    if (-not (Test-Path -LiteralPath $root -PathType Container)) { continue }
    foreach ($f in @(Get-ChildItem -LiteralPath $root -Recurse -File -Filter '*.exe' -ErrorAction SilentlyContinue)) {
      if ($f.Name -like 'dl-data-*') { $problems += "$($f.FullName): a data module in a 32-bit engine folder"; continue }
      if ($f.Name -like 'drag-lint*') {
        $m = Get-PipeModMachineOrError $f.FullName
        if ($m -ne 'x64') { $problems += "$($f.FullName): a $m drag-lint*.exe in a 32-bit engine folder (wins bare-name resolution ahead of dll-win64)" }
      }
    }
  }
  $problems
}

function Copy-PipeModules([string]$EngineDir, [string]$Stage) {
  $problems = @(Test-PipeModLayout -EngineDir $EngineDir -RequireAll)
  if ($problems.Count) { throw ("data modules not packable: " + ($problems -join '; ')) }
  $copied = @()
  foreach ($s in $script:PipeModShipped) {
    $src = Join-Path $EngineDir $s.Rel
    $dst = Join-Path $Stage $s.Rel
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dst))
    [IO.File]::Copy($src, $dst, $true)
    $hs = (Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash
    $hd = (Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash
    if ($hs -ne $hd) { throw "packed $dst has SHA256 $hd, its source $src has $hs" }
    $m = Get-PipeModMachineOrError $dst
    if ($m -ne $s.Machine) { throw "packed $dst is $m, expected $($s.Machine)" }
    # Nothing ships a C runtime into modules\: a module that imports one would not start on a clean machine.
    $vc = @(Get-PeImports $dst | Where-Object { Test-VcRuntimeName $_ })
    if ($vc.Count) { throw "packed $dst imports a C runtime DLL ($($vc -join ', ')) that nothing ships beside it" }
    $copied += $s.Rel
  }
  $copied
}
