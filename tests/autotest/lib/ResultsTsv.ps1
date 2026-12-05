<#
  ResultsTsv.ps1 -- the PowerShell side of the ONE shared results file
  (docs\PLAN-dltester-temp-hygiene-and-progress.md section 2; the Delphi side is
  tests\dltester\common\DLT.Results.pas -- same path, same 8 columns, same lock).

  Line: ISO8601 <TAB> runId <TAB> exe <TAB> area <TAB> name <TAB> PASS|FAIL|SKIP <TAB> ms <TAB> message
  (message: one line, at most 200 characters). A run is framed by RUN-START and RUN-END
  (`total=N pass=N fail=N skip=N ms=N exit=N`). Path: DLTESTER_RESULTS, else
  <DLTESTER_TEMP or %TEMP%\dltester>\results.tsv. Appends take an exclusive lock on the file
  (share none, retried), so a DLTester writing at the same time never interleaves a line.
#>

function Get-ResultsTsvPath {
  if ($env:DLTESTER_RESULTS) { return $env:DLTESTER_RESULTS }
  $base = if ($env:DLTESTER_TEMP) { $env:DLTESTER_TEMP } else { Join-Path $env:TEMP 'dltester' }
  return (Join-Path $base 'results.tsv')
}

function Format-ResultsTsvLine {
  param([datetime]$When, [string]$RunId, [string]$Exe, [string]$Area, [string]$Name, [string]$Outcome, [long]$Ms, [string]$Message)
  $msg = (($Message -replace "`r`n", ' ') -replace "[`r`n`t]", ' ').Trim()
  if ($msg.Length -gt 200) { $msg = $msg.Substring(0, 200) }
  return ($When.ToString('yyyy-MM-ddTHH:mm:ss.fffzzz'), $RunId, $Exe, $Area, $Name, $Outcome, $Ms, $msg) -join "`t"
}

# Appends lines (no line ends) to the results file under an exclusive lock. Never throws:
# a results file that cannot be written must not fail the run that tried.
function Add-ResultsTsvLines {
  param([string[]]$Lines, [string]$Path = (Get-ResultsTsvPath))
  try {
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Path))
    $bytes = [Text.Encoding]::UTF8.GetBytes((($Lines | ForEach-Object { $_ + "`r`n" }) -join ''))
    for ($i = 0; $i -lt 300; $i++) {
      try {
        $fs = [IO.FileStream]::new($Path, [IO.FileMode]::Append, [IO.FileAccess]::Write, [IO.FileShare]::None)
        try { $fs.Write($bytes, 0, $bytes.Length) } finally { $fs.Dispose() }
        return $true
      } catch [IO.IOException] { Start-Sleep -Milliseconds 20 }
    }
    Write-Host "  (results.tsv stayed locked: $Path)"
  } catch { Write-Host "  (results.tsv not written: $($_.Exception.Message))" }
  return $false
}
