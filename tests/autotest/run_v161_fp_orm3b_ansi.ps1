<#
  run_v161_fp_orm3b_ansi.ps1 -- v161 FP-ORM3B: the OOA2 lane (abstract-method-not-
  overridden, handler-type-never-raised) must read a non-UTF-8 (ANSI / cp1252)
  source instead of skipping it. 1.60 on ORM3 SERVER logged
    "v151 lane OOA2: CheckFile skipped for SOFTWID.PAS (EEncodingError: No mapping
     for the Unicode character exists in the target multi-byte code page)"
  because ReadSource decoded every file as strict UTF-8.

  The fixture carries one cp1252 byte ($B0, degree sign) in a comment and a
  handler for a project exception type nothing raises. Checks:
    * no "skipped for" line for the fixture on stderr;
    * POSITIVE CONTROL: handler-type-never-raised FIRES on the ANSI file (the lane
      really ran -- silence alone would pass with the lane switched off).
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v161-fporm3b-ansi-$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
[void][IO.Directory]::CreateDirectory("$WorkDir\src")

$Fixture = @"
unit uV161Ansi;
interface
uses System.SysUtils;
type
  EV161Never = class(Exception);
procedure Probe;
implementation
{ angle 90 DEGREE_SIGN -- one cp1252 byte, invalid as UTF-8 }
procedure Probe;
begin
  try
    WriteLn('x');
  except
    on E: EV161Never do WriteLn(E.Message);
  end;
end;
end.
"@
$text  = ($Fixture -replace "`r`n", "`n") -replace "`n", "`r`n"
$bytes = [Text.Encoding]::ASCII.GetBytes($text)
$mark  = [Text.Encoding]::ASCII.GetBytes('DEGREE_SIGN')
$list  = [Collections.Generic.List[byte]]::new()
for ($i = 0; $i -lt $bytes.Length; $i++) {
  $hit = ($i + $mark.Length -le $bytes.Length)
  if ($hit) { for ($k = 0; $k -lt $mark.Length; $k++) { if ($bytes[$i + $k] -ne $mark[$k]) { $hit = $false; break } } }
  if ($hit) { $list.Add(0xB0); $i += $mark.Length - 1 } else { $list.Add($bytes[$i]) }
}
$file = "$WorkDir\src\uV161Ansi.pas"
[IO.File]::WriteAllBytes($file, $list.ToArray())
$db = "$WorkDir\fixture.sqlite"
$null = & { $ErrorActionPreference = 'Continue'; & $Exe index "$WorkDir\src" --db $db 2>&1 }
$errFile = "$WorkDir\stderr.txt"
$raw = & { $ErrorActionPreference = 'Continue'; & $Exe lint $file --db $db --json 2>$errFile }
$err = if (Test-Path $errFile) { Get-Content $errFile -Raw } else { '' }
$rules = @()
try { $rules = @($raw | ConvertFrom-Json | ForEach-Object { $_ } | ForEach-Object { $_.rule }) } catch { $rules = @() }
Write-Host ("  rules: " + (($rules | Sort-Object -Unique) -join ',')) -ForegroundColor DarkGray
Check 'the ANSI source is not skipped by the OOA2 lane' (-not ($err -match 'skipped for uV161Ansi\.pas')) (($err -split "`n" | Where-Object { $_ -match 'skipped' }) -join ' | ')
Check 'POSITIVE CONTROL: handler-type-never-raised fires on the ANSI file' ($rules -contains 'handler-type-never-raised')
[IO.Directory]::Delete($WorkDir, $true)
if ($script:Failed) { Write-Host 'FAIL'; exit 1 } else { Write-Host 'PASS'; exit 0 }