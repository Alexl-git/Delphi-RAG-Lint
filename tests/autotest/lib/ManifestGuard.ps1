<#
  ManifestGuard.ps1 -- 1.67 TYU1B T2. Dot-source, then:
    $why = @(Get-ForeignManifestFindings -Exe $Exe -WorkDir $WorkDir)     (rows are UNROLLED: keep the @())
  and REFUSE the run (say so, exit non-zero) when $why is not empty.

  WHY (INCIDENT 2026-12-05 22:36-22:59, lane EXT-CATCH): run_cond_select.ps1 S20 runs `index --all` with a local
  .drag-lint.json of its own. The engine MERGES that file's sections with the sections of the manifest it resolves
  for the exe (DRAGLINT_MANIFEST, %APPDATA%\drag-lint\drag-lint.json under layout v2, else drag-lint.json beside the
  exe). The lane's engine copy carried the REAL dll-win64 manifest, so S20 re-indexed 5 real ORM3 databases.

  Get-ForeignManifestFindings -Exe <engine> -WorkDir <the run's own temp folder>
    Asks the engine which manifest it resolves (`manifest where --json`, read-only); an engine without that verb has
    every rung that exists checked. The file beside the exe is checked whatever rung is active (the incident's shape).
    Returns one line per path a checked manifest names OUTSIDE -WorkDir: indexes.outDir, a section's db / outDir /
    include (relative entries resolve against the manifest's folder, %VAR% is expanded, an unexpanded $(..) counts as
    outside), a section that names no db and no outDir (its DB lands in the engine's default folder), or a manifest
    that cannot be read. Empty = nothing an `index --all` would merge reaches outside -WorkDir.
#>
function Get-ForeignManifestFindings {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory)][string] $Exe,
    [Parameter(Mandatory)][string] $WorkDir
  )
  $root = [IO.Path]::GetFullPath($WorkDir).TrimEnd('\')
  function Test-Inside([string]$P, [string]$Base) {
    $x = [Environment]::ExpandEnvironmentVariables($P)
    if ($x -match '\$\(') { return $false }
    try {
      $full = if ([IO.Path]::IsPathRooted($x)) { [IO.Path]::GetFullPath($x) } else { [IO.Path]::GetFullPath((Join-Path $Base $x)) }
    } catch { return $false }
    $full = $full.TrimEnd('\')
    return ($full -ieq $root) -or $full.StartsWith($root + '\', [StringComparison]::OrdinalIgnoreCase)
  }

  $files = New-Object System.Collections.Generic.List[string]
  $where = $null
  try { $where = ((& { $ErrorActionPreference = 'Continue'; & $Exe manifest where --json 2>$null }) -join "`n") | ConvertFrom-Json | ForEach-Object { $_ } } catch { $where = $null }
  if (($null -ne $where) -and ($null -ne $where.manifest)) {
    if ($where.manifest.exists) { $files.Add([string]$where.manifest.path) }
  } else {
    foreach ($c in @($env:DRAGLINT_MANIFEST, (Join-Path $env:APPDATA 'drag-lint\drag-lint.json'))) {
      if ($c -and (Test-Path -LiteralPath $c)) { $files.Add($c) }
    }
  }
  $beside = Join-Path (Split-Path -Parent $Exe) 'drag-lint.json'
  if ((Test-Path -LiteralPath $beside) -and -not ($files -icontains $beside)) { $files.Add($beside) }

  $why = New-Object System.Collections.Generic.List[string]
  foreach ($f in $files) {
    try { $m = [IO.File]::ReadAllText($f) | ConvertFrom-Json -ErrorAction Stop | ForEach-Object { $_ } }
    catch { $why.Add("$f :: cannot be read ($($_.Exception.Message)) -- its sections cannot be checked"); continue }
    $ix = $m.indexes
    if ($null -eq $ix) { continue }
    $base = Split-Path -Parent $f
    $top  = [string]$ix.outDir
    if ($top -and -not (Test-Inside $top $base)) { $why.Add("$f :: indexes.outDir = $top") }
    foreach ($s in @($ix.sections)) {
      if ($null -eq $s) { continue }
      $n  = [string]$s.name
      $db = [string]$s.db
      $od = [string]$s.outDir
      if ($db -and -not (Test-Inside $db $base)) { $why.Add("$f :: section '$n' db = $db") }
      if ($od -and -not (Test-Inside $od $base)) { $why.Add("$f :: section '$n' outDir = $od") }
      if (-not $db -and -not $od -and -not $top) { $why.Add("$f :: section '$n' names no db and no outDir (its DB lands in the engine's default folder)") }
      foreach ($inc in @($s.include)) {
        if ($inc -and -not (Test-Inside ([string]$inc) $base)) { $why.Add("$f :: section '$n' include = $inc") }
      }
    }
  }
  return $why.ToArray()   # unrolled: callers wrap the call in @()
}
