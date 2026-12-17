<#
  run_release_pack_payload_guard.ps1 -- everything build\pack-lint-release.ps1
  claims to ship must EXIST, and the component converter must still be in the list.

  WHY THIS EXISTS
  ---------------
  Until 2026-09-09 the release archive contained drag-lint.exe, the parser DLLs,
  rules\ and five documents. The component converter -- ConvRulesEditor.exe, the
  starter rule books, casts.castlib and the converter docs -- existed ONLY in this
  checkout. Nothing was broken; the feature simply never left the building, and no
  test could notice, because a release is judged by what it contains and there was
  no statement anywhere of what it was supposed to contain.

  So the pack script's Copy-Item list IS that statement, and this runner holds it
  to two things a silent regression would violate:

    1  every literal source path it copies exists in the repo (a wildcard must
       match at least one file). $ErrorActionPreference=Stop already makes the
       pack FAIL on a missing source -- but only at release time, on the one day
       nobody wants to debug a path. This moves that failure into the battery.

    2  the converter payload is still listed at all. Check 1 alone cannot see a
       DELETION: remove the whole converter block and every remaining path still
       exists, so check 1 goes green over a release that quietly dropped the
       feature again. Check 2 is the positive control -- it is the assertion that
       fails if this guard's whole reason for existing is undone.

  WHAT IT DELIBERATELY DOES NOT DO
  --------------------------------
  It does not build, and it does not run the pack. Both build outputs the pack
  copies -- src\cli\<Plat>\Release\drag-lint.exe and ConvRulesEditor.exe -- are
  gitignored and absent from a clean checkout, so asserting they exist would fail
  on exactly the machine that has not built yet. They are SKIPPED AND NAMED below,
  never silently dropped: a skip nobody can see is how the missing payload lasted
  as long as it did.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$repo   = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$script:Failed = $false

function Check([string]$What, [bool]$Ok, [string]$Detail) {
  if ($Ok) { Write-Host ("  PASS  {0}" -f $What) }
  else     { Write-Host ("  FAIL  {0}  -- {1}" -f $What, $Detail) -ForegroundColor Red
             $script:Failed = $true }
}

$pack = Join-Path $repo 'build\pack-lint-release.ps1'
if (-not (Test-Path -LiteralPath $pack)) {
  Write-Host "RELEASE PACK PAYLOAD GUARD: FAIL -- build\pack-lint-release.ps1 is missing" -ForegroundColor Red
  exit 1
}
$text = Get-Content -LiteralPath $pack -Raw

Write-Host 'check 1 -- every literal source the pack copies exists'

# Only `Join-Path $repo "<literal>"` forms are checked. A capture containing '$'
# is interpolated at run time (the per-platform exe and the DLL loop), so it is
# reported as a skip rather than guessed at.
$paths   = [regex]::Matches($text, 'Join-Path\s+\$repo\s+"([^"]+)"') |
           ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique
$skipped = @()
$checked = 0

foreach ($p in $paths) {
  if ($p -match '\$')     { $skipped += "$p (interpolated at run time)"; continue }
  if ($p -match '\.exe$') { $skipped += "$p (build output, gitignored)"; continue }
  if ($p -match '^WWW\\' -and -not (Test-Path -LiteralPath (Join-Path $repo 'WWW'))) { $skipped += "$p (WWW is its own local repo, absent on this checkout)"; continue }

  $full = Join-Path $repo $p
  if ($p -match '[\*\?]') {
    $hit = @(Get-ChildItem -Path $full -ErrorAction SilentlyContinue)
    Check "$p matches at least one file" ($hit.Count -gt 0) 'wildcard matched nothing'
  } else {
    Check "$p exists" (Test-Path -LiteralPath $full) 'no such file in the repo'
  }
  $checked++
}
Write-Host ("  ({0} literal path(s) checked)" -f $checked)
foreach ($s in $skipped) { Write-Host ("  NOTE  skipped {0}" -f $s) -ForegroundColor DarkGray }

Write-Host ''
Write-Host 'check 2 -- the component converter is still in the payload'

# Each entry is the substring that proves one piece of the converter reaches the
# archive. Matched against the script SOURCE, so deleting a Copy-Item fails here
# even though the file it copied still exists on disk.
$required = @(
  @{ What = 'the editor exe is copied';          Needle = 'ConvRulesEditor.exe") $stg' }
  @{ What = 'the editor is built by the pack';   Needle = '_build_convrules_editor_local.bat' }
  @{ What = 'the editor build is gated';         Needle = 'BUILD_EXITCODE=0' }
  @{ What = 'the editor manual is copied';       Needle = 'convrules-editor-manual.md' }
  @{ What = 'the DSL reference is copied';       Needle = 'convrules-dsl.md' }
  @{ What = 'the starter rule books are copied'; Needle = 'convrules\sample.rules' }
  @{ What = 'casts.castlib is copied';           Needle = 'casts.castlib' }
)
foreach ($r in $required) {
  Check $r.What ($text.Contains($r.Needle)) ("build\pack-lint-release.ps1 no longer contains: " + $r.Needle)
}

# The catalog index stores ABSOLUTE paths into the build machine's checkout, so
# shipping it hands the user a coverage index pointing at folders they do not
# have. Its absence is a DECISION; assert it stays one.
Check 'convrules-catalog.index is NOT shipped' (-not $text.Contains('convrules-catalog.index")')) 'the catalog index carries absolute build-machine paths and must not be packed'

Write-Host ''
Write-Host 'check 3 -- featuregen (a developer tool) is NOT in the payload'

# featuregen.exe regenerates the repo's docs from features\; it needs a repository clone and
# the registry, so it never ships (spec criterion 12). The pack script may RUN it through
# tools\featuregen-gate.ps1 (a gate) but must never name the exe or copy its folder.
Check 'build\pack-lint-release.ps1 does not name featuregen.exe' (-not ($text -match 'featuregen\.exe')) 'the pack script mentions featuregen.exe -- the tool must not be packed'
Check 'build\pack-lint-release.ps1 does not copy src\tools\featuregen' (-not ($text -match 'src\\tools\\featuregen')) 'the pack script reaches into src\tools\featuregen'
Check 'the pack script runs the gate, which is where featuregen is called' ($text.Contains('featuregen-gate.ps1')) 'the pack script no longer gates on the generated pages'
Write-Host ''
Write-Host 'check 4 -- the offline feature list ships beside the engine'

# The IDE help line reads <engine dir>\help\dl\index.json first (spec
# docs\superpowers\specs\2026-10-23-ide-help-line-design.md 3.2); the website does
# not serve the JSON, so an installed plugin has no other copy of the list.
Check 'WWW\help\dl\index.json is copied' ($text.Contains('Join-Path $repo "WWW\help\dl\index.json"')) 'the help line would show "(feature list not installed)" in every release'
Check '... into <stage>\help\dl\index.json' ($text.Contains('Join-Path $stg "help\dl\index.json"')) 'the plugin looks for <engine dir>\help\dl\index.json'
Write-Host ''
Write-Host 'check 5 -- the setup carries what the zips carry beside the engine'

# 1.54: the first setup built had neither casts.castlib, nor the rule books, nor the help line's
# feature list, although the zips did. Each line is matched on the [Files] entry of
# installer\drag-lint.iss; the folder matters (the editor, convert-apply and the plugin look there).
$iss = [IO.File]::ReadAllLines((Join-Path $repo 'installer\drag-lint.iss'))
function Get-IssHits([string[]]$Lines, [string]$Rx) { @($Lines | Where-Object { $_ -match $Rx }).Count }
$setup = @(
  @('casts.castlib beside the engine',       '^Source: "\{#CastLib\}";\s+DestDir: "\{app\}\\bin";\s+Components: core;'),
  @('sample.rules',                          '^Source: "\{#Books\}\\sample\.rules";\s+DestDir: "\{app\}\\bin\\convrules";'),
  @('BDE-to-FireDAC.rules',                  '^Source: "\{#Books\}\\BDE-to-FireDAC\.rules";\s+DestDir: "\{app\}\\bin\\convrules";'),
  @('vendor\FireDAC_Migrate_BDE.rules',      '^Source: "\{#Books\}\\vendor\\FireDAC_Migrate_BDE\.rules";\s+DestDir: "\{app\}\\bin\\convrules\\vendor";'),
  @('vendor\FireDAC_Rename_Units.rules',     '^Source: "\{#Books\}\\vendor\\FireDAC_Rename_Units\.rules";\s+DestDir: "\{app\}\\bin\\convrules\\vendor";'),
  @('vendor\README.md',                      '^Source: "\{#Books\}\\vendor\\README\.md";\s+DestDir: "\{app\}\\bin\\convrules\\vendor";'),
  @('help\dl\index.json beside the engine',  '^Source: "\{#HelpIndex\}";\s+DestDir: "\{app\}\\bin\\help\\dl";\s+DestName: "index\.json"')
)
foreach ($s in $setup) {
  Check "setup ships $($s[0])" ((Get-IssHits $iss $s[1]) -eq 1) "no [Files] line matches $($s[1])"
}
# every file of convrules\vendor the zips take by wildcard is named in the .iss
foreach ($v in Get-ChildItem -LiteralPath (Join-Path $repo 'convrules\vendor') -File) {
  Check "setup names convrules\vendor\$($v.Name)" ((Get-IssHits $iss ('^Source: "\{#Books\}\\vendor\\' + [regex]::Escape($v.Name) + '"')) -eq 1) 'the zips ship it, the setup does not'
}
# upgrade / uninstall of a text file the user may have edited: every book is kept, in both directions
$books = @($iss | Where-Object { $_ -match '^Source: "\{#(CastLib|Books)' -and $_ -notmatch 'README\.md' })
Check 'every book has KeepEditedBook (upgrade keeps an edited copy)' (@($books | Where-Object { $_ -notmatch 'BeforeInstall: KeepEditedBook\(' }).Count -eq 0 -and $books.Count -eq 5) "books=$($books.Count)"
$released = Get-IssHits $iss '^\s+ReleaseBook\('
Check 'every book has a ReleaseBook (uninstall keeps an edited copy)' ($released -eq $books.Count) "ReleaseBook calls=$released"
Check 'uninstall calls ReleaseBooks before the files go' ((Get-IssHits $iss 'CurUninstallStep = usUninstall then ReleaseBooks') -eq 1) 'not called'
# positive control: the same check fails on a copy without the line
$cut = @($iss | Where-Object { $_ -notmatch $setup[0][1] })
Check 'control: without its line the castlib check fails' ((Get-IssHits $cut $setup[0][1]) -eq 0 -and $cut.Count -eq $iss.Count - 1) 'the check cannot fail'
Write-Host ''
Write-Host 'check 6 -- the DL Console (dl-console.exe + console-commands.json) ships in the zip and the setup, and a missing file stops both'

# v170 CONSOLE-S2D. The console reads its command data BESIDE the engine, so the pair travels together: zip root, {app}\bin.
$bi    = [IO.File]::ReadAllText((Join-Path $repo 'installer\Build-Installer.ps1'))
$stage = [IO.File]::ReadAllText((Join-Path $repo 'build\stage-installer-engine.ps1'))
$norm  = [IO.File]::ReadAllText((Join-Path $repo 'build\build_draglint_win64.bat'))
Check 'pack builds the console Release'                  ($text.Contains('build_dl_console.bat') -and $text -match 'build_dl_console\.bat[^\r\n]*" Release') 'no Release build of dl-console'
Check 'pack stages dl-console.exe beside the engine'     ($text -match 'stage-engine\.ps1[^\r\n]*dl-console\.exe[^\r\n]*dll-win64\\dl-console\.exe') 'dll-win64\dl-console.exe is not staged'
Check 'pack copies dl-console.exe into the zip'          ($text.Contains('"third_party\dll-win64\dl-console.exe") $stg')) 'not copied'
Check 'pack copies console-commands.json into the zip'   ($text.Contains('"features\generated\console-commands.json") $stg')) 'not copied'
Check 'pack REQUIRES dl-console.exe in the finished zip' ($text -match "foreach \(\`$need in '[^)]*'dl-console\.exe'") 'the exe is not in the required list'
Check 'pack REQUIRES console-commands.json in the zip'   ($text -match "foreach \(\`$data in 'console-commands\.json'\)") 'the data file is not in the required list'
Check 'normal build stages dl-console.exe + the json'    ($norm.Contains('build_dl_console.bat') -and $norm.Contains('dll-win64\dl-console.exe') -and $norm.Contains('console-commands.json')) 'build_draglint_win64.bat does not stage them'
$consoleSetup = @(
  @('dl-console.exe',          '^Source: "\{#EngineDir\}\\dl-console\.exe";\s+DestDir: "\{app\}\\bin";\s+Components: console;'),
  @('console-commands.json',   '^Source: "\{#EngineDir\}\\console-commands\.json";\s+DestDir: "\{app\}\\bin";\s+Components: console;'),
  @('the console component',   '^Name: "console";\s+Description: "DL Console'),
  @('a Start menu entry',      '^Name: "\{group\}\\DL Console";\s+Filename: "\{app\}\\bin\\dl-console\.exe";.*Components: console')
)
foreach ($s in $consoleSetup) { Check "setup has $($s[0])" ((Get-IssHits $iss $s[1]) -eq 1) "no .iss line matches $($s[1])" }
Check 'the Start menu line sits in an [Icons] section'   ((Get-IssHits $iss '^\[Icons\]') -eq 1) 'no [Icons] section'
Check 'Build-Installer needs dl-console.exe + the json'  ($bi.Contains('"$EngineDir\dl-console.exe"') -and $bi.Contains('"$EngineDir\console-commands.json"')) 'a missing console file would not stop the setup'
Check 'Build-Installer checks dl-console.exe imports'    ($bi.Contains("'dl-console.exe'")) 'its C runtime imports are not checked'
Check 'stage-installer-engine copies both'               ($stage.Contains("'dl-console.exe'") -and $stage.Contains("'console-commands.json'")) 'the staged engine folder would lack them'
$cutIcons = @($iss | Where-Object { $_ -notmatch $consoleSetup[3][1] })
Check 'control: without its line the Start menu check fails' ((Get-IssHits $cutIcons $consoleSetup[3][1]) -eq 0 -and $cutIcons.Count -eq $iss.Count - 1) 'the check cannot fail'

# Runtime: the staging step refuses a source folder that lacks either file, and names it. The fixture holds every file the
# script copies as an empty file; the script stops at the first missing one, long before it opens any of them.
$listM = [regex]::Match($stage, '(?s)\$files\s*=\s*@\((.*?)\)\s*\r?\n')
$names = @([regex]::Matches($listM.Groups[1].Value, "'([^']+)'") | ForEach-Object { $_.Groups[1].Value })
Check 'the staging script lists the console files'         ($names -contains 'dl-console.exe' -and $names -contains 'console-commands.json' -and $names.Count -ge 14) ("names=" + $names.Count)
$scratch = Join-Path ([IO.Path]::GetTempPath()) ('dl-ship-guard-' + [Guid]::NewGuid().ToString('N'))
try {
  foreach ($omit in @('dl-console.exe', 'console-commands.json', '')) {
    $src = Join-Path $scratch ("src-" + $(if ($omit) { $omit } else { 'all' }))
    [IO.Directory]::CreateDirectory($src) | Out-Null
    foreach ($n in $names) { if ($n -ne $omit) { [IO.File]::WriteAllBytes((Join-Path $src $n), [byte[]]@()) } }
    $fake = Join-Path $scratch 'drag-lint.exe'
    [IO.File]::WriteAllBytes($fake, [byte[]]@())
    $out = & pwsh -NoProfile -File (Join-Path $repo 'build\stage-installer-engine.ps1') -OutDir (Join-Path $scratch ("out-" + [IO.Path]::GetFileName($src))) -SourceDir $src -EngineExe $fake 2>&1 | Out-String
    $code = $LASTEXITCODE
    if ($omit) { Check "staging without $omit fails and names it" (($code -eq 1) -and $out.Contains($omit)) "exit=$code out=$($out.Trim())" }
    else       { Check 'control: with both files staging gets past the file list' (($code -eq 1) -and $out -match 'source folder missing' -and -not ($out -match 'source file missing')) "exit=$code out=$($out.Trim())" }
  }
} finally { if (Test-Path -LiteralPath $scratch) { [IO.Directory]::Delete($scratch, $true) } }
Write-Host ''
if ($script:Failed) { Write-Host 'RELEASE PACK PAYLOAD GUARD: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'RELEASE PACK PAYLOAD GUARD: PASS' -ForegroundColor Green
exit 0
