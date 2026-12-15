# drag-lint menu-tree --with-dfm guard (spec docs\superpowers\specs\2026-10-24-dxbar-menus.md):
# .dfm-declared menu surfaces (DevExpress bars, ribbon tabs, backstage, bar
# popups, VCL TMainMenu / TPopupMenu) become roots, and code-added bar links
# (local link, Bars[0] insert, `with` receiver, helper with the popup passed in)
# are grafted into them.
#
# Fixture tests\fixtures\formsmap-v9 (shared with run_forms_csv_v9.ps1).
#
# Cannot pass vacuously: the paths are compared cell by cell with
# expected-paths.txt (row count included) and a one-cell golden edit must be
# reported (positive control); every JSON value comes from a PARSED document,
# so a missing root yields $null and fails. Positive control for the flag:
# WITHOUT --with-dfm the code links stay external roots (popGrid, barLists),
# so a graft that ignored the flag would fail here.
#
# Usage: pwsh -File tests/autotest/run_menu_tree_dxbar.ps1 [-Exe <path>]
[CmdletBinding()]
param(
    [string] $Exe        = '',
    [string] $FixtureDir = '',
    [string] $WorkDir    = "$env:TEMP\drag-lint-menu-tree-dxbar-$PID"
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
# H01-AUTOWRAP (v152 DDFIX5): the work dir is removed in the finally below; DL_KEEP_WORKDIR=1 keeps it.
. (Join-Path $PSScriptRoot 'lib\WorkDirCleanup.ps1')
try {
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
if (-not $FixtureDir) { $FixtureDir = "$PSScriptRoot\..\fixtures\formsmap-v9" }
. (Join-Path $PSScriptRoot 'exe-hint.ps1')   # Get-ExeStartFailureHint (GUARD-0XC07B)
try {
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    $status = if ($Ok) { 'PASS' } else { 'FAIL' }
    $color  = if ($Ok) { 'Green' } else { 'Red' }
    Write-Host ("  [{0}] {1} {2}" -f $status, $Name, $Detail) -ForegroundColor $color
    if (-not $Ok) { $script:Failed = $true }
}
# rows as 'path|handler|confidence'; '## ...' header lines kept verbatim
function Get-Rows([string]$Text, [bool]$HasSource) {
    $rows = @()
    foreach ($line in ($Text -split "`r?`n")) {
        if ($line.Trim() -eq '') { continue }
        if ($line.StartsWith('## ')) { $rows += $line.Trim(); continue }
        $c = $line -split "`t"
        if ($HasSource -and $c.Count -eq 4) { $rows += "$($c[0])|$($c[1])|$($c[3])" }
        elseif ((-not $HasSource) -and $c.Count -eq 3) { $rows += "$($c[0])|$($c[1])|$($c[2])" }
        else { $rows += "<malformed: $line>" }
    }
    return ,$rows
}
function Compare-Rows($Want, $Got) {
    $bad = @()
    if ($Want.Count -ne $Got.Count) { $bad += "row count want $($Want.Count) got $($Got.Count)" }
    for ($i = 0; $i -lt $Want.Count; $i++) {
        $g = if ($i -lt $Got.Count) { $Got[$i] } else { '<no row>' }
        if ($Want[$i] -cne $g) { $bad += "row $($i + 1): want [$($Want[$i])] got [$g]" }
    }
    return ,$bad
}
# children as a pipeline (NOT wrapped in one array object: Where-Object over a wrapped array tests the whole array)
function Kids($Node) { if ($null -eq $Node) { return } foreach ($c in @($Node.children)) { $c } }

if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
New-Item -ItemType Directory $WorkDir | Out-Null
$fx = "$WorkDir\fx"
Copy-Item -LiteralPath (Resolve-Path $FixtureDir).Path -Destination $fx -Recurse
New-Item -ItemType Directory "$fx\_D-RAG" | Out-Null
[IO.File]::WriteAllText("$fx\_D-RAG\drag-lint-project.json", '{ "ownRoots": ["."] }')
$proj = "$fx\Demo9.dproj"
$db   = "$WorkDir\fixture9.sqlite"
& { $ErrorActionPreference = 'Continue'; & $Exe index $fx --db $db *> "$WorkDir\index.log" }
if ($LASTEXITCODE -ne 0) { $hint = Get-ExeStartFailureHint $LASTEXITCODE; if ($hint) { Write-Host "FATAL: $hint" -ForegroundColor Red }; Write-Host "FATAL: fixture index failed (exit $LASTEXITCODE)" -ForegroundColor Red; exit 2 }

# --- help names the flag ---
$help = (& { $ErrorActionPreference = 'Continue'; & $Exe menu-tree --help 2>&1 | ForEach-Object { "$_" } } | Out-String)
Check 'menu-tree --help lists --with-dfm' ($help -match '--with-dfm')

# --- paths, cell by cell ---
$want = Get-Rows (Get-Content "$fx\expected-paths.txt" -Raw) $false
Check 'golden has rows' ($want.Count -ge 15) "($($want.Count))"
$paths = (& { $ErrorActionPreference = 'Continue'; $dlErrFile = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath("$WorkDir\paths.err"); [IO.File]::WriteAllText($dlErrFile, ''); & $Exe menu-tree --project $proj --db $db --with-dfm --format paths 2>&1 | ForEach-Object { if ($_ -is [Management.Automation.ErrorRecord]) { [IO.File]::AppendAllText($dlErrFile, "$_" + [Environment]::NewLine) } else { $_ } } } | Out-String)
Check 'menu-tree --with-dfm --format paths exits 0' ($LASTEXITCODE -eq 0) "(exit $LASTEXITCODE) $(Get-Content "$WorkDir\paths.err" -Raw)"
$got = Get-Rows $paths $true
$bad = Compare-Rows $want $got
Check 'paths equal expected-paths.txt cell by cell' ($bad.Count -eq 0) (($bad | Select-Object -First 6) -join '; ')

# --- positive control: the comparer sees a one-cell change ---
$seeded = @($want)
$seeded[1] = $seeded[1] -replace '\|derived$', '|certain'
$ctl = Compare-Rows $seeded $got
Check 'positive control: a one-cell golden edit is reported' ($ctl.Count -ge 1) "($($ctl.Count) mismatch(es))"

# --- json: kinds, separators, idents, notes ---
$jsonText = (& { $ErrorActionPreference = 'Continue'; $dlErrFile = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath("$WorkDir\json.err"); [IO.File]::WriteAllText($dlErrFile, ''); & $Exe menu-tree --project $proj --db $db --with-dfm --format json 2>&1 | ForEach-Object { if ($_ -is [Management.Automation.ErrorRecord]) { [IO.File]::AppendAllText($dlErrFile, "$_" + [Environment]::NewLine) } else { $_ } } } | Out-String)
$j = $null
try { $j = $jsonText | ConvertFrom-Json | ForEach-Object { $_ } } catch { $j = $null }
Check 'json exits 0 and parses' ($null -ne $j)
$roots = @($j.roots)
function RootOf([string]$Ident) { $roots | Where-Object { $_.ident -ceq $Ident } | Select-Object -First 1 }
$lists = RootOf 'TfrmMain9.barLists'
Check 'barLists root: form + identPath = the .dfm' ($null -ne $lists -and $lists.form -ceq 'TfrmMain9' -and $lists.identPath -like '*\uMain9.dfm') "form [$($lists.form)] identPath [$($lists.identPath)]"
$lk = (Kids $lists | ForEach-Object { $_.kind }) -join ','
Check 'barLists children: item,separator,item,item' ($lk -ceq 'item,separator,item,item') $lk
$home9 = RootOf 'TfrmMain9.barHome'
$hk = (Kids $home9 | ForEach-Object { $_.kind }) -join ','
Check 'barHome children: header (TdxBarStatic), item' ($hk -ceq 'header,item') $hk
$mm = RootOf 'TfrmMain9.barMainMenu'
$setup = Kids $mm | Where-Object { $_.caption -ceq 'Setup' } | Select-Object -First 1
$sk = (Kids $setup | ForEach-Object { $_.kind }) -join ','
Check 'Setup submenu: item,separator,item (BeginGroup)' ($sk -ceq 'item,separator,item') $sk
$presets = @(Kids $mm)[0]
Check 'Presets inserted at 0 into Bars[0], kind submenu, derived' ($null -ne $presets -and $presets.caption -ceq 'Presets' -and $presets.kind -ceq 'submenu' -and $presets.confidence -ceq 'derived') "[$($presets.caption)/$($presets.kind)/$($presets.confidence)]"
$ext = @($j.external)
$extIds = ($ext | ForEach-Object { $_.ident }) -join ','
# dxbar2: a field link owner is keyed TClass.field -- two classes in uGridPopups9
# each own a popGridMenu field and must stay two roots (the bug merged them);
# the unit-global popGridMenu9 is not a field and keeps its bare name
Check 'external roots: popGridMenu9 + one per class for the popGridMenu field (form links grafted)' ($extIds -ceq 'popGridMenu9,TGridMenu9.popGridMenu,TTreeMenu9.popGridMenu') $extIds
$gp = $ext | Select-Object -First 1
$gk = (Kids $gp | ForEach-Object { $_.kind }) -join ','
Check 'popGridMenu9 children: submenu,separator,item' ($gk -ceq 'submenu,separator,item') $gk
function ExtOf([string]$Ident) { $ext | Where-Object { $_.ident -ceq $Ident } | Select-Object -First 1 }
$ga = ExtOf 'TGridMenu9.popGridMenu'
$tb = ExtOf 'TTreeMenu9.popGridMenu'
Check 'TGridMenu9.popGridMenu: identPath = uGridPopups9.pas' ($null -ne $ga -and $ga.identPath -like '*\uGridPopups9.pas') "[$($ga.identPath)]"
$gak = (Kids $ga | ForEach-Object { $_.kind }) -join ','
Check 'TGridMenu9.popGridMenu children: item,separator,submenu' ($gak -ceq 'item,separator,submenu') $gak
$tbk = (Kids $tb | ForEach-Object { $_.kind }) -join ','
Check 'TTreeMenu9.popGridMenu children: item,submenu,header' ($tbk -ceq 'item,submenu,header') $tbk
# cross-routine: the field sub-item is filled by FillLayouts (walked BEFORE the
# constructor that links it); the local sub-item is filled by AddViews(sub)
$pick = Kids $ga | Where-Object { $_.caption -ceq 'Pick Layout' } | Select-Object -First 1
$pk = (Kids $pick | ForEach-Object { "$($_.kind):$($_.caption)" }) -join ','
Check 'Pick Layout (field, filled in another method) is a submenu with Compact Layout' ($null -ne $pick -and $pick.kind -ceq 'submenu' -and $pk -ceq 'item:Compact Layout') "[$($pick.kind)] $pk"
Check 'no external root left for the sub-item field' (@($ext | Where-Object { $_.ident -match 'subLayouts' }).Count -eq 0) $extIds
$view = Kids $tb | Where-Object { $_.caption -ceq 'Pick View' } | Select-Object -First 1
$vk = (Kids $view | ForEach-Object { "$($_.kind):$($_.caption)" }) -join ','
Check "Pick View (passed to AddViews) holds the caller class's Flat View, not TGridMenu9.AddViews" ($vk -ceq 'item:Flat View') $vk
$exp = @(Kids $tb)[0]
Check "same-named handler resolves in the item's own class (TTreeMenu9.DoExport)" ($exp.handler -ceq 'uGridPopups9.TTreeMenu9.DoExport') "[$($exp.handler)]"
# decline: a sub-item filled by a routine the walk cannot follow stays a header, with a note
$subNotes = @(@($j.notes) | Where-Object { $_ -match '^sub-item without traced items' })
Check "NOTE sub-item without traced items names 'Recent Views'" ((@($subNotes | Where-Object { $_ -match "'Recent Views'" }).Count -eq 1)) (($subNotes) -join ' | ')
# positive control for the note: it names only the untraced sub-item, not the two that were followed
Check 'the sub-item note fires once (not for Pick Layout / Pick View / Select Layout)' ($subNotes.Count -eq 1) "($($subNotes.Count))"
$notes = @($j.notes)
Check 'NOTE unlinked bar item btnOrphan' (@($notes | Where-Object { $_ -match 'unlinked bar item' -and $_ -match 'btnOrphan' }).Count -eq 1) (($notes | Select-Object -First 4) -join ' | ')
Check 'NOTE dynamic caption' (@($notes | Where-Object { $_ -match '^dynamic caption' }).Count -ge 1)

# --- flag off: the walker's code links stay external roots ---
$offText = (& { $ErrorActionPreference = 'Continue'; $dlErrFile = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath("$WorkDir\off.err"); [IO.File]::WriteAllText($dlErrFile, ''); & $Exe menu-tree --project $proj --db $db --format json 2>&1 | ForEach-Object { if ($_ -is [Management.Automation.ErrorRecord]) { [IO.File]::AppendAllText($dlErrFile, "$_" + [Environment]::NewLine) } else { $_ } } } | Out-String)
$off = $null
try { $off = $offText | ConvertFrom-Json | ForEach-Object { $_ } } catch { $off = $null }
$offIds = @($off.external | ForEach-Object { $_.ident })
Check 'flag off: no dfm roots' ($null -ne $off -and @($off.roots).Count -eq 0) "($(@($off.roots).Count) roots)"
Check 'flag off: popGrid and barLists are external roots (form fields: keyed TfrmMain9.<field>)' (($offIds -ccontains 'TfrmMain9.popGrid') -and ($offIds -ccontains 'TfrmMain9.barLists')) ($offIds -join ',')

# --- stale .dfm: exit 3 ---
[IO.File]::AppendAllText("$fx\uMain9.dfm", "`r`n")
& { $ErrorActionPreference = 'Continue'; & $Exe menu-tree --project $proj --db $db --with-dfm --format paths *> "$WorkDir\stale.out" }
$staleExit = $LASTEXITCODE
$staleOut  = Get-Content "$WorkDir\stale.out" -Raw
# exit 3 alone is not enough: an unknown-argument failure also exits 3
Check 'a .dfm changed since indexing -> exit 3, names the .dfm' (($staleExit -eq 3) -and ($staleOut -match 'stale index') -and ($staleOut -match 'uMain9\.dfm')) "(exit $staleExit) $staleOut"

if ($script:Failed) { Write-Host 'menu-tree dxbar guard: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'menu-tree dxbar guard: PASS' -ForegroundColor Green
exit 0
}
catch {
    Write-Host "GUARD BROKEN: $($_.Exception.Message)" -ForegroundColor Red
    exit 2
}
} finally { Remove-WorkDir $WorkDir -Keep:($env:DL_KEEP_WORKDIR -eq '1') }
