# probe_run.ps1 -- the Probe-Run of tests\autotest\run_index_all_jobs_spawns_workers.ps1, one call per process.
# Runs the engine from the fixture dir (so discovery finds .drag-lint.json) and samples the concurrent engines
# that belong to THIS probe (a drag-lint.exe whose command line holds 'JobsProbe') while it is in flight.
# -ExtraArgs is the extra engine arguments joined with "|" behind ONE leading placeholder element (a value starting with -- and holding a colon would be parsed as a -name:value parameter).
# Prints one line: PROBE exit=<engine exit code> max=<most concurrent probe engines seen>
# The engine's stdout / stderr land in <WorkDir>\<Label>.out and <Label>.out.err.
param(
  [Parameter(Mandatory)][string]$Exe,
  [Parameter(Mandatory)][string]$WorkDir,
  [Parameter(Mandatory)][string]$Label,
  [Parameter(Mandatory)][string]$Only,
  [string]$ExtraArgs = ''
)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $WorkDir
$argv = @('index', '--all', '--only', $Only) + @($ExtraArgs -split '\|' | Select-Object -Skip 1 | Where-Object { $_ })
$argv = @($argv | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } })
$out  = Join-Path $WorkDir "$Label.out"
$proc = Start-Process $Exe -ArgumentList $argv -NoNewWindow -PassThru -RedirectStandardOutput $out -RedirectStandardError "$out.err"; $null = $proc.Handle
$max = 0
while (-not $proc.HasExited) {
  $n = @(Get-CimInstance Win32_Process -Filter "Name='drag-lint.exe'" |
         Where-Object { $_.CommandLine -like '*JobsProbe*' }).Count
  if ($n -gt $max) { $max = $n }
  Start-Sleep -Milliseconds 50
}
$proc.WaitForExit()
Write-Output ('PROBE exit={0} max={1}' -f $proc.ExitCode, $max)
