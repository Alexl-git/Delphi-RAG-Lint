<#
  run_v163_fp_tail_facts.ps1 -- 1.63 FP-TAIL163 lane, the fact-based part (PLAN-163 T5, X6-1 refs.access_mode).
  (G) global-formatsettings-modified: the .scm query sees only `FormatSettings.X :=`. With a 1.63 index the
      member-access refs carry access_mode, so `Inc(FormatSettings.X)` (readwrite) and `TakeVar(FormatSettings.X)`
      (var argument) are reported too (lint-all). Negatives: reads, `@FormatSettings.X` (addr: no proof of a
      write), a LOCAL named FormatSettings. Pre-1.63 control: a DB the -OldExe built carries no access_mode ->
      the new arm stays silent (today's answer).
  (C) find-callers tags a member-access site [readwrite] / [var] (it printed only [read] / [write]).
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$OldExe  = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-fptail163f-$PID"
)
if (-not $OldExe -and $env:DRAGLINT_OLD_EXE) { $OldExe = $(& "$PSScriptRoot\lib\OldEngineBelow.ps1" -Below '1.63.0') }   # v164 BATTFIX2: the battery's previous release is 1.63 now; P0 needs a PRE-1.63 engine   # battery: INT sets DRAGLINT_OLD_EXE to a pre-1.63 engine (the battery passes no -OldExe)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false; $script:Passed = 0
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }; $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1}" -f $s, $n) -ForegroundColor $c
  if ($ok) { $script:Passed++ } else { if ($d) { Write-Host "      $d" -ForegroundColor DarkGray }; $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\lib\HermeticEngine.ps1"; $Exe = Get-HermeticEngine $Exe
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
New-Item -ItemType Directory -Force $WorkDir | Out-Null
function RowsOf([string]$o) { $r = @(); try { $r = @(($o | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ }) } catch { $r = @() }; return ,$r }
function At($rows, [string]$rule, [int]$line) { @($rows | Where-Object { $_.rule -eq $rule -and $_.start_line -eq $line }) }
$R = 'global-formatsettings-modified'

$src = Join-Path $WorkDir 'src'; New-Item -ItemType Directory -Force $src | Out-Null
$pas = @(
  'unit fsw;', '', 'interface', '', 'uses', '  System.SysUtils;', '',                                  # 1-7
  'procedure TakeVar(var C: Char);', 'function ReadSep: Boolean;', 'procedure IncSep;',               # 8-10
  'procedure WriteSep;', 'procedure PassSep;', 'function AddrSep: PChar;', 'procedure LocalSep;', '',  # 11-15
  'implementation', '',                                                                                # 16-17
  'procedure TakeVar(var C: Char);', 'begin', '  C:= ''.'';', 'end;', '',                              # 18-22
  'function ReadSep: Boolean;', 'begin', '  Result:= FormatSettings.DecimalSeparator = '','';',         # 23-25
  '  if FormatSettings.ThousandSeparator <> ''.'' then Result:= False;', 'end;', '',                   # 26-28
  'procedure IncSep;', 'begin', '  Inc(FormatSettings.DecimalSeparator);', 'end;', '',                 # 29-33
  'procedure WriteSep;', 'begin', '  FormatSettings.DecimalSeparator:= ''.'';', 'end;', '',            # 34-38
  'procedure PassSep;', 'begin', '  TakeVar(FormatSettings.DecimalSeparator);', 'end;', '',            # 39-43
  'function AddrSep: PChar;', 'begin', '  Result:= @FormatSettings.DecimalSeparator;', 'end;', '',     # 44-48
  'procedure LocalSep;', 'var', '  FormatSettings: TFormatSettings;', 'begin',                         # 49-52
  '  FormatSettings:= TFormatSettings.Create;', '  TakeVar(FormatSettings.DecimalSeparator);', 'end;', '', 'end.')  # 53-57
[IO.File]::WriteAllText((Join-Path $src 'fsw.pas'), (($pas -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)

function LintAll([string]$exe, [string]$db) {
  Push-Location $src
  try {
    & { $ErrorActionPreference = 'Continue'; & $exe index $src --db $db --library-db none 2>&1 | ForEach-Object { "$_" } } | Out-Null
  } finally { Pop-Location }
}
$db = Join-Path $WorkDir 'fsw.sqlite'
LintAll $Exe $db
Push-Location $src
try {
  $la = (& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db --json --library-db none 2>$null } | Out-String)
  $rows = RowsOf $la
  Check 'G SANITY: lint-all JSON parsed and the .scm arm still fires on FormatSettings.X :=' (@(At $rows $R 36).Count -ge 1) $la
  Check 'G1: Inc(FormatSettings.DecimalSeparator) reported (access_mode readwrite)' (@(At $rows $R 31).Count -eq 1) $la
  Check 'G2: TakeVar(FormatSettings.DecimalSeparator) reported (access_mode var)' (@(At $rows $R 41).Count -eq 1) $la
  Check 'G3 NEG: reads (lines 25 / 26) stay silent' ((@(At $rows $R 25).Count + @(At $rows $R 26).Count) -eq 0) $la
  Check 'G4 NEG: @FormatSettings.X (addr) stays silent' (@(At $rows $R 46).Count -eq 0) $la
  Check 'G5 NEG: a LOCAL named FormatSettings passed as var stays silent' (@(At $rows $R 54).Count -eq 0) $la
  $g5 = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --db $db --query "SELECT access_mode, receiver_text FROM refs WHERE kind = 'member-access' AND start_line = 54" 2>&1 | ForEach-Object { "$_" } } | Out-String)
  Check 'G5 CONTROL: line 54 IS a var-mode FormatSettings member access (only the shadow check silences it)' ($g5 -match 'var\s+FormatSettings') $g5
  $fc = (& { $ErrorActionPreference = 'Continue'; & $Exe query find-callers --name DecimalSeparator --db $db 2>&1 | ForEach-Object { "$_" } } | Out-String)
  Check 'C1: find-callers tags the Inc site [readwrite]' ($fc -match 'fsw\.pas:31:\d+\s+DecimalSeparator[^\r\n]*\[readwrite\]') $fc
  Check 'C2: find-callers tags the var-argument site [var]' ($fc -match 'fsw\.pas:41:\d+\s+DecimalSeparator[^\r\n]*\[var\]') $fc
  Check 'C3 CONTROL: the read site keeps [read]' ($fc -match 'fsw\.pas:25:\d+\s+DecimalSeparator[^\r\n]*\[read\]') $fc
} finally { Pop-Location }

if ($OldExe -and (Test-Path $OldExe)) {
  $OldExe = (Resolve-Path $OldExe).Path
  $db0 = Join-Path $WorkDir 'fsw-old.sqlite'
  LintAll $OldExe $db0
  Push-Location $src
  try {
    $la0 = (& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db0 --json --library-db none 2>$null } | Out-String)
    $rows0 = RowsOf $la0
    Check 'P0: pre-1.63 DB (built by -OldExe): the fact arm is silent, the .scm arm still fires' ((@(At $rows0 $R 31).Count + @(At $rows0 $R 41).Count) -eq 0 -and @(At $rows0 $R 36).Count -ge 1) $la0
  } finally { Pop-Location }
} else { Write-Host '  [SKIP] P0: no -OldExe given' }
Write-Host ("{0} PASS" -f $script:Passed)
if (-not $script:Failed -and (Test-Path $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
if ($script:Failed) { exit 1 }
