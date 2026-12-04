<#
  run_usages_access_tag.ps1 -- v164 CLI-TAILS item 1: `usages` marks a readwrite / var site (Inc(C.F), C.Bump(C.F) -- dotted: a bare name has no refs.access_mode) with its
  access mode, in the JSON row ("access") and in the text row ("[readwrite]" / "[var]"), as find-callers does since 1.63;
  a plain read / write carries NO tag (positive control: the document is otherwise unchanged).
  Usage: pwsh -File tests\autotest\run_usages_access_tag.ps1 [-Exe <drag-lint.exe>]
#>
param([string]$Exe = '')
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
$ErrorActionPreference = 'Continue'
$script:fail = $false
function Check([string]$n, [bool]$ok, [string]$d = '') {
  Write-Host ("  [{0}] {1} {2}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $n, $(if ($ok) { '' } else { $d })) -ForegroundColor $(if ($ok) { 'Green' } else { 'Red' })
  if (-not $ok) { $script:fail = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: engine not found: $Exe" -ForegroundColor Red; exit 2 }
$exePath = (Resolve-Path $Exe).Path
$scratch = Join-Path C:\TEMP ("draglint_usages_access_tag-{0}" -f $PID)
if (Test-Path $scratch) { [IO.Directory]::Delete($scratch, $true) }
New-Item -ItemType Directory $scratch | Out-Null
try {
  $src = "unit uCnt;`r`ninterface`r`ntype`r`n  TCnt = class`r`n  public`r`n    FCount: Integer;`r`n    procedure Bump(var AValue: Integer);`r`n  end;`r`nprocedure Run(C: TCnt);`r`nimplementation`r`nprocedure TCnt.Bump(var AValue: Integer);`r`nbegin`r`n  AValue := AValue + 1;`r`nend;`r`nprocedure Run(C: TCnt);`r`nvar`r`n  N: Integer;`r`nbegin`r`n  C.FCount := 0;`r`n  Inc(C.FCount);`r`n  C.Bump(C.FCount);`r`n  N := C.FCount;`r`n  C.Bump(N);`r`nend;`r`nend.`r`n"
  [IO.File]::WriteAllText((Join-Path $scratch 'uCnt.pas'), $src, [Text.Encoding]::ASCII)
  $db = Join-Path $scratch 'p.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $exePath index $scratch --db $db *> (Join-Path $scratch 'index.log') }
  if ($LASTEXITCODE -ne 0) { Write-Host "FATAL: index exit $LASTEXITCODE" -ForegroundColor Red; exit 2 }
  $raw = (& { $ErrorActionPreference = 'Continue'; & $exePath usages --name TCnt.FCount --db $db --format json 2>$null }) -join "`n"
  $u = $raw.Substring($raw.IndexOf('{')) | ConvertFrom-Json | ForEach-Object { $_ }
  $rows = @(@($u.reads) + @($u.writes) + @($u.calls)) | Where-Object { $_ }
  $tagged = @($rows | Where-Object { $_.PSObject.Properties['access'] })
  $modes = @($tagged | ForEach-Object { $_.access } | Sort-Object -Unique)
  Check '1 control: the document carries rows for FCount' ($rows.Count -ge 3) ($raw.Substring(0, [Math]::Min(600, $raw.Length)))
  Check '2 an Inc / var-argument site carries "access" (readwrite or var)' (($modes -contains 'readwrite') -or ($modes -contains 'var')) "modes=[$($modes -join ',')]"
  Check '3 the plain write (C.FCount := 0) and the plain read carry NO access tag' ((@($rows).Count - $tagged.Count) -ge 2) "rows=$($rows.Count) tagged=$($tagged.Count)"
  $t = (& { $ErrorActionPreference = 'Continue'; & $exePath usages --name TCnt.FCount --db $db --width wide 2>$null }) -join "`n"
  Check '4 the text rows show [readwrite] or [var]' (($t -match '\[readwrite\]') -or ($t -match '\[var\]')) $t
} finally { try { [IO.Directory]::Delete($scratch, $true) } catch { } }
if ($script:fail) { Write-Host 'run_usages_access_tag: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'run_usages_access_tag: PASS' -ForegroundColor Green; exit 0
