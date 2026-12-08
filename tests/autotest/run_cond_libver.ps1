<#
  run_cond_libver.ps1 -- COND-LIBVER (1.67): the library index is named per platform AND compiler,
  library-<Platform>-<Compiler>.sqlite, the legacy name stays an alias until `migrate-dbs --apply`.

  Pins (spec SPEC-COND-INDEX.md section 1.4):
    A  the {compiler} token expands: the plan JSON names library-Win32-D13.sqlite, compiler D13
    B  a library section pinned to Studio 23.0 ("studio": "23.0") resolves ...-D12.sqlite, skip_build
       true, and the text dry run counts it out of "Sections to build"
    C  only the legacy file on disk: resolve-dbs returns the legacy path + a one-line NOTE (alias)
    D  migrate-dbs --apply renames it (bytes unchanged = fingerprint unchanged, nothing deleted),
       resolve-dbs then returns the fresh name and no NOTE
    E  POSITIVE CONTROL: both files on disk -> the fresh name wins, no NOTE, the legacy file untouched
    F  the shipped manifests (dll-win32 / dll-win64) use the {compiler} template

  Fixture only: a scratch manifest + empty stand-in files; no real library DB is read or written.
  Run from a neutral cwd, pwsh 7.
#>
[CmdletBinding()]
param([string]$Exe = '')
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$ErrorActionPreference = 'Stop'; $script:fail = $false
function Check($n, $ok, $d) { Write-Host ('[{0}] {1}' -f @('FAIL', 'PASS')[[int][bool]$ok], $n) -ForegroundColor (@('Red', 'Green')[[int][bool]$ok]); if (-not $ok) { if ($d) { Write-Host "      $d" -ForegroundColor DarkGray }; $script:fail = $true } }
function Run([string[]]$a) { $o = (& { $ErrorActionPreference = 'Continue'; & $exe @a 2>&1 | ForEach-Object { "$_" } } | Out-String); return @{ Out = $o; Code = $LASTEXITCODE } }

$exe = (Resolve-Path $Exe).Path
$scratch = Join-Path C:\TEMP "draglint_condlibver_$PID"
if (Test-Path $scratch) { [IO.Directory]::Delete($scratch, $true) }
New-Item -ItemType Directory -Path $scratch | Out-Null
try {
  $out = Join-Path $scratch 'out'; $src = Join-Path $scratch 'src'
  New-Item -ItemType Directory -Path $out, $src | Out-Null
  $outJ = $out.Replace('\', '/'); $srcJ = $src.Replace('\', '/')
  $cfg = Join-Path $scratch 'drag-lint.json'
  $mf = '{ "indexes": { "outDir": "' + $outJ + '", "sections": [ ' +
        '{ "name": "Library", "source": "registry-libraries", "db": "library-{platform}-{compiler}.sqlite", "platforms": ["Win32"], "include": ["' + $srcJ + '"] }, ' +
        '{ "name": "LibraryOld", "source": "registry-libraries", "studio": "23.0", "db": "libold-{platform}-{compiler}.sqlite", "platforms": ["Win32"], "include": ["' + $srcJ + '"] } ] } }'
  [IO.File]::WriteAllText($cfg, $mf, [Text.Encoding]::ASCII)
  $fresh  = Join-Path $out 'library-Win32-D13.sqlite'
  $legacy = Join-Path $out 'library-Win32.sqlite'
  Push-Location C:\TEMP

  # A, B -- the plan
  $r = Run @('index', '--all', '--dry-run', '--json', '--config', $cfg, '--platform', 'Win32')
  $plan = $null; try { $plan = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  Check 'A0 the dry run printed a plan JSON' ($null -ne $plan -and $plan.sections) $r.Out.Substring(0, [Math]::Min(300, $r.Out.Length))
  if ($plan -and $plan.sections) {
    $lib = $plan.sections | Where-Object { $_.name -eq 'Library' } | Select-Object -First 1
    $old = $plan.sections | Where-Object { $_.name -eq 'LibraryOld' } | Select-Object -First 1
    Check 'A  Library db = library-Win32-D13.sqlite' ($lib -and (Split-Path $lib.db -Leaf) -eq 'library-Win32-D13.sqlite') ("db=" + $lib.db)
    Check 'A  Library compiler = D13, skip_build false' ($lib -and $lib.compiler -eq 'D13' -and $lib.skip_build -eq $false) ("compiler=" + $lib.compiler)
    Check 'B  pinned section db = libold-Win32-D12.sqlite' ($old -and (Split-Path $old.db -Leaf) -eq 'libold-Win32-D12.sqlite') ("db=" + $old.db)
    Check 'B  pinned section skip_build true' ($old -and $old.skip_build -eq $true) ''
  }
  $t = Run @('index', '--all', '--dry-run', '--config', $cfg, '--platform', 'Win32')
  Check 'B  text dry run builds 1 section (the D12 one is skipped)' ($t.Out -match 'Sections to build: 1\b') ($t.Out -split "`r?`n" | Select-String 'Sections to build')

  # C -- only the legacy file
  [IO.File]::WriteAllBytes($legacy, [byte[]](1..64))
  $rd = Run @('resolve-dbs', '--config', $cfg, '--platform', 'Win32')
  Check 'C  resolve-dbs returns the legacy path' ($rd.Out -match [regex]::Escape($legacy)) $rd.Out
  Check 'C  resolve-dbs says it is the legacy name (NOTE ... legacy name)' ($rd.Out -match 'NOTE:.*legacy name') $rd.Out
  Check 'C  resolve-dbs does not list the fresh name as a file' (-not (($rd.Out -split "`r?`n") -contains $fresh)) $rd.Out

  # D -- migrate renames
  $hashBefore = (Get-FileHash $legacy -Algorithm SHA256).Hash
  $dry = Run @('migrate-dbs', '--config', $cfg)
  Check 'D  migrate-dbs dry run names the rename and touches nothing' (($dry.Out -match 'library-Win32-D13\.sqlite') -and (Test-Path $legacy) -and -not (Test-Path $fresh)) $dry.Out
  $ap = Run @('migrate-dbs', '--config', $cfg, '--apply')
  Check 'D  migrate-dbs --apply exits 0' ($ap.Code -eq 0) $ap.Out
  Check 'D  legacy file gone, fresh file present, bytes identical' ((-not (Test-Path $legacy)) -and (Test-Path $fresh) -and ((Get-FileHash $fresh -Algorithm SHA256).Hash -eq $hashBefore)) ''
  $rd2 = Run @('resolve-dbs', '--config', $cfg, '--platform', 'Win32')
  Check 'D  resolve-dbs now returns the fresh name, no NOTE' (($rd2.Out -match [regex]::Escape($fresh)) -and ($rd2.Out -notmatch 'legacy name')) $rd2.Out

  # E -- positive control: both on disk
  [IO.File]::WriteAllBytes($legacy, [byte[]](9..40))
  $rd3 = Run @('resolve-dbs', '--config', $cfg, '--platform', 'Win32')
  Check 'E  both files: fresh name returned, legacy name absent from the answer, no NOTE' (($rd3.Out -match [regex]::Escape($fresh)) -and (($rd3.Out -split "`r?`n") -notcontains $legacy) -and ($rd3.Out -notmatch 'legacy name')) $rd3.Out
  Check 'E  both files: the legacy file is untouched' ((Get-Item $legacy).Length -eq 32) ''
  Pop-Location

  # F -- shipped templates
  $repo = (Resolve-Path "$PSScriptRoot\..\..").Path
  foreach ($d in 'dll-win32', 'dll-win64') {
    $txt = [IO.File]::ReadAllText("$repo\third_party\$d\drag-lint.json")
    Check "F  shipped $d manifest names library-{platform}-{compiler}.sqlite" ($txt.Contains('library-{platform}-{compiler}.sqlite')) ''
  }
}
finally {
  try { Pop-Location } catch { }
  [IO.Directory]::Delete($scratch, $true)
}
if ($script:fail) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'PASS' -ForegroundColor Green; exit 0
