<#
  run_v167_noisefix_project_rules.ps1 -- NOISEFIX-167: the false-positive classes the 1.67 noise
  audit (lanes\v167\NOISE-AUDIT\REPORT-FINAL.txt) found in the PROJECT-level rules, each with a
  positive control that the true case still fires. One scratch corpus, one scratch index, one
  lint-all; nothing outside the work folder is read or written.

    N1 unit-used-by-no-unit : a unit holding a DUnitX [TestFixture] class, listed only by the .dpr,
                              is used by the framework (RTTI discovery) -- silent. Control: a plain
                              unit the .dpr lists and nothing uses still fires.
    N2 high-response        : a [TestFixture] class over the RFC threshold is silent. Control: the
                              same class without the attribute fires.
    N3 god-class            : the designer-owned form (root class of the .dfm beside its unit) is
                              silent. Control: the same shape without a .dfm fires.
    N4 legacy generator     : a unit with a hash-less DB-RAD region start (the older generator)
                              drops god-class unit-wide. Control: N3's hand class fires.
    N5 duplicate-code cap   : a clone family whose hash buckets exceed the 400-window cap is
                              REPORTED (it used to be skipped with a stderr line only).
    N6 review-marker-unused : a dl:ok for a rule that is OFF in the run is not judged. Control: a
                              dl:ok for an ON rule with no finding on its line still fires.
    N7 review-marker-remeasured ships OFF (rules --json default_enabled = false).
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-noisefix167-$PID",
  [switch]$Keep
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d)
  if (-not $ok) { $script:Failed = $true }
}
function W([string]$Path, [string]$Text) {
  [IO.File]::WriteAllText($Path, ($Text -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII)
}

if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe"; exit 2 }
$Exe = (Resolve-Path $Exe).Path
try {
  if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
  $Dir = Join-Path $WorkDir 'src'
  [void][IO.Directory]::CreateDirectory($Dir)

  # ---- a class with 21 methods and 16 fields (god-class shape) ----
  function GodBody([string]$Cls, [string]$Ancestor) {
    $f = (1..16 | ForEach-Object { "    FField$($_): Integer;" }) -join "`r`n"
    $m = (1..21 | ForEach-Object { "    procedure Step$($_);" }) -join "`r`n"
    $i = (1..21 | ForEach-Object { "procedure $Cls.Step$($_);`r`nbegin`r`n  FField1:= FField1 + $($_);`r`nend;" }) -join "`r`n`r`n"
    return @{ Decl = "  $Cls = class($Ancestor)`r`n  private`r`n$f`r`n  public`r`n$m`r`n  end;"; Impl = $i }
  }
  # ---- a class with 55 methods each calling a distinct routine (RFC > 50) ----
  function RfcBody([string]$Cls, [string]$Attr) {
    $m = (1..55 | ForEach-Object { "    procedure Case$($_);" }) -join "`r`n"
    $i = (1..55 | ForEach-Object { "procedure $Cls.Case$($_);`r`nbegin`r`n  Helper$($_);`r`nend;" }) -join "`r`n`r`n"
    $h = (1..55 | ForEach-Object { "procedure Helper$($_);`r`nbegin`r`nend;" }) -join "`r`n"
    return @{ Decl = "  $Attr`r`n  $Cls = class`r`n  public`r`n$m`r`n  end;"; Impl = "$h`r`n`r`n$i" }
  }

  $fx = RfcBody 'TFixtureTests' '[TestFixture]'
  W "$Dir\UFix.pas" "unit UFix;`r`n`r`ninterface`r`n`r`ntype`r`n  TestFixtureAttribute = class(TCustomAttribute);`r`n$($fx.Decl)`r`n`r`nimplementation`r`n`r`n$($fx.Impl)`r`n`r`nend.`r`n"
  $pl = RfcBody 'TPlainBig' ''
  W "$Dir\UPlain.pas" "unit UPlain;`r`n`r`ninterface`r`n`r`ntype`r`n$($pl.Decl)`r`n`r`nimplementation`r`n`r`n$($pl.Impl)`r`n`r`nend.`r`n"

  $fm = GodBody 'TFormBig' 'TForm'
  W "$Dir\UForm.pas" "unit UForm;`r`n`r`ninterface`r`n`r`nuses Vcl.Forms;`r`n`r`ntype`r`n$($fm.Decl)`r`n`r`nimplementation`r`n`r`n{`$R *.dfm}`r`n`r`n$($fm.Impl)`r`n`r`nend.`r`n"
  W "$Dir\UForm.dfm" "object FormBig: TFormBig`r`nend`r`n"
  $hd = GodBody 'THandBig' 'TObject'
  W "$Dir\UHand.pas" "unit UHand;`r`n`r`ninterface`r`n`r`ntype`r`n$($hd.Decl)`r`n`r`nimplementation`r`n`r`n$($hd.Impl)`r`n`r`nend.`r`n"
  $lg = GodBody 'TLegacyObj' 'TObject'
  W "$Dir\ULegacy.pas" "unit ULegacy;`r`n`r`ninterface`r`n`r`n{`$REGION 'DB-RAD 1'}`r`n{`$ENDREGION 'DB-RAD 1'}`r`n`r`ntype`r`n$($lg.Decl)`r`n`r`nimplementation`r`n`r`n$($lg.Impl)`r`n`r`nend.`r`n"

  # ---- N5: one varied clone body, 210 copies per unit in two units (> 400 windows per bucket) ----
  $CloneBody = @(
    "  LTotal := LTotal + ComputeWeight(ASource.Alpha, ASource.Beta);"
    "  if LTotal > FUpperBound then LTotal := FUpperBound;"
    "  LScaled := Round(LTotal * FScaleFactor) + FOffsetBase;"
    "  if not TryResolveTarget(ASource.Handle, LTarget) then Exit(False);"
    "  LTarget.Rebind(LScaled, FUpperBound - LTotal);"
    "  FHistory.Add(TSample.Create(LTarget.Id, LScaled, Now));"
    "  while FHistory.Count > FRetentionLimit do FHistory.Delete(0);"
    "  LRatio := LScaled / (FUpperBound + FOffsetBase + 1);"
    "  if LRatio < FMinimumRatio then FlagUnderflow(ASource.Caption, LRatio);"
    "  LStatus := DescribeRatio(LRatio, FMinimumRatio, FUpperBound);"
  ) -join "`r`n"
  foreach ($u in 'UDupA', 'UDupB') {
    $bodies = (1..210 | ForEach-Object {
      "function $($u)_P$($_)(const ASource: TSourceRec): Boolean;`r`nvar`r`n  LTotal, LScaled: Integer;`r`n  LRatio: Double;`r`n  LTarget: TTarget;`r`n  LStatus: string;`r`nbegin`r`n  Result := True;`r`n  LTotal := 0;`r`n$CloneBody`r`nend;"
    }) -join "`r`n`r`n"
    W "$Dir\$u.pas" "unit $u;`r`n`r`ninterface`r`n`r`nimplementation`r`n`r`nuses UTypes;`r`n`r`n$bodies`r`n`r`nend.`r`n"
  }
  W "$Dir\UTypes.pas" "unit UTypes;`r`n`r`ninterface`r`n`r`ntype`r`n  TTarget = class`r`n    Id: Integer;`r`n    procedure Rebind(A, B: Integer);`r`n  end;`r`n  TSourceRec = record`r`n    Alpha, Beta, Handle: Integer;`r`n    Caption: string;`r`n  end;`r`n`r`nimplementation`r`n`r`nprocedure TTarget.Rebind(A, B: Integer);`r`nbegin`r`n  Id:= A + B;`r`nend;`r`n`r`nend.`r`n"

  # ---- N6: markers ----
  W "$Dir\UMark.pas" @"
unit UMark;

interface

function Twice(A: Integer): Integer;

implementation

function Twice(A: Integer): Integer;
begin
  Result:= A + A; // dl:ok magic-literal@1a2b -- marker of a rule that is OFF in this run
  Result:= Result + 0; // dl:ok empty-procedure-body@3c4d -- marker of an ON rule, no finding here
end;

end.
"@

  W "$Dir\NoiseFix.dpr" "program NoiseFix;`r`n`r`nuses`r`n  UFix, UPlain, UForm, UHand, ULegacy, UDupA, UDupB, UTypes, UMark;`r`n`r`nbegin`r`nend.`r`n"
  W "$WorkDir\lint.json" "{}`r`n"

  $db = Join-Path $WorkDir 'nf.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $Dir --db $db 2>$null } | Out-Null
  $rep = Join-Path $WorkDir 'report.json'
  $errLog = Join-Path $WorkDir 'stderr.txt'
  & { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db --config "$WorkDir\lint.json" --format json --output $rep 2>$errLog } | Out-Null
  if (-not (Test-Path $rep)) { Write-Host "FATAL: no report"; exit 2 }
  $raw = Get-Content $rep -Raw | ConvertFrom-Json | ForEach-Object { $_ }
  $F = @($raw)   # lint-all --format json is a bare array (rule, file_path, start_line, ...)
  Write-Host ("lint-all: {0} finding(s)" -f $F.Count)
  function Has([string]$Rule, [string]$File, [int]$Line = 0) {
    @($F | Where-Object { $_.rule -eq $Rule -and (Split-Path $_.file_path -Leaf) -eq $File -and ($Line -eq 0 -or $_.start_line -eq $Line) }).Count -gt 0
  }

  Check 'N1 [TestFixture] unit listed only by the .dpr: no unit-used-by-no-unit' (-not (Has 'unit-used-by-no-unit' 'UFix.pas'))
  Check 'N1 control: plain unused unit fires unit-used-by-no-unit' (Has 'unit-used-by-no-unit' 'UPlain.pas')
  Check 'N2 [TestFixture] class: no high-response' (-not (Has 'high-response' 'UFix.pas'))
  Check 'N2 control: same class without the attribute fires high-response' (Has 'high-response' 'UPlain.pas')
  Check 'N3 designer form (root of UForm.dfm): no god-class' (-not (Has 'god-class' 'UForm.pas'))
  Check 'N3/N4 control: hand class of the same shape fires god-class' (Has 'god-class' 'UHand.pas')
  Check 'N4 older-generator unit (hash-less DB-RAD region): no god-class' (-not (Has 'god-class' 'ULegacy.pas'))
  $dup = @($F | Where-Object { $_.rule -eq 'duplicate-code' -and (Split-Path $_.file_path -Leaf) -like 'UDup*' }).Count
  Check 'N5 clone family above the bucket cap is reported' ($dup -gt 0) "($dup duplicate-code finding(s) in UDup*)"
  Check 'N5 no "skipped a ... hash bucket" stderr line' (-not ((Get-Content $errLog -Raw -EA SilentlyContinue) -match 'skipped a \d+-window hash bucket'))
  Check 'N6 dl:ok of an OFF rule (magic-literal) is not judged unused' (-not (Has 'review-marker-unused' 'UMark.pas' 11))
  Check 'N6 control: dl:ok of an ON rule with no finding fires review-marker-unused' (Has 'review-marker-unused' 'UMark.pas' 12)
  $rj = & { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | ConvertFrom-Json | ForEach-Object { $_ }
  $rm = @($rj.rules | Where-Object { $_.id -eq 'review-marker-remeasured' })
  Check 'N7 review-marker-remeasured ships OFF' (($rm.Count -eq 1) -and (-not $rm[0].default_enabled))
}
finally {
  if ((-not $Keep) -and (Test-Path $WorkDir)) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { Write-Host "note: could not delete $WorkDir" } }
}
if ($script:Failed) { Write-Host 'run_v167_noisefix_project_rules: FAIL'; exit 1 }
Write-Host 'run_v167_noisefix_project_rules: PASS'
exit 0
