<#
  run_v167_decide.ps1 -- DECIDE-167 owner rulings 2026-12-07.
    D1 public-writable-field is superseded by public-field: OFF by default (rules --json), one field
       -> exactly ONE finding (public-field). public-field says "writable" when no read-only
       property fronts the field; control: a field with a read-only property facade keeps the
       non-writable wording. public-writable-field still runs with --rule.
    D2 local-field-prefix: the TField-typed-local exemption is gone; a hand-written local
       "FText: TField" fires. Control: an IDE-generated published field (qryItemsNAME: TStringField)
       is not a local and draws nothing.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$WorkDir = "$env:TEMP\drag-lint-decide167-$PID")
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') { Write-Host ("  [{0}] {1} {2}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $n, $d); if (-not $ok) { $script:Failed = $true } }
function W([string]$Path, [string]$Text) { [IO.File]::WriteAllText($Path, ($Text -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII) }
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe"; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$RulesDir = Join-Path (Split-Path $Exe) 'rules'
try {
  if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
  [void][IO.Directory]::CreateDirectory($WorkDir)
  W "$WorkDir\UPub.pas" @"
unit UPub;

interface

type
  TFoo = class
  public
    Writable: Integer;
    FFacaded: Integer;
    property Facaded: Integer read FFacaded;
  end;

implementation

end.
"@
  W "$WorkDir\ULfp.pas" @"
unit ULfp;

interface

uses Data.DB;

type
  TFrmX = class
  published
    qryItemsNAME: TStringField;
  end;

procedure Run;

implementation

procedure Run;
var
  FText: TField;
begin
  FText:= nil;
end;

end.
"@
  function Lint([string]$File, [string[]]$Extra) {
    $o = & { $ErrorActionPreference = 'Continue'; & $Exe lint "$WorkDir\$File" --rules-dir $RulesDir @Extra 2>&1 } | Out-String
    return @($o -split "`r?`n" | Where-Object { $_ -match '\[(public-field|public-writable-field|local-field-prefix)\]|(public-field|public-writable-field|local-field-prefix):' })
  }
  $rj = (& $Exe rules --json | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
  $pw = @($rj.rules | Where-Object { $_.id -eq 'public-writable-field' })[0]
  Check 'D1 public-writable-field default OFF' ($pw -and ($pw.default_enabled -eq $false)) "default_enabled=$($pw.default_enabled)"
  $hits = Lint 'UPub.pas' @()
  Write-Host ($hits -join "`n")
  Check 'D1 default run: exactly 2 findings (one per field, public-field only)' ($hits.Count -eq 2) "n=$($hits.Count)"
  Check 'D1 no public-writable-field in the default run' (-not ($hits -match 'public-writable-field'))
  Check 'D1 Writable field: writable wording' (@($hits | Where-Object { $_ -match 'Writable' -or $_ -match 'writable field' }).Count -ge 1 -and ($hits -match 'Public writable field'))
  Check 'D1 control: facaded field keeps the non-writable wording' (@($hits | Where-Object { $_ -match 'already fronts' }).Count -eq 1)
  $viaRule = Lint 'UPub.pas' @('--rule', 'public-writable-field')
  Check 'D1 --rule public-writable-field still runs' (@($viaRule | Where-Object { $_ -match 'public-writable-field' }).Count -ge 1)
  $l = Lint 'ULfp.pas' @('--rule', 'local-field-prefix')
  Write-Host ($l -join "`n")
  Check 'D2 hand-written local FText: TField fires local-field-prefix' (@($l | Where-Object { $_ -match 'FText' }).Count -eq 1)
  Check 'D2 control: IDE published field qryItemsNAME draws nothing' (@($l | Where-Object { $_ -match 'qryItemsNAME' }).Count -eq 0)
} finally { if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) } }
if ($script:Failed) { Write-Host 'RESULT: FAIL'; exit 1 } else { Write-Host 'RESULT: PASS'; exit 0 }
