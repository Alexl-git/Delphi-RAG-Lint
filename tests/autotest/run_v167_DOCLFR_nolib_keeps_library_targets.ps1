<#
  run_v167_DOCLFR_nolib_keeps_library_targets.ps1 -- 1.67 lane DOC-LFR, row D1.

  Pins the 1.52 EXTR H1 rule that docs\wiki\library-first-resolve.md states: a resolve pass
  run WITHOUT a library store KEEPS the library targets (refs.external_target /
  refs.external_kind) of the last library run -- it does not clear them. Until 1.67 the page
  said the opposite ("a resolve pass run without it clears them"); the existing runners pin
  the rule for call / member-access targets only (run_v1511_CLI_f3_..., run_v152_EXTR_resolve
  r2), not for the library-read stream (value / parenless-call / proc-value) nor the 1.67
  type-use stream (type), whose early Exit is the rule
  (TSQLiteSymbolStore.ResolveLibraryReadRefs / ResolveLibraryTypeUseRefs).

  Fixture: tests\autotest\fixtures\v1511-RES (shared with run_v1511_RES_*.ps1), built with
  --library-db into proj.sqlite. Every index run passes --db under -WorkDir.

    s1  sanity: the library run wrote every kind this runner pins
    c1  `index <code> --db <copy> --resolve-only` (no library store): every library READ target
        (value, parenless-call, proc-value) is still there, row for row
    c2  ... every type_use target (type) is still there
    c3  ... every call / member-access target is still there
    c4  ... and stderr says so: "library bindings are kept from the last library run"
    p1  POSITIVE CONTROL: the same sources indexed with NO library store hold no read /
        type_use target -- the library store makes them, not the fixture
    p2  POSITIVE CONTROL: --resolve-only WITH a stand-in library that declares none of the
        names clears the read and type_use targets, and the c1/c2 comparison reports them
        lost -- the comparison can fail, and clearing belongs to a library pass

  Usage: pwsh -File tests\autotest\run_v167_DOCLFR_nolib_keeps_library_targets.ps1 -Exe <drag-lint.exe>
  Run from a NEUTRAL CWD, pwsh 7.
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory)][string]$Exe,   # no default engine: a runner must never silently test third_party\dll-win64
  [string]$WorkDir = '',
  [switch]$Quiet
)
# Defaults that need $env / $PID are resolved HERE, not in param() (Windows PowerShell 5 -File quirk).
if (-not $WorkDir) { $WorkDir = Join-Path $env:TEMP ("draglint_v167_doclfr_" + $PID) }
$ErrorActionPreference = 'Stop'
$script:fail = 0
function Check([bool]$Ok, [string]$What, [string]$Detail = '') {
  if ($Ok) { if (-not $Quiet) { Write-Host "PASS  $What" } }
  else     { Write-Host "FAIL  $What  $Detail" -ForegroundColor Red; $script:fail++ }
}
function WriteAscii([string]$Path, [string]$Text) {
  [IO.File]::WriteAllText($Path, ($Text -replace "`r`n", "`n" -replace "`n", "`r`n"), (New-Object System.Text.ASCIIEncoding))
}
. (Join-Path $PSScriptRoot 'fixtures\v1511-RES\common.ps1')

$exePath = (Resolve-Path $Exe).Path
$readKinds = @('value', 'parenless-call', 'proc-value')

# One line per ref that carries a library target; the list keeps duplicates, so Compare-Object
# counts every lost or changed row.
function Snap($Refs, [scriptblock]$Filter) {
  return ,@($Refs | Where-Object { $_.Target -ne '' } | Where-Object $Filter |
            ForEach-Object { "$($_.File)|$($_.Encl)|$($_.Line)|$($_.Kind)|$($_.Name)|$($_.Receiver)=$($_.Target)[$($_.XKind)]" })
}
function Lost($Before, $After) { return @(Compare-Object $Before $After).Count }
$isRead = { $_.Kind -eq 'read' }
$isType = { $_.Kind -eq 'type_use' }
$isCall = { $_.Kind -in 'call', 'member-access' }

Push-Location $env:TEMP
try {
  $fx   = Build-ResFixture $exePath $WorkDir
  $code = Join-Path $WorkDir 'code'
  $refs = Get-ResRefs $exePath $fx.Proj

  $libRead = Snap $refs $isRead
  $libType = Snap $refs $isType
  $libCall = Snap $refs $isCall
  $kindsSeen = @($refs | Where-Object { $_.Kind -eq 'read' -and $_.Target -ne '' } | ForEach-Object XKind | Sort-Object -Unique)
  $missing = @($readKinds | Where-Object { $kindsSeen -notcontains $_ })
  Check (($missing.Count -eq 0) -and ($libType.Count -gt 0) -and ($libCall.Count -gt 0)) `
        "s1 sanity: the library run wrote read targets of every kind ($($readKinds -join ', ')), type_use and call targets" `
        "missing read kinds: '$($missing -join ',')'; reads=$($libRead.Count) types=$($libType.Count) calls=$($libCall.Count)"

  # ---- c1-c4: a resolve pass with NO library store keeps them
  $keep = Join-Path $WorkDir 'keep.sqlite'
  Copy-Item -LiteralPath $fx.Proj -Destination $keep
  $log = (& { $ErrorActionPreference = 'Continue'; & $exePath index $code --db $keep --resolve-only 2>&1 | ForEach-Object { "$_" } }) -join "`n"
  $after = Get-ResRefs $exePath $keep
  $aRead = Snap $after $isRead; $aType = Snap $after $isType; $aCall = Snap $after $isCall
  $n = Lost $libRead $aRead
  Check (($libRead.Count -gt 0) -and ($n -eq 0)) "c1 no-library resolve pass keeps every library READ target ($($libRead.Count))" "after=$($aRead.Count) differing=$n"
  $n = Lost $libType $aType
  Check (($libType.Count -gt 0) -and ($n -eq 0)) "c2 no-library resolve pass keeps every type_use target ($($libType.Count))" "after=$($aType.Count) differing=$n"
  $n = Lost $libCall $aCall
  Check (($libCall.Count -gt 0) -and ($n -eq 0)) "c3 no-library resolve pass keeps every call / member-access target ($($libCall.Count))" "after=$($aCall.Count) differing=$n"
  Check ($log -match 'library bindings are kept from the last library run') "c4 stderr warns that the library bindings are kept" $log

  # ---- p1: without a library store nothing is written in the first place
  $bare = Get-ResRefs $exePath $fx.NoLib
  $leak = @($bare | Where-Object { ($_.Kind -in 'read', 'type_use') -and $_.Target -ne '' })
  Check ($leak.Count -eq 0) "p1 POSITIVE CONTROL: a DB never resolved against the library holds no read / type_use target" "rows=$($leak.Count)"

  # ---- p2: a library pass that answers nothing DOES clear them -- the comparison can fail
  $lib2Dir = Join-Path $WorkDir 'lib2'
  New-Item -ItemType Directory -Force $lib2Dir | Out-Null
  WriteAscii (Join-Path $lib2Dir 'ResLibOther.pas') "unit ResLibOther;`n`ninterface`n`nprocedure OtherProc;`n`nimplementation`n`nprocedure OtherProc;`nbegin`nend;`n`nend.`n"
  $lib2 = Join-Path $WorkDir 'lib2.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $exePath index $lib2Dir --db $lib2 *> $null }
  $clr = Join-Path $WorkDir 'clear.sqlite'
  Copy-Item -LiteralPath $fx.Proj -Destination $clr
  & { $ErrorActionPreference = 'Continue'; & $exePath index $code --db $clr --resolve-only --library-db $lib2 *> $null }
  $cl = Get-ResRefs $exePath $clr
  $cRead = Snap $cl $isRead; $cType = Snap $cl $isType
  $nr = Lost $libRead $cRead; $nt = Lost $libType $cType
  Check (($cRead.Count -eq 0) -and ($cType.Count -eq 0) -and ($nr -eq $libRead.Count) -and ($nt -eq $libType.Count)) `
        "p2 POSITIVE CONTROL: a resolve pass WITH a library that declares none of the names clears them (the c1/c2 comparison reports $nr + $nt lost)" `
        "reads left=$($cRead.Count) types left=$($cType.Count) lost=$nr/$($libRead.Count) $nt/$($libType.Count)"
} finally {
  Pop-Location
  if (Test-Path -LiteralPath $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
}
if ($script:fail -gt 0) { Write-Host "run_v167_DOCLFR_nolib_keeps_library_targets: FAIL ($script:fail)" -ForegroundColor Red; exit 1 }
Write-Host 'run_v167_DOCLFR_nolib_keeps_library_targets: PASS' -ForegroundColor Green
exit 0
