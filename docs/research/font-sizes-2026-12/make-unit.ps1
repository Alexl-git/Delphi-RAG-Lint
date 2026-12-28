# Writes src\report\DRagLint.Report.FontSizeTable.pas from sizes.tsv in this folder. Run it after every run of measure.ps1;
# DLTester area v312fontsize fails when the two differ.
$ErrorActionPreference = 'Stop'
$rows = [IO.File]::ReadAllLines((Join-Path $PSScriptRoot 'sizes.tsv')) | Select-Object -Skip 1 | Where-Object { $_ }
$items = foreach ($line in $rows) { "    '" + ($line.Split("`t") -join '|').Replace("'", "''") + "'" }
$unit = @"
unit DRagLint.Report.FontSizeTable;

{ GENERATED from docs\research\font-sizes-2026-12\sizes.tsv by make-unit.ps1 in that folder. Do not edit: run measure.ps1 and the
  script. Numbers measured by drawing each font without smoothing; how and with which fonts: README.md there. }

interface

const
  /// <summary>The font height in pixels the first digit of a row belongs to; each further digit is one pixel more.</summary>
  FONT_TABLE_FIRST = 6;
  /// <summary>The usual fonts, one text per font: name|T or B|heights of x|heights of H|stem|weight|smallest size|largest size|sample width.</summary>
  /// <remarks>T = outlines, B = bitmap font. A height is one digit, 0 to 9 and a to z. Stem and sample width are thousandths of the font
  /// height, the two sizes twentieths of a point (0 = the font does not say).</remarks>
  FONT_SIZE_TABLE: array[0..$($items.Count - 1)] of string = (
$($items -join ",`r`n"));

implementation

end.
"@
$unit = ($unit -replace "`r?`n", "`r`n") + "`r`n"
$path = Join-Path $PSScriptRoot '..\..\..\src\report\DRagLint.Report.FontSizeTable.pas'
[IO.File]::WriteAllText([IO.Path]::GetFullPath($path), $unit, [Text.Encoding]::ASCII)
"$($items.Count) fonts"