<#
  run_v167_DOTFIX.ps1 -- 1.67 DOTFIX: ONE lookup order for Graphviz dot.exe in the test helpers.
  tests\autotest\lib\DotExe.ps1 walks: (1) env DRAGLINT_DOT, (2) settings.json "dot" key, (3) PATH,
  (4) C:\Program Files\Graphviz\bin, then C:\Projects\GraphWiz\*\bin (newest). No hit -> '' and the runner SKIPs.
  The engine (DRagLint.Charts.Tools.ResolveGraphvizDot) walks the same order minus the developer folder
  (no developer path ships in the exe, run_v167_dot_default_guard S1).
    H1 env wins over settings, PATH and known folders      H2 env naming a missing file falls through
    H3 settings "dot" beats PATH                           H4 PATH beats known folders
    H5 %ProgramFiles%-style root beats GraphWiz            H6 GraphWiz: newest of several versions
    H7 nothing found -> ''  (positive control for the SKIP)
    R1 no runner carries a hard-coded GraphWiz path        R2 an unfindable -Dot makes a runner SKIP, exit 0
  Usage: pwsh -File tests\autotest\run_v167_DOTFIX.ps1     Exit 0 pass, 1 fail.
#>
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$helper = Join-Path $PSScriptRoot 'lib\DotExe.ps1'
$script:Fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { Write-Host "  [PASS] $Name" -ForegroundColor Green } else { $script:Fail++; Write-Host "  [FAIL] $Name  $Detail" -ForegroundColor Red }
}
$work = Join-Path ([IO.Path]::GetTempPath()) ('v167-dotfix-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
[void][IO.Directory]::CreateDirectory($work)
function Fake([string]$Dir) { [void][IO.Directory]::CreateDirectory($Dir); $f = Join-Path $Dir 'dot.exe'; [IO.File]::WriteAllText($f, ''); $f }
try {
  Check 'helper exists' (Test-Path -LiteralPath $helper)
  $none = Join-Path $work 'none'
  function Walk([hashtable]$P) { try { "$(& $helper @P)" } catch { "ERR: $_" } }
  $envDot = Fake "$work\env"; $pathDot = Fake "$work\path"; $pfDot = Fake "$work\pf\Graphviz\bin"
  $gw = "$work\gw"; $gwOld = Fake "$gw\Graphviz-15.0.0-win64\bin"; $gwNew = Fake "$gw\Graphviz-16.1.0-win64\bin"
  $setPath = Join-Path $work 'settings.json'; $setDot = Fake "$work\set"
  [IO.File]::WriteAllText($setPath, (@{ dot = $setDot } | ConvertTo-Json))
  $base = @{ EnvValue = ''; SettingsPath = $none; PathValue = ''; KnownDirs = @(); GraphWizRoots = @() }
  function With([hashtable]$Over) { $h = $base.Clone(); foreach ($k in $Over.Keys) { $h[$k] = $Over[$k] }; $h }
  $all = @{ EnvValue = $envDot; SettingsPath = $setPath; PathValue = "$work\path"; KnownDirs = @("$work\pf\Graphviz\bin"); GraphWizRoots = @($gw) }
  Check 'H1 env wins' ((Walk (With $all)) -eq $envDot) (Walk (With $all))
  $a = $all.Clone(); $a.EnvValue = "$work\missing\dot.exe"
  Check 'H2 env naming a missing file falls through to settings' ((Walk (With $a)) -eq $setDot)
  $a.EnvValue = ''
  Check 'H3 settings "dot" beats PATH' ((Walk (With $a)) -eq $setDot)
  $a.SettingsPath = $none
  Check 'H4 PATH beats known folders' ((Walk (With $a)) -eq $pathDot)
  $a.PathValue = ''
  Check 'H5 known folder beats GraphWiz' ((Walk (With $a)) -eq $pfDot)
  $a.KnownDirs = @()
  Check 'H6 GraphWiz newest version' ((Walk (With $a)) -eq $gwNew) (Walk (With $a))
  Check 'H7 nothing found -> empty' ((Walk (With @{})) -eq '')

  $hits = @(Get-ChildItem -LiteralPath $PSScriptRoot -File -Filter *.ps1 | Where-Object { $_.Name -notin 'run_v167_DOTFIX.ps1', 'run_v167_dot_default_guard.ps1', 'run_shipped_docs_private_paths_guard.ps1' } |
    Select-String -SimpleMatch -Pattern 'GraphWiz\Graphviz')
  Check 'R1 no runner hard-codes the GraphWiz folder' ($hits.Count -eq 0) (($hits | ForEach-Object { "$($_.Filename):$($_.LineNumber)" }) -join ', ')

  # R2 (2.2 PSF22A2): run_v161_SITE2_depth.ps1 is retired into DLT.T3s2.Site2Depth, whose SetupFixture/tests end with Assert.Pass('SKIP: ' + DotSkipReason) when DotExe is empty; pin that skip branch in the twin source
  $twin = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot '..\dltester\areas\t3s2\DLT.T3s2.Site2Depth.pas')
  Check 'R2 unfindable dot: the Site2Depth twin SKIPs (DotExe empty -> Assert.Pass SKIP: DotSkipReason)' (($twin -match "if DotExe = '' then") -and ($twin -match "Assert\.Pass\('SKIP: ' \+ DotSkipReason\)"))
} finally { [IO.Directory]::Delete($work, $true) }
if ($script:Fail) { Write-Host "run_v167_DOTFIX: $script:Fail FAILED" -ForegroundColor Red; exit 1 }
Write-Host 'run_v167_DOTFIX: all PASS' -ForegroundColor Green; exit 0
