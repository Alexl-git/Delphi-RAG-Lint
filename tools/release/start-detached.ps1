#Requires -Version 7.3
<#
  start-detached.ps1 -- starts a PowerShell script that outlives its caller, with its output in a log file.

    $id = & tools\release\start-detached.ps1 -File <script.ps1> -Log <file> [-Arguments '-Fresh','-Jobs','3']

  The answer is the process id. The freeze script of a release starts the battery this way.

  WHY NOT Start-Process -RedirectStandardOutput: with a redirection the child is created with inherited handles, and
  that includes the output pipe of whoever started the caller. The pipe then stays open until the child ends: the
  caller is long gone, but the program that reads its output (a terminal tool, an agent, `| Out-File`) waits for the
  whole battery. Here the child inherits nothing and opens the log itself.

  -Arguments: a word like -Fresh is passed as a parameter name, everything else as a literal value.
  The log is written over; every stream of the script goes there. The child has no window.
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory)][string]$File,
  [Parameter(Mandatory)][string]$Log,
  [string[]]$Arguments = @()
)
$ErrorActionPreference = 'Stop'
$File = (Resolve-Path -LiteralPath $File).Path
$Log = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Log)
function Format-Literal([string]$Text) { "'" + $Text.Replace("'", "''") + "'" }
$words = @($Arguments | ForEach-Object { if ($_ -match '^-[A-Za-z]\w*$') { $_ } else { Format-Literal $_ } })
$command = "& $(Format-Literal $File) $($words -join ' ') *> $(Format-Literal $Log); exit `$LASTEXITCODE"
# No -Redirect... and no -NoNewWindow here: either one makes the child inherit the handles of this process.
$p = Start-Process -FilePath (Join-Path $PSHOME 'pwsh.exe') -WindowStyle Hidden -PassThru -ArgumentList ('-NoProfile -Command "' + $command.Replace('"', '\"') + '"')
$p.Id
