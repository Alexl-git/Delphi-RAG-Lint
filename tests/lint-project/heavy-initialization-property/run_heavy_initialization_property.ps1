<#
  run_heavy_initialization_property.ps1 -- heavy-initialization follows a LIBRARY PROPERTY to its accessor
  (1.62 lane INITLIB, PLAN-162 scope row 6).

  The index keeps `Obj.Prop := V` on a library object as a member-access ref bound to the PROPERTY
  (refs.external_target), with no call edge to the setter. Before 1.62 the walk stopped at the property symbol,
  so a section that assigns a library property whose setter reaches the registry stayed silent. The walk now reads
  the property's declaring text in the library, takes its `write` accessor for an assignment and its `read`
  accessor otherwise, and walks that routine.

  RUN 0: the index binds the property (precondition, else every other check is vacuous).
  RUN 1: an assignment fires (in a routine the section calls, and in the section itself), naming the library
         routine; a read (quiet getter), a quiet setter, field accessors and a setter that calls its own class's
         Reset (bound by the index to that method, not the RTL file routine) stay silent.
  RUN 2: control -- with the library slot empty nothing fires.

  Usage: pwsh -File tests\lint-project\heavy-initialization-property\run_heavy_initialization_property.ps1 [-Exe <drag-lint.exe>]
#>
param([string]$Exe = "third_party\dll-win64\drag-lint.exe")
$ErrorActionPreference = "Stop"
$repo = (Resolve-Path (Join-Path $PSScriptRoot "..\..\..")).Path
Set-Location $repo
$exePath = (Resolve-Path $Exe).Path
$scratch = Join-Path C:\TEMP "draglint_hip_$PID"
$Rule    = 'heavy-initialization'
$script:fail = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $tag = if ($Ok) { 'PASS' } else { 'FAIL' }
  Write-Host ("[{0}] {1}{2}" -f $tag, $Name, $(if ($Detail) { "  ($Detail)" } else { '' }))
  if (-not $Ok) { $script:fail = $true }
}
function Parse-Findings([string[]]$Raw) {
  $txt = ($Raw -join "`n"); $b = $txt.IndexOf('[')
  $out = @(); if ($b -ge 0) { try { $out = @(($txt.Substring($b) | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ }) } catch { $out = @() } }
  if ($null -eq $out) { $out = @() }
  return ,@($out)
}
function LineOf([string]$File, [string]$Marker) {
  $m = @(Select-String -LiteralPath $File -SimpleMatch -Pattern "// $Marker")
  if ($m.Count -ne 1) { throw "marker '$Marker' found $($m.Count) times" }
  return [int]$m[0].LineNumber
}
function RuleFindings([string]$Db, [string[]]$Extra) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $exePath lint-all --db $Db --format json @Extra 2>$null }
  return @((Parse-Findings $raw) | Where-Object { $_.rule -eq $Rule })
}
try {
  $src = Join-Path $scratch 'src'; [void](New-Item -ItemType Directory -Force -Path $src)
  Copy-Item (Join-Path $PSScriptRoot '*.pas') $src
  $libSrc = Join-Path $scratch 'lib'; [void](New-Item -ItemType Directory -Force -Path $libSrc)
  Copy-Item (Join-Path $PSScriptRoot 'lib\*.pas') $libSrc
  $libDb = Join-Path $scratch 'lib.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $exePath index $libSrc --db $libDb 2>&1 | ForEach-Object { "$_" } } | Out-Null
  $db = Join-Path $scratch 'x.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $exePath index $src --db $db --library-db $libDb 2>&1 | ForEach-Object { "$_" } } | Out-Null

  # RUN 0: positive control on the DATA -- the assignments are member-access refs bound to the library property.
  $q = "SELECT COUNT(*) AS n FROM refs WHERE kind = 'member-access' AND external_target = 'HpLibProps.THpSettings.Name'"
  $raw = & { $ErrorActionPreference = 'Continue'; & $exePath sql --db $db --json --query $q 2>$null }
  $n = -1; try { $n = [int](($raw -join "`n") | ConvertFrom-Json | ForEach-Object { $_ }).rows[0][0] } catch { $n = -1 }
  Check 'RUN 0 the index binds Name to the library property (write, section write, read)' ($n -eq 3) "$n ref(s)"

  $hits = @(RuleFindings $db @('--rule', $Rule, '--library-db', $libDb))
  $write   = LineOf (Join-Path $src 'uHpWrite.pas') 'TRIGGER-WRITE'
  $section = LineOf (Join-Path $src 'uHpSection.pas') 'TRIGGER-SECTION'
  Check 'RUN 1 a routine the section calls assigns the property: fires at the call, naming the setter path' (@($hits | Where-Object { $_.file_path -like '*uHpWrite.pas' -and [int]$_.start_line -eq $write -and $_.message -match 'registry \(HpLibUnit\.HpLibSaveSettings\)' }).Count -eq 1) "$($hits.Count) total"
  Check 'RUN 1 the section assigns the property: fires at that line' (@($hits | Where-Object { $_.file_path -like '*uHpSection.pas' -and [int]$_.start_line -eq $section -and $_.message -match 'registry \(HpLibUnit\.HpLibSaveSettings\)' }).Count -eq 1) ''
  Check 'RUN 1 a read runs the quiet getter: silent' (@($hits | Where-Object { $_.file_path -like '*uHpRead.pas' }).Count -eq 0) ''
  Check 'RUN 1 a quiet setter and field accessors: silent' (@($hits | Where-Object { $_.file_path -like '*uHpQuiet.pas' }).Count -eq 0) ''
  Check 'RUN 1 a setter calling its own class''s Reset is not file I/O: silent' (@($hits | Where-Object { $_.file_path -like '*uHpShadow.pas' }).Count -eq 0) ''
  Check 'RUN 1 two findings in all' ($hits.Count -eq 2) "$($hits.Count) finding(s)"

  $none = @(RuleFindings $db @('--rule', $Rule, '--library-db', 'none'))
  Check 'RUN 2 control: with the library slot empty nothing fires' ($none.Count -eq 0) "$($none.Count) finding(s)"
} finally {
  if (Test-Path $scratch) { [System.IO.Directory]::Delete($scratch, $true) }
}
if ($script:fail) { Write-Host 'FAIL'; exit 1 } else { Write-Host 'PASS'; exit 0 }
