<#
  run_v161_perf_heavy_init.ps1 -- lane PERF2 (1.61 row 20).

  heavy-initialization took 555 s of lint-all on drag-lint's own index. Timers inside the rule put 517 s in
  LibraryTarget: it read the library store's symbols of a called name (FindSymbolsByExactName, then
  GetFilePath per hit) once per (calling file, receiver, name) key, so a name called from N files -- Create,
  Add, Format -- was read N times. The rule now reads each name once and each library file's unit name once.

  Observable: under DRAGLINT_PROFILE the rule prints
    heavy-initialization: <r> library name read(s) for <n> lookup(s)
  on stderr. Fixture: a library unit uLibReg whose LibOpen creates a TRegistry, and 10 project units whose
  initialization calls LibOpen (uses uLibReg): 10 lookups of one name.

    1  both indexes exit 0
    2  the profile line is printed                                    (RED before the fix)
    3  1 library name read for 10 lookups                             (RED before the fix)
    4  positive control: 10 findings, one per uInit*.pas, each naming registry via uLibReg.LibOpen and
       anchored at that unit's own LibOpen call (line 10, col 3)
    5  negative control: uQuiet (its initialization reaches nothing heavy) has no finding

  Usage: pwsh -File tests\autotest\run_v161_perf_heavy_init.ps1 [-Exe <drag-lint.exe>]
#>
param([string]$Exe = "third_party\dll-win64\drag-lint.exe")
$ErrorActionPreference = "Stop"
$repo = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$exePath = (Resolve-Path (Join-Path $repo $Exe) -ErrorAction SilentlyContinue)
if (-not $exePath) { $exePath = Resolve-Path $Exe }
$exePath = $exePath.Path
$scratch = Join-Path C:\TEMP "draglint_v161_perf_heavy_$PID"
$script:fail = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $tag = if ($Ok) { 'PASS' } else { 'FAIL' }
  Write-Host ("[{0}] {1}{2}" -f $tag, $Name, $(if ($Detail) { "  ($Detail)" } else { '' }))
  if (-not $Ok) { $script:fail = $true }
}
function Emit([string]$Dir, [string]$Name, [string]$Text) {
  [System.IO.File]::WriteAllText((Join-Path $Dir $Name), (($Text -replace "`r`n", "`n") -replace "`n", "`r`n"), [System.Text.Encoding]::ASCII)
}
try {
  if (Test-Path $scratch) { [System.IO.Directory]::Delete($scratch, $true) }
  $src = Join-Path $scratch 'src'
  $lib = Join-Path $scratch 'lib'
  [void][System.IO.Directory]::CreateDirectory($src)
  [void][System.IO.Directory]::CreateDirectory($lib)
  Emit $lib 'uLibReg.pas' ("unit uLibReg;`n`ninterface`n`nprocedure LibOpen;`n`nimplementation`n`n" +
    "procedure LibOpen;`nvar`n  R: TObject;`nbegin`n  R:= TRegistry.Create;`nend;`n`nend.`n")
  for ($i = 1; $i -le 10; $i++) {
    Emit $src "uInit$i.pas" ("unit uInit$i;`n`ninterface`n`nimplementation`n`nuses uLibReg;`n`ninitialization`n  LibOpen;`nend.`n")
  }
  Emit $src 'uQuiet.pas' "unit uQuiet;`n`ninterface`n`nimplementation`n`nvar`n  N: Integer;`n`ninitialization`n  N:= 1;`nend.`n"
  $db = Join-Path $scratch 'hi.sqlite'
  $libDb = Join-Path $scratch 'lib.sqlite'
  $errFile = Join-Path $scratch 'lint.err'
  $jsonFile = Join-Path $scratch 'lint.json'
  Push-Location C:\TEMP
  try {
    & { $ErrorActionPreference = 'Continue'; & $exePath index $lib --db $libDb 2>&1 | ForEach-Object { "$_" } } | Out-Null
    $libExit = $LASTEXITCODE
    & { $ErrorActionPreference = 'Continue'; & $exePath index $src --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
    Check 'both indexes exit 0' (($libExit -eq 0) -and ($LASTEXITCODE -eq 0)) "lib=$libExit project=$LASTEXITCODE"
    $env:DRAGLINT_PROFILE = '1'
    $env:DRAGLINT_RULE_CACHE = '0'
    try {
      & { $ErrorActionPreference = 'Continue'; & $exePath lint-all --db $db --db $libDb --rule heavy-initialization --json 1> $jsonFile 2> $errFile } | Out-Null
    } finally {
      Remove-Item Env:DRAGLINT_PROFILE -ErrorAction SilentlyContinue
      Remove-Item Env:DRAGLINT_RULE_CACHE -ErrorAction SilentlyContinue
    }
  } finally { Pop-Location }
  $err = if (Test-Path $errFile) { [System.IO.File]::ReadAllText($errFile) } else { '' }
  $m = [regex]::Match($err, 'heavy-initialization: (\d+) library name read\(s\) for (\d+) lookup\(s\)')
  Check 'profile line printed' $m.Success
  $detail = if ($m.Success) { "$($m.Groups[1].Value) read(s) for $($m.Groups[2].Value) lookup(s)" } else { 'no line' }
  Check 'each library name read once: 1 read for 10 lookups' ($m.Success -and $m.Groups[1].Value -eq '1' -and $m.Groups[2].Value -eq '10') $detail
  $raw = if (Test-Path $jsonFile) { [System.IO.File]::ReadAllText($jsonFile) } else { '' }
  $all = @()
  if ($raw.Trim()) { $all = @($raw | ConvertFrom-Json | ForEach-Object { $_ }) }
  $heavy = @($all | Where-Object { $_.rule_id -eq 'heavy-initialization' -or $_.rule -eq 'heavy-initialization' })
  $initHits = @($heavy | Where-Object { ($_.file_path -replace '.*[\\/]', '') -match '^uInit\d+\.pas$' })
  $good = @($initHits | Where-Object { $_.message -match 'registry \(uLibReg\.LibOpen\)' -and $_.start_line -eq 10 -and $_.start_col -eq 3 })
  $distinct = @($initHits | ForEach-Object { $_.file_path -replace '.*[\\/]', '' } | Sort-Object -Unique)
  Check 'positive control: 10 findings, one per uInit unit, registry via uLibReg.LibOpen at the own call (10:3)' (($heavy.Count -eq 10) -and ($good.Count -eq 10) -and ($distinct.Count -eq 10)) "findings=$($heavy.Count) good=$($good.Count) units=$($distinct.Count)"
  $quiet = @($heavy | Where-Object { $_.file_path -match 'uQuiet\.pas$' })
  Check 'negative control: uQuiet has no finding' ($quiet.Count -eq 0) "got=$($quiet.Count)"
} finally {
  if ((Test-Path $scratch) -and ($env:DL_KEEP_WORKDIR -ne '1')) { [System.IO.Directory]::Delete($scratch, $true) }
}
if ($script:fail) { Write-Host 'run_v161_perf_heavy_init: FAIL'; exit 1 }
Write-Host 'run_v161_perf_heavy_init: PASS'; exit 0
