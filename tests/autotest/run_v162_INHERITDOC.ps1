<#
  v162 INT 3b: doc-drift honours <inheritdoc/>.
    I1  a class method documented only with `/// <inheritdoc/>` gets no "has no <param> tag" and no
        "has no <returns> tag" (the tags come from the interface method it implements)
    I2  POSITIVE CONTROL: the same signature with a hand-written <summary> and no tags still fires both
  Run: pwsh -File tests\autotest\run_v162_INHERITDOC.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param([string]$Exe = '')
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Continue'
$script:Pass = 0
$script:Fail = 0
function Check($n, $ok, $d = '') {
  Write-Host ("[{0}] {1} {2}" -f (@('FAIL','PASS')[[int][bool]$ok]), $n, $(if ($ok) { '' } else { $d })) -ForegroundColor (@('Red','Green')[[int][bool]$ok])
  if ($ok) { $script:Pass++ } else { $script:Fail++ }
}
Write-Host '== v162 INHERITDOC ==' -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
. "$PSScriptRoot\lib\HermeticEngine.ps1"; $Exe = Get-HermeticEngine $Exe
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$work = Join-Path ([IO.Path]::GetTempPath()) ('dl-v162-inhdoc-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
try {
  $unit = @(
    'unit uInh;', '', 'interface', '', 'type',
    '  /// <summary>Reads things.</summary>',
    '  IReader = interface',
    '    /// <summary>Reads one value.</summary>',
    '    /// <param name="pKey">The key.</param>',
    '    /// <param name="pDefault">Returned when the key is missing.</param>',
    '    /// <returns>The value.</returns>',
    '    function ReadValue(const pKey: string; pDefault: Integer): Integer;',
    '  end;', '',
    '  /// <summary>The reader.</summary>',
    '  TReader = class(TInterfacedObject, IReader)',
    '  public',
    '    /// <inheritdoc/>',
    '    function ReadValue(const pKey: string; pDefault: Integer): Integer; { INH-CONTROL-1 }',
    '    /// <summary>Reads another value.</summary>',
    '    function ReadOther(const pKey: string; pDefault: Integer): Integer; { INH-TRIGGER-1 }',
    '  end;', '',
    'implementation', '',
    'function TReader.ReadValue(const pKey: string; pDefault: Integer): Integer;',
    'begin', '  Result:= Length(pKey) + pDefault;', 'end;', '',
    'function TReader.ReadOther(const pKey: string; pDefault: Integer): Integer;',
    'begin', '  Result:= Length(pKey) - pDefault;', 'end;', '',
    'end.')
  [IO.File]::WriteAllText((Join-Path $work 'uInh.pas'), ($unit -join "`r`n") + "`r`n", [Text.Encoding]::ASCII)
  [IO.File]::WriteAllText((Join-Path $work 'Inh.dpr'), "program Inh;`r`nuses`r`n  uInh in 'uInh.pas';`r`nbegin`r`nend.`r`n", [Text.Encoding]::ASCII)
  $db = Join-Path $work 'inh.sqlite'
  $null = & { $ErrorActionPreference = 'Continue'; & $Exe index --project (Join-Path $work 'Inh.dpr') --db $db 2>&1 | ForEach-Object { "$_" } }
  $raw = (& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db --project (Join-Path $work 'Inh.dpr') --json --rule doc-drift 2>$null }) -join "`n"
  $f = @()
  try { $f = @($raw | ConvertFrom-Json -ErrorAction Stop | ForEach-Object { $_ } | Where-Object { $_.rule -eq 'doc-drift' }) } catch { }
  # a doc-drift finding sits on the doc block's line, the line above the declaration
  $lineCtl = [array]::IndexOf($unit, '    /// <inheritdoc/>') + 1
  $lineTrg = [array]::IndexOf($unit, '    /// <summary>Reads another value.</summary>') + 1
  $atCtl = @($f | Where-Object { [int]$_.start_line -eq $lineCtl -or [int]$_.start_line -eq ($lineCtl + 1) })
  $atTrg = @($f | Where-Object { [int]$_.start_line -eq $lineTrg -or [int]$_.start_line -eq ($lineTrg + 1) })
  $all = ($f | ForEach-Object { "$($_.start_line): $($_.message)" }) -join ' | '
  Check 'I1 <inheritdoc/> method: no doc-drift finding' ($atCtl.Count -eq 0) $all
  Check 'I2 CONTROL: summary-only method still reports both params and the missing <returns>' (
    (@($atTrg | Where-Object { $_.message -match 'pKey' }).Count -ge 1) -and
    (@($atTrg | Where-Object { $_.message -match 'pDefault' }).Count -ge 1) -and
    (@($atTrg | Where-Object { $_.message -match 'no <returns> tag' }).Count -ge 1)) $all
} finally {
  try { [IO.Directory]::Delete($work, $true) } catch { }
}
Write-Host ("RESULT: pass={0} fail={1}" -f $script:Pass, $script:Fail)
if ($script:Fail -gt 0) { exit 1 }
exit 0
