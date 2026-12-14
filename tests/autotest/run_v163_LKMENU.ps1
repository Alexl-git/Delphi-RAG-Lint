#Requires -Version 7.3
<#
  run_v163_LKMENU.ps1 -- LK-MENU (drag-lint 1.63, K7): the lookup tier row and the lookup-source column of the Field
  Repository field dialog, the settings page line, the wiki "Tiers" sections.

  M  tests\plugin\fieldselect\FieldSelectTests.dpr (built with build\_build_plugin_fieldselect_tests_local.bat): the model
     cases of TestLookupSource (ApplyLookupSource, LookupTier, LookupTierText) -- the run must print no FAIL line
  S  source anchors that cannot be built without ToolsAPI: the dialog has the column and the tier row, the command runs
     `repo lookup-source --form --json` before the dialog, the General options page names the key, the wiki pages carry
     the Tiers sections

  A MISSING toolchain or test exe is a FAIL, never a skip. Parameters: -Repo (default: two levels above this script),
  -SkipBuild (reuse -OutDir)
#>
[CmdletBinding()]
param([string]$Repo = '', [string]$OutDir = '', [switch]$SkipBuild)
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
$ownOut = -not $OutDir
if (-not $OutDir) { $OutDir = Join-Path $env:TEMP "dl-v163-lkmenu-$PID" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$n, [bool]$ok, [string]$d = '') {
  Write-Host ("[{0}] {1} {2}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $n, $(if ($ok) { '' } else { $d }))
  if (-not $ok) { $script:Failed = $true }
}
function ReadAll([string]$rel) { [IO.File]::ReadAllText((Join-Path $Repo $rel)) }
Write-Host '== v163 LK-MENU ==' -ForegroundColor Cyan
[IO.Directory]::CreateDirectory($OutDir) | Out-Null
$bin = Join-Path $OutDir 'FieldSelectTests.exe'
if (-not $SkipBuild) {
  $bat = Join-Path $Repo 'build\_build_plugin_fieldselect_tests_local.bat'
  $blog = Join-Path $OutDir 'build.log'
  $p = Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $bat + '" "' + $OutDir + '" > "' + $blog + '" 2>&1"') -PassThru -NoNewWindow; $null = $p.Handle
  $p.WaitForExit()
  $bl = Get-Content -LiteralPath $blog -Raw
  Check 'M0 model tests build' (($bl -match 'MODEL_EXITCODE=0') -and ($bl -notmatch '\[dcc\w*\] Error|Error: E\d+')) ($bl -split "`n" | Select-String 'Error' | Select-Object -First 5 | Out-String)
}
if (Test-Path -LiteralPath $bin) {
  $out = & { $ErrorActionPreference = 'Continue'; & $bin 2>&1 } | Out-String
  Check 'M1 model cases pass, TestLookupSource ran' (($LASTEXITCODE -eq 0) -and ($out -match 'fail=0') -and ($out -match 'tier row text 3')) $out
} else { Check 'M1 test exe exists' $false $bin }
$plug = 'src\delphi-plugin\'
$dlg = ReadAll ($plug + 'DragLint.Plugin.FieldSelectDialog.pas')
$cmd = ReadAll ($plug + 'DragLint.Plugin.Cmd.FieldRepo.pas')
$opt = ReadAll ($plug + 'DragLint.Plugin.OptionsFrames.pas')
Check 'S1 dialog has the Lookup source column' ($dlg -match "AddColumn\('Lookup source'")
Check 'S2 dialog hint carries the tier row' ($dlg -match 'LookupTierText\(pSelection\.LookupTier\)')
Check 'S3 the cells carry Source in the column order' ($dlg -match 'UsageText\(FSelection\[VI\]\.Used\), FSelection\[VI\]\.Source,')
Check 'S4 lookup-source run before the dialog' (($cmd -match "SUB_LOOKUP_SOURCE, Form\.Project,\s+'--form ' \+ AnsiQuotedStr\(Form\.Dfm") -and ($cmd -match 'ApplyLookupSource\(pOutput, Dataset\)') -and ($cmd -match 'ShowFieldsWithLookup\(Form, Dataset, Title, Selection\)'))
Check 'S5 the run is a report: no --apply, no --select' ($cmd -notmatch "SUB_LOOKUP_SOURCE, Form\.Project,[^\r\n]*\r?\n[^\r\n]*(--apply|--select)")
Check 'S6 settings page names fieldrepo.lookup.tier' ($opt -match 'fieldrepo\.lookup\.tier')
$wiki1 = ReadAll 'docs\wiki\repo-lookup-source.md'
$wiki2 = ReadAll 'docs\wiki\field-repository-forms.md'
Check 'S7 repo-lookup-source.md has Tiers' ($wiki1 -match '(?m)^## Tiers')
Check 'S8 field-repository-forms.md has Tiers' ($wiki2 -match '(?m)^## Tiers')
$dpk = ReadAll ($plug + 'dclDragLintWizard.dpk')
Check 'S9 dpk still lists FieldSelectDialog and Model' (($dpk -match 'FieldSelectDialog') -and ($dpk -match 'FieldSelectModel'))
if ($script:Failed) { Write-Host 'LKMENU: FAIL' -ForegroundColor Red; exit 1 }
# 1.69 TEMPLEAK2 (INBOX-test-temp-dl-folder-leak): a passing run takes its default work folder with it (a failing run keeps it for diagnosis).
if ($ownOut) { try { [IO.Directory]::Delete($OutDir, $true) } catch { Write-Host "NOTE work folder not deleted: $OutDir" } }
Write-Host 'LKMENU: PASS' -ForegroundColor Green
