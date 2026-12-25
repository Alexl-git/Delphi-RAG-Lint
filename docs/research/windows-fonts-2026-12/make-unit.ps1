# Writes src\report\DRagLint.Report.FontList.pas from fonts.tsv in this folder. Run it after every edit of the table;
# DLTester area v280fontlic28 fails when the two differ.
$ErrorActionPreference = 'Stop'
$codes = @{ 'windows-10' = 'W'; 'windows-11' = 'N'; 'optional' = 'O'; 'office' = 'F'; 'microsoft' = 'P'; 'system' = 'S' }
$rows = [IO.File]::ReadAllLines((Join-Path $PSScriptRoot 'fonts.tsv')) | Select-Object -Skip 1 | Where-Object { $_ }
$items = foreach ($line in $rows) {
  $c = $line.Split("`t")
  $feature = if ($c[3] -eq '-') { '' } else { $c[3] }
  $office = if ($c[4] -eq '-') { '' } else { $c[4] }
  $licence = if ($c[5] -eq 'unknown') { '' } else { $c[5] }
  $vendor = if ($c[6] -eq 'unknown') { '' } else { $c[6] }
  $files = if ($c[7] -in 'unknown', '-') { '' } else { $c[7] }
  $text = (@($c[0], $codes[$c[1]], $feature, $office, $licence, $vendor, $files) -join '|').Replace("'", "''")
  $parts = @()
  while ($text.Length -gt 120) {
    $cut = $text.LastIndexOfAny([char[]]';|', 119) + 1
    if ($cut -lt 1) { break }
    $parts += $text.Substring(0, $cut)
    $text = $text.Substring($cut)
  }
  $parts += $text
  "    '" + ($parts -join "' +`r`n    '") + "'"
}
$unit = @"
unit DRagLint.Report.FontList;

{ GENERATED from docs\research\windows-fonts-2026-12\fonts.tsv by make-unit.ps1 in that folder. Do not edit: change the table and run
  the script. Sources, dates and what the pages do not say: README.md there. }

interface

const
  /// <summary>The fonts Microsoft's pages list, one text per name: name|origin|optional feature|office|licence|vendor|files.</summary>
  /// <remarks>Origin: W Windows 10, N new in Windows 11, O optional feature of Windows, F Office, P another Microsoft product, S name
  /// Windows itself knows (bitmap fonts, MS Shell Dlg). Office: cloud = in the list of cloud fonts, yes = "available within Office
  /// applications". Files are separated by a semicolon. A style (Bold, Italic) is no name of its own.</remarks>
  FONT_LIST: array[0..$($items.Count - 1)] of string = (
$($items -join ",`r`n"));

implementation

end.
"@
$unit = ($unit -replace "`r?`n", "`r`n") + "`r`n"
$path = Join-Path $PSScriptRoot '..\..\..\src\report\DRagLint.Report.FontList.pas'
[IO.File]::WriteAllText([IO.Path]::GetFullPath($path), $unit, [Text.Encoding]::ASCII)
"$($items.Count) names"
