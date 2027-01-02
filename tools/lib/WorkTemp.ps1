<#
  WorkTemp.ps1 -- keeps the work files of a script that is run by hand out of the user temp folder (AppData\Local\Temp).
  When TEMP or TMP lies there, or is not set, both point to \TEMP\dlt on the drive of this checkout from now on: for this process and for every program
  it starts. Any other TEMP stays as it is. The same rule as the test runner's (DLT.Temp, TDLTemp.SafeTemp); batch files: build\_worktemp.bat.

  Usage, before the first use of a temp folder:   $null = & (Join-Path $PSScriptRoot 'lib\WorkTemp.ps1')
  Output: the folder to work in.
#>
function Get-LongPath([string]$Path) {
  # an 8.3 form (C:\Users\SOMEON~1) is the same folder; Get-Item gives the real names one level at a time
  $root = [IO.Path]::GetPathRoot($Path)
  $at = $root
  foreach ($part in $Path.Substring($root.Length).Split('\', [StringSplitOptions]::RemoveEmptyEntries)) {
    $hit = if ($part.Contains('~') -and [IO.Directory]::Exists($at)) { [IO.DirectoryInfo]::new($at).GetDirectories($part) | Select-Object -First 1 }
    $at = if ($hit) { $hit.FullName } else { Join-Path $at $part }
  }
  $at
}
$user = [IO.Path]::Combine([Environment]::GetFolderPath('LocalApplicationData'), 'Temp')
$inUser = { param($p) -not $p -or ("$(Get-LongPath ([IO.Path]::GetFullPath($p)))\".StartsWith("$(Get-LongPath $user)\", [StringComparison]::OrdinalIgnoreCase)) }
if ((& $inUser $env:TEMP) -or (& $inUser $env:TMP)) {
  $own = Join-Path ([IO.Path]::GetPathRoot($PSScriptRoot)) 'TEMP\dlt'
  $env:TEMP = $own; $env:TMP = $own
}
[void][IO.Directory]::CreateDirectory($env:TEMP)
$env:TEMP
