# drag-lint wiring (framework-aware edges) smoke test
#
# Verifies Spring4D DI edges + DFM event-wiring edges end-to-end:
#   index fixtures -> `drag-lint wiring` queries -> assert expected output.
#
# Exit code: 0 on full pass, non-zero on first failure.
#
# Usage:
#   pwsh -File tests/autotest/run_wiring.ps1
#   pwsh -File tests/autotest/run_wiring.ps1 -Exe path\to\drag-lint.exe
#
# Banner-robust: the global C:\Projects\.drag-lint.json prints a
# "(loaded defaults from ...)" line that we strip before asserting.
#
# Exe target -- register item E8, fixed by T3k. This runner defaulted to
# src\cli\Win32\Debug\drag-lint.exe, which build\build_draglint_win64.bat (the
# canonical build for this work) never refreshes, so it was green against a
# stale hand-built binary rather than against the code that ships. Same ruling
# as run_smoke.ps1 (v0.86 policy, user 2026-07-05): the Win64 CLI is the
# artifact the product spawns. Pass -Exe to target a Win32 build on purpose.

[CmdletBinding()]
param(
  [string] $Exe = '',
  [string] $FixtureDir = ''
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
if (-not $FixtureDir) { $FixtureDir = "$PSScriptRoot\..\fixtures" }

$ErrorActionPreference = 'Stop'
$script:Failed = $false

function Check([string]$Name, [bool]$Ok) {
  $status = if ($Ok) { 'PASS' } else { 'FAIL'; $script:Failed = $true }
  $color  = if ($Ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1}" -f $status, $Name) -ForegroundColor $color
}

function Run([string[]]$DragArgs) {
  # invoke the exe, drop the defaults banner, return joined stdout
  (& { $ErrorActionPreference = 'Continue'; & $Exe @DragArgs 2>$null } | Where-Object { $_ -notmatch 'loaded defaults' }) -join "`n"
}

if (-not (Test-Path $Exe)) { Write-Host "exe not found: $Exe" -ForegroundColor Red; exit 2 }

$db = Join-Path $env:TEMP ("wiring_smoke_" + [guid]::NewGuid().ToString('N') + ".sqlite")
try {

Write-Host "== drag-lint wiring smoke ==" -ForegroundColor Cyan
Write-Host "  exe: $Exe"

# Index fixtures (one file per call - multi-file index is a no-op).
foreach ($f in 'di_edges.pas','dfm_wiring.pas','dfm_wiring.dfm') {
  Run @('index', (Join-Path $FixtureDir $f), '--db', $db) | Out-Null
}

# --- Spring4D DI ---
$o = Run @('wiring','--qname','ImcSTATIONS','--db',$db,'--format','json')
Check 'DI: ImcSTATIONS implemented by TmcSTATIONS' ($o -match '"impl"\s*:\s*"TmcSTATIONS"')
Check 'DI: lifetime singleton'                     ($o -match '"lifetime"\s*:\s*"singleton"')
Check 'DI: resolve-site captured'                  ($o -match '"resolved_at"\s*:\s*\[\s*\{')

$o = Run @('wiring','--qname','IDataService<ImcCAUSFAIL>','--db',$db,'--format','json')
Check 'DI: nested-generic interface binding'       ($o -match 'TDataService_CAUSFAIL_SERVER')
Check 'DI: singleton-per-thread lifetime'          ($o -match 'singleton-per-thread')

$o = Run @('wiring','--coverage','--db',$db,'--format','json')
Check 'DI: unresolved RegisterInstance flagged'    ($o -match '"method"\s*:\s*"RegisterInstance"')

# --- DFM event wiring ---
$o = Run @('wiring','--qname','TfrmWire','--db',$db,'--format','json')
Check 'DFM: TfrmWire.Button1Click event handler'   ($o -match '"handler"\s*:\s*"Button1Click"')

# --- MCP get_wiring (stdio JSON-RPC round-trip; same builder as the CLI) ---
$init = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
$call = '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"get_wiring","arguments":{"qname":"ImcSTATIONS"}}}'
$mcp  = "$init`n$call" | & { $ErrorActionPreference = 'Continue'; $input | & $Exe serve --db $db 2>$null } | Out-String
Check 'MCP: get_wiring returns TmcSTATIONS'         ($mcp -match 'TmcSTATIONS')

Write-Host ""
if ($script:Failed) { Write-Host "WIRING SMOKE: FAIL" -ForegroundColor Red; exit 1 }
Write-Host "WIRING SMOKE: PASS" -ForegroundColor Green
exit 0
} finally {
  foreach ($f in @($db, "$db-wal", "$db-shm")) { if (Test-Path -LiteralPath $f) { try { [IO.File]::Delete($f) } catch { $null = $_ } } }
}
