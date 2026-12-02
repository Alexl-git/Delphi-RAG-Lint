#requires -Version 7
<#
  Battery wrapper (INT 1.63) for the LK-IFACE lookup layer SDK self-test, which lives under sdk\ and is therefore
  outside the battery's tests\ scan. Runs sdk\pascal\lookup\tests\run_lookup_conformance_selftest.ps1 with a private
  -Work folder under %TEMP% (both platforms) and passes its exit code through; the work folder is removed on success.
#>
param([string]$Work = "$env:TEMP\drag-lint-v163-lookup-sdk-$PID")
$sdkRunner = Join-Path $PSScriptRoot '..\..\sdk\pascal\lookup\tests\run_lookup_conformance_selftest.ps1'
if (-not (Test-Path -LiteralPath $sdkRunner)) { Write-Host "FAIL: SDK runner not found: $sdkRunner"; exit 1 }
& pwsh -NoProfile -NonInteractive -File $sdkRunner -Work $Work
$code = $LASTEXITCODE
if ($code -eq 0 -and (Test-Path -LiteralPath $Work)) { [IO.Directory]::Delete($Work, $true) }
Write-Host $(if ($code -eq 0) { 'LOOKUP-LAYER-SDK: PASS' } else { "LOOKUP-LAYER-SDK: FAIL (exit $code)" })
exit $code