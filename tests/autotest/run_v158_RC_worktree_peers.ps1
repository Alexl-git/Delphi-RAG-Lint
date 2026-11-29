<#
  run_v158_RC_worktree_peers.ps1 -- v158 RC-5 (REV-157 nit 1): a shared unit linted from a
  WORKTREE copy of a project DB is judged by the worktree copies of its sibling projects.

  REV-157 linted the plugin from wt\src\delphi-plugin\_D-RAG\dclDragLintWizard.sqlite: a DB
  the manifest does not register, so (v1511 F1) every sibling was remapped to "the file of
  the same name beside --db" -- which a worktree never has (the CLI's copy is at
  wt\src\cli\_D-RAG\drag-lint.sqlite) -- and dropped. Core.Model was then judged by the
  plugin alone: unused-global on DRAGLINT_VERSION, DRAGLINT_EXTRACTOR_VERSION and
  CLA_KIND_IDENT, all three named by the CLI. Now a copy that sits in a `_D-RAG` folder
  mirrors each registered sibling DB to the same relative place under the copy's root.

  Hermetic fixture via --config: sections SecA (R\pa\_D-RAG\a.sqlite) and SecB
  (R\pb\_D-RAG\b.sqlite) share shared\consts.pas; ONLY_B is named by SecB alone, NOBODY by
  neither. The "worktree" W holds copies at W\pa\_D-RAG\a.sqlite and W\pb\_D-RAG\b.sqlite.
    A  positive control: --db = the registered R\pa DB -> ONLY_B silent, NOBODY reported
    B  --db = the worktree copy W\pa -> ONLY_B silent (judged by W\pb), NOBODY reported, and
       no trace line opens a registered R\ DB (F1 still holds)
    C  a worktree copy whose sibling copy is ABSENT -> the sibling is dropped as before

  Usage: pwsh -File tests\autotest\run_v158_RC_worktree_peers.ps1 [-Exe <exe>]
#>
param([string]$Exe = '')
if (-not $Exe) { $Exe = (Join-Path $PSScriptRoot '..\..\src\cli\Win64\Debug\drag-lint.exe') }
$ErrorActionPreference = 'Stop'
$exePath = (Resolve-Path $Exe).Path
$scratch = Join-Path $env:TEMP ("v158_rc_wtpeers_" + $PID)
$fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { Write-Host "PASS $Name" } else { Write-Host "FAIL $Name $Detail" -ForegroundColor Red; $script:fail++ }
}
function WriteAscii([string]$Path, [string]$Text) {
  $t = $Text -replace "`r`n", "`n" -replace "`n", "`r`n"
  [IO.File]::WriteAllText($Path, $t, (New-Object System.Text.ASCIIEncoding))
}
function ReadTrace([string]$Path) { if (Test-Path -LiteralPath $Path) { [IO.File]::ReadAllText($Path) } else { '' } }
function LintGlobals([string]$Db, [string]$Cfg, [string]$Trace) {
  $env:DRAGLINT_PEER_TRACE = $Trace
  $raw = (& { $ErrorActionPreference = 'Continue'; & $exePath lint-all --db $Db --config $Cfg --rule unused-global --library-db none --json 2>$null } | Out-String)
  $j = @()
  try { $j = @($raw | ConvertFrom-Json | ForEach-Object { $_ }) } catch { }
  return ,@($j | Where-Object { $_.rule -eq 'unused-global' } | ForEach-Object { $_.message })
}
$oldTrace = $env:DRAGLINT_PEER_TRACE
try {
  $R = Join-Path $scratch 'R'; $W = Join-Path $scratch 'W'
  foreach ($d in 'R\shared', 'R\pa', 'R\pb', 'W\pa\_D-RAG', 'W\pb\_D-RAG', 'W2\pa\_D-RAG') { New-Item -ItemType Directory -Path (Join-Path $scratch $d) -Force | Out-Null }
  WriteAscii (Join-Path $R 'shared\consts.pas') "unit consts;`n`ninterface`n`nconst`n  ONLY_B = 7;`n  NOBODY = 9;`n  BOTH = 3;`n`nimplementation`n`nend.`n"
  WriteAscii (Join-Path $R 'pa\a.pas') "unit a;`n`ninterface`n`nfunction RunA: Integer;`n`nimplementation`n`nuses`n  consts;`n`nfunction RunA: Integer;`nbegin`n  Result:= BOTH;`nend;`n`nend.`n"
  WriteAscii (Join-Path $R 'pb\b.pas') "unit b;`n`ninterface`n`nfunction RunB: Integer;`n`nimplementation`n`nuses`n  consts;`n`nfunction RunB: Integer;`nbegin`n  Result:= ONLY_B + BOTH;`nend;`n`nend.`n"
  $dbA = Join-Path $R 'pa\_D-RAG\a.sqlite'; $dbB = Join-Path $R 'pb\_D-RAG\b.sqlite'
  $cfg = Join-Path $scratch 'manifest.drag-lint.json'
  @"
{
  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },
  "indexes": {
    "outDir": "out",
    "sections": [
      { "name": "SecA", "db": "$($dbA -replace '\\', '\\')", "include": ["R\\shared", "R\\pa"] },
      { "name": "SecB", "db": "$($dbB -replace '\\', '\\')", "include": ["R\\shared", "R\\pb"] }
    ]
  }
}
"@ | Set-Content $cfg -Encoding ascii
  # Each DB is a PROJECT index (its project_tag names it), as a real _D-RAG index is.
  WriteAscii (Join-Path $R 'pa\pa.dpr') "program pa;`n`nuses`n  consts in '..\shared\consts.pas',`n  a in 'a.pas';`n`nbegin`n  RunA;`nend.`n"
  WriteAscii (Join-Path $R 'pb\pb.dpr') "program pb;`n`nuses`n  consts in '..\shared\consts.pas',`n  b in 'b.pas';`n`nbegin`n  RunB;`nend.`n"
  Push-Location $scratch
  try {
    & { $ErrorActionPreference = 'Continue'; & $exePath index --project (Join-Path $R 'pa\pa.dpr') --db $dbA --library-db none 2>&1 | ForEach-Object { "$_" } } | Out-Null
    & { $ErrorActionPreference = 'Continue'; & $exePath index --project (Join-Path $R 'pb\pb.dpr') --db $dbB --library-db none 2>&1 | ForEach-Object { "$_" } } | Out-Null
  } finally { Pop-Location }
  Check '0. sanity: both registered DBs exist in their _D-RAG folders' ((Test-Path $dbA) -and (Test-Path $dbB))

  # A -- the registered DB: the manifest's sibling judges the shared unit
  $mA = LintGlobals $dbA $cfg (Join-Path $scratch 'traceA.txt')
  Check 'A1. registered: ONLY_B (named by SecB) is not reported' (-not ($mA -match '\bONLY_B\b')) ($mA -join ' | ')
  Check 'A2. registered: NOBODY is reported (positive control)' ([bool]($mA -match '\bNOBODY\b')) ($mA -join ' | ')

  # B -- the worktree copy set
  $cpA = Join-Path $W 'pa\_D-RAG\a.sqlite'; $cpB = Join-Path $W 'pb\_D-RAG\b.sqlite'
  Copy-Item $dbA $cpA; Copy-Item $dbB $cpB
  $trB = Join-Path $scratch 'traceB.txt'
  $mB = LintGlobals $cpA $cfg $trB
  $tB = ReadTrace $trB
  Check 'B1. worktree copy: ONLY_B is not reported (judged by the worktree copy of SecB)' (-not ($mB -match '\bONLY_B\b')) ($mB -join ' | ')
  Check 'B2. worktree copy: NOBODY is still reported' ([bool]($mB -match '\bNOBODY\b')) ($mB -join ' | ')
  Check 'B3. the sibling is remapped to the worktree copy' ($tB -match ('(?m)^sibling-remap [^\r\n]*\\pb\\_D-RAG\\b\.sqlite -> ' + [regex]::Escape($cpB))) $tB
  $rDir = [regex]::Escape($R + '\')
  Check 'B4. no trace line opens or runs a registered R\ DB' (-not ($tB -match "(?m)^(peer|sibling-open) [^\r\n]*$rDir")) $tB

  # C -- the sibling's worktree copy is missing: dropped, as before
  $cpA2 = Join-Path $scratch 'W2\pa\_D-RAG\a.sqlite'
  Copy-Item $dbA $cpA2
  $trC = Join-Path $scratch 'traceC.txt'
  $null = LintGlobals $cpA2 $cfg $trC
  $tC = ReadTrace $trC
  Check 'C1. no worktree copy of the sibling: remapped to (none)' ($tC -match '(?m)^sibling-remap [^\r\n]*\\pb\\_D-RAG\\b\.sqlite -> \(none\)') $tC
} finally {
  $env:DRAGLINT_PEER_TRACE = $oldTrace
  if ($env:RC_KEEP -ne '1' -and (Test-Path -LiteralPath $scratch)) { [IO.Directory]::Delete($scratch, $true) }
}
if ($fail -gt 0) { Write-Host "FAIL ($fail)" -ForegroundColor Red; exit 1 }
Write-Host 'PASS' -ForegroundColor Green; exit 0
