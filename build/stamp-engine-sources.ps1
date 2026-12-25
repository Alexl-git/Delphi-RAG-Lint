<#
  stamp-engine-sources.ps1 -- writes <exe>.sources beside a freshly built engine: which sources it was built from, by content.

  Why: a file time says when a file was written here, not whether it changed. In every checkout made after the build all sources are "newer" than
  the engine, so the freshness guard was red although the engine was the right one. The guard (DLTester DLT.T220psfhelp.ExeFreshnessGuard) compares
  this stamp with the files on disk; an exe without a stamp, or with the stamp of another exe, is still judged by its time.

  Called twice by build_draglint_win64.bat: -Phase Before hashes the sources BEFORE the compiler reads them (an edit during the build then shows as a
  change, never as "built in"), -Phase After adds the hash of the finished exe and puts the stamp in place.

  Format: line 1 'exe TAB <sha256>', then one line per file '<sha256> TAB <path from the repo root>', sorted. The hash of a source ignores CR, so a
  checkout with other line ends is the same source. Files: *.pas *.inc *.dpr *.dproj below src\cli and the unit search paths of drag-lint.dproj.
  Usage: pwsh -NoProfile -File build\stamp-engine-sources.ps1 -Phase Before|After -Exe <engine> [-Root <repo>]
#>
param([Parameter(Mandatory)][ValidateSet('Before', 'After')][string]$Phase, [Parameter(Mandatory)][string]$Exe, [string]$Root = (Split-Path $PSScriptRoot -Parent))
$ErrorActionPreference = 'Stop'
$stamp = [IO.Path]::GetFullPath($Exe) + '.sources'
$part = $stamp + '.part'
$sha = [Security.Cryptography.SHA256]::Create()
if ($Phase -eq 'After') {
  $exeHash = [Convert]::ToHexString($sha.ComputeHash([IO.File]::ReadAllBytes($Exe))).ToLower()
  [IO.File]::WriteAllText($stamp, "exe`t$exeHash`r`n" + [IO.File]::ReadAllText($part))
  [IO.File]::Delete($part)
  exit 0
}
[void][IO.Directory]::CreateDirectory((Split-Path $stamp))   # a fresh checkout has no output folder yet; Delete raises without it
[IO.File]::Delete($stamp)
$Root = [IO.Path]::GetFullPath($Root).TrimEnd('\')
$cli = Join-Path $Root 'src\cli'
$dirs = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
[void]$dirs.Add($cli)
$proj = [IO.File]::ReadAllText((Join-Path $cli 'drag-lint.dproj'))
foreach ($m in [regex]::Matches($proj, '(?s)<DCC_UnitSearchPath>(.*?)</DCC_UnitSearchPath>')) {
  foreach ($p in $m.Groups[1].Value.Split(';')) {
    $p = $p.Trim()
    if ($p -eq '' -or $p.StartsWith('$(')) { continue }
    $full = [IO.Path]::GetFullPath((Join-Path $cli $p))
    if ([IO.Directory]::Exists($full)) { [void]$dirs.Add($full) }
  }
}
$rows = [Collections.Generic.SortedDictionary[string, string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($d in $dirs) {
  foreach ($f in [IO.Directory]::EnumerateFiles($d, '*', 'AllDirectories')) {
    if ($f -notmatch '\.(pas|inc|dpr|dproj)$') { continue }
    $rel = [IO.Path]::GetRelativePath($Root, $f)
    if ($rows.ContainsKey($rel)) { continue }
    $bytes = [Text.Encoding]::Latin1.GetBytes([Text.Encoding]::Latin1.GetString([IO.File]::ReadAllBytes($f)).Replace("`r", ''))
    $rows[$rel] = [Convert]::ToHexString($sha.ComputeHash($bytes)).ToLower()
  }
}
[IO.File]::WriteAllText($part, (($rows.GetEnumerator() | ForEach-Object { "$($_.Value)`t$($_.Key)`r`n" }) -join ''))
"stamp: $($rows.Count) source files hashed"