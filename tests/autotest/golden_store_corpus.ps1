<#
  golden_store_corpus.ps1 -- v168 STORE2-HARNESS. Builds the golden row-identity corpus from the repo itself.

  The corpus is a set of REAL Delphi sources taken from one fixed commit with `git archive`, so anyone can re-create it
  byte for byte: the same commit and the same -Size always give the same files (the manifest proves it).

    pwsh -File tests\autotest\golden_store_corpus.ps1 -Dest <empty dir> [-Size small|full] [-Commit <sha>] [-RepoRoot <repo>]

  -Size full  (~1550 files): src\ (whole engine, incl. the big units Core.Indexer / Storage.SQLite / Parser.Delphi13 and the
              config / plugin forms), tests\callresolve, tests\lint-project and three form-heavy fixture folders
              (fieldrepo, v156, formsmap-v6).
  -Size small (~190 files, ~1.5 MB): src\core (big units Core.Interfaces / Core.Model / Core.Indexer), src\config (forms),
              tests\callresolve (call-resolution cases) and tests\fixtures\dispatch-forms (forms + events). For the battery.
  Only .pas .dfm .dpr .dpk .inc files are kept. Default commit 4f1aa886e (lane/v168-ext tip the harness was built on).

  Writes <Dest>\corpus.manifest.txt ("<sha256> <relative path>" per file, ordinal order) and prints
  "corpus: <N> files, <F> forms, manifest sha256 <hash>". Exit 0 on success, 2 on a usage / git error.
#>
param(
  [Parameter(Mandatory)][string]$Dest,
  [ValidateSet('small','full')][string]$Size = 'full',
  [string]$Commit = '4f1aa886e',
  [string]$RepoRoot = ''
)
# Resolved here, not in param(): Windows PowerShell 5 run with -File leaves $PSScriptRoot empty inside param (1.67 L2 T-08 / BK-TOOLING2B P1)
if (-not $RepoRoot) { $RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path }
$ErrorActionPreference = 'Stop'

$paths = if ($Size -eq 'full') {
  @('src', 'tests/callresolve', 'tests/lint-project', 'tests/fixtures/fieldrepo', 'tests/fixtures/v156', 'tests/fixtures/formsmap-v6')
} else {
  @('src/core', 'src/config', 'tests/callresolve', 'tests/fixtures/dispatch-forms')
}

if ((Test-Path -LiteralPath $Dest) -and (Get-ChildItem -LiteralPath $Dest -Force | Select-Object -First 1)) {
  Write-Host "ERROR: -Dest is not empty: $Dest"
  exit 2
}
New-Item -ItemType Directory -Force -Path $Dest | Out-Null
$Dest = (Resolve-Path -LiteralPath $Dest).Path

$stage = Join-Path ([IO.Path]::GetTempPath()) ("dl-golden-corpus-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $stage | Out-Null
try {
  $tar = Join-Path $stage 'corpus.tar'
  & git -C $RepoRoot archive --format=tar -o $tar $Commit -- @paths
  if ($LASTEXITCODE -ne 0) { Write-Host "ERROR: git archive failed (commit $Commit, repo $RepoRoot)"; exit 2 }
  $x = Join-Path $stage 'x'
  New-Item -ItemType Directory -Force -Path $x | Out-Null
  & "$env:SystemRoot\System32\tar.exe" -xf $tar -C $x
  if ($LASTEXITCODE -ne 0) { Write-Host 'ERROR: tar -xf failed'; exit 2 }

  $keep = Get-ChildItem -LiteralPath $x -Recurse -File |
    Where-Object { $_.Extension -match '^\.(pas|dfm|dpr|dpk|inc)$' }
  $sha = [Security.Cryptography.SHA256]::Create()
  $lines = New-Object 'System.Collections.Generic.List[string]'
  foreach ($f in $keep) {
    $rel = $f.FullName.Substring($x.Length + 1)
    $to = Join-Path $Dest $rel
    $dir = Split-Path -Parent $to
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    Copy-Item -LiteralPath $f.FullName -Destination $to
    # keep the commit time git archive stamped: the same commit gives the same mtimes
    (Get-Item -LiteralPath $to).LastWriteTimeUtc = $f.LastWriteTimeUtc
    $h = [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes($to))).Replace('-', '').ToLowerInvariant()
    $lines.Add("$h $($rel.Replace('\', '/'))")
  }
  $lines.Sort([StringComparer]::Ordinal)
  $text = ($lines -join "`r`n") + "`r`n"
  [IO.File]::WriteAllText((Join-Path $Dest 'corpus.manifest.txt'), $text, [Text.Encoding]::ASCII)
  $mh = [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::ASCII.GetBytes($text))).Replace('-', '').ToLowerInvariant()
  $forms = @($lines | Where-Object { $_ -match '\.dfm$' }).Count
  Write-Host "corpus: $($lines.Count) files, $forms forms, size $Size, commit $Commit, manifest sha256 $mh"
} finally {
  [IO.Directory]::Delete($stage, $true)
}
exit 0
