# Regenerates tests\dltester\DLTester1.dproj (index-only project; see its comment). Run from anywhere.
$here = $PSScriptRoot
$cli = ([xml](Get-Content (Join-Path $here '..\..\src\cli\drag-lint.dproj') -Raw)).Project.PropertyGroup | Where-Object { $_.DCC_UnitSearchPath } | Select-Object -First 1
$cliPath = $cli.DCC_UnitSearchPath -replace '\$\(DCC_UnitSearchPath\);?', ''
$cliDirs = $cliPath.Split(';') | Where-Object { $_ } | ForEach-Object { [IO.Path]::GetRelativePath($here, [IO.Path]::GetFullPath((Join-Path $here ('..\..\src\cli\' + $_)))) }
$areas = Get-ChildItem (Join-Path $here 'areas') -Directory | ForEach-Object { 'areas\' + $_.Name }
$srcDirs = Get-ChildItem (Join-Path $here '..\..\src') -Directory -Recurse | Where-Object { $_.FullName -notmatch '\\(fixtures|backup)(\\|$)' -and @(Get-ChildItem -LiteralPath $_.FullName -Filter *.pas -File).Count -gt 0 } | ForEach-Object { [IO.Path]::GetRelativePath($here, $_.FullName) }
$sp = (@('common') + $areas + $cliDirs + $srcDirs + @('..\..\src\cli', '..\pipemod', '$(BDS)\source\DunitX')) -join ';'
$x = Get-Content (Join-Path $here 'DLTester1.dproj') -Raw
$x = [regex]::Replace($x, '<DCC_UnitSearchPath>.*?;\$\(DCC_UnitSearchPath\)</DCC_UnitSearchPath>', { '<DCC_UnitSearchPath>' + $sp + ';$(DCC_UnitSearchPath)</DCC_UnitSearchPath>' })
[IO.File]::WriteAllText((Join-Path $here 'DLTester1.dproj'), $x, [Text.Encoding]::ASCII)