<#
  UriHandlerExe.ps1 -- dot-source, then call Initialize-UriHandlerExe -Path <default handler path>.

  WHY: drag-lint-open.exe lives under src\tools\uri-handler\Win64\ (gitignored build output), so a
  FRESH WORKTREE has none and run_uri_handler / run_protocol_verb exit 2 (SETUP) there (backlog X-06).
  The guards still build nothing: this STAGES this tree's own deployed copy (<repo>\third_party\dll-win64).
  It never takes the MAIN checkout's exe: until 1.69 it did, so a worktree battery tested another tree's binary and
  said PASS. prepare_battery.ps1 BUILDS the handler from this tree; without it the caller fails with SETUP exit 2.
  Returns $true when -Path exists afterwards.
#>
function Initialize-UriHandlerExe {
  [CmdletBinding()]
  param([Parameter(Mandatory)][string]$Path)
  if (Test-Path -LiteralPath $Path) { return $true }
  $repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\..'))
  $own = Join-Path $repo 'third_party\dll-win64\drag-lint-open.exe'
  if (Test-Path -LiteralPath $own) {
    New-Item -ItemType Directory -Force (Split-Path -Parent $Path) | Out-Null
    Copy-Item -LiteralPath $own -Destination $Path -Force
    Write-Host "staged drag-lint-open.exe from $own" -ForegroundColor DarkGray
    return $true
  }
  Write-Host "drag-lint-open.exe is not built in this tree ($repo): run tests\autotest\prepare_battery.ps1, or msbuild src\tools\uri-handler\drag-lint-open.dproj (Debug, Win64)" -ForegroundColor Red
  return $false
}
