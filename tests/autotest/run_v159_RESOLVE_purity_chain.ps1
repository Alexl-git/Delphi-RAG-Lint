<#
  run_v159_RESOLVE_purity_chain.ps1 -- v159 RESOLVE: the purity stage takes no
  Self effect from a library member called through a receiver chain that starts
  on an earlier line (PurityStage.LibraryCall reads receiver_text '' as Self).

  THE DEFECT. refs.receiver_text is '' for a receiver past the parser's 512-char
  cap (T-11). The resolver bound the continued-chain call `.Bump` as a BARE call
  -- inside a TLibCcList descendant, externally to TLibCcList.Bump -- and the
  purity stage, seeing external_target with receiver_text '', moved the callee's
  `s` onto the caller's Self: ChainBump read "writes Self" (s,?) though it writes
  only the chain's result.

  THE FIX is in the resolver (DLTester DLT.CR.ChainContinuedBind): the call is declined,
  so no external_target is written and the stage reads an unbound call. The
  stage needs no change: the only writer of a receiver-less external target for
  a dotted call was the resolver.

  Fixture: tests\autotest\fixtures\v159-RESOLVE\purity-chain\
    lib\LibCcLib.pas   indexed as a folder into lib.sqlite
    proj\LibCcUse.pas  indexed with --library-db lib.sqlite
    c1  ChainBump carries no s, and its .Bump call ref has no external_target
    c2  DirectBump (a real bare Bump) carries s from the library (positive control)
  RED on 1.58.0-alpha: c1 (ChainBump s,? and external_target TLibCcList.Bump).
  Run from any CWD, pwsh 7.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v159_resolve_purity_$PID"
)
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
try {
$ErrorActionPreference = 'Stop'
$script:fail = $false
function Check([bool]$ok, [string]$what) {
  if ($ok) { Write-Host "PASS  $what" } else { Write-Host "FAIL  $what"; $script:fail = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe"; exit 2 }
$exePath = (Resolve-Path $Exe).Path
$src = Join-Path $PSScriptRoot 'fixtures\v159-RESOLVE\purity-chain'
if (Test-Path $WorkDir) { [System.IO.Directory]::Delete($WorkDir, $true) }
New-Item -ItemType Directory $WorkDir | Out-Null
Copy-Item (Join-Path $src 'lib')  $WorkDir -Recurse -Force
Copy-Item (Join-Path $src 'proj') $WorkDir -Recurse -Force
$lib = Join-Path $WorkDir 'lib.sqlite'
$db  = Join-Path $WorkDir 'proj.sqlite'

# sql --json rows are POSITIONAL arrays: map them onto columns[].name.
function Sql([string]$Query) {
  $raw = (& { $ErrorActionPreference = 'Continue'; & $exePath sql --db $db --json --limit 1000 --query $Query 2>$null }) -join "`n"
  $b = $raw.IndexOf('{')
  if ($b -lt 0) { throw "sql returned no JSON for: $Query" }
  $o = $raw.Substring($b) | ConvertFrom-Json | ForEach-Object { $_ }
  $names = @($o.columns | ForEach-Object { $_.name })
  $out = @()
  foreach ($r in @($o.rows)) {
    $h = @{}
    for ($i = 0; $i -lt $names.Count; $i++) { $h[$names[$i]] = $r[$i] }
    $out += $h
  }
  return ,@($out)
}
function Summary([string]$QName) {
  $r = Sql ("SELECT ifnull(f.effect_summary, '<null>') AS es FROM symbols s JOIN symbol_facts f ON f.symbol_id = s.id " +
            "WHERE s.qualified_name = '$QName'")
  if ($r.Count -ne 1) { return "<$($r.Count) rows>" }
  return "$($r[0].es)"
}
function HasFlag([string]$Sum, [string]$Flag) { return @($Sum -split ',' | Where-Object { $_ -eq $Flag }).Count -gt 0 }

Push-Location $env:TEMP
try {
  & { $ErrorActionPreference = 'Continue'; & $exePath index (Join-Path $WorkDir 'lib') --db $lib *> $null }
  & { $ErrorActionPreference = 'Continue'; & $exePath index (Join-Path $WorkDir 'proj') --db $db --library-db $lib *> $null }
} finally { Pop-Location }

$use = Join-Path $WorkDir 'proj\LibCcUse.pas'
$chainLine  = (Select-String -LiteralPath $use -Pattern '^\s*\.Bump;' | Select-Object -First 1).LineNumber
$directLine = (Select-String -LiteralPath $use -Pattern '^\s*Bump;' | Select-Object -First 1).LineNumber
$chain  = Summary 'LibCcUse.TCcUse.ChainBump'
$direct = Summary 'LibCcUse.TCcUse.DirectBump'
$ext = Sql "SELECT ifnull(external_target, '') AS t FROM refs WHERE kind = 'call' AND name_text = 'Bump' AND start_line = $chainLine"
$dx  = Sql "SELECT ifnull(external_target, '') AS t FROM refs WHERE kind = 'call' AND name_text = 'Bump' AND start_line = $directLine"
Check (($chain -ne '<0 rows>') -and -not (HasFlag $chain 's')) "c1 ChainBump carries no s (got '$chain')"
Check (($ext.Count -eq 1) -and ($ext[0].t -eq '')) "c1 the continued-chain .Bump has no external_target (got '$(($ext | ForEach-Object { $_.t }) -join ',')')"
Check (HasFlag $direct 's') "c2 positive control: DirectBump carries s (got '$direct')"
Check (($dx.Count -eq 1) -and ($dx[0].t -eq 'LibCcLib.TLibCcList.Bump')) "c2 the bare Bump binds externally to TLibCcList.Bump (got '$(($dx | ForEach-Object { $_.t }) -join ',')')"

if ($script:fail) { Write-Host 'FAIL'; exit 1 } else { Write-Host 'PASS'; exit 0 }
} finally {
  if (Test-Path -LiteralPath $WorkDir) { try { [System.IO.Directory]::Delete($WorkDir, $true) } catch {} }
}