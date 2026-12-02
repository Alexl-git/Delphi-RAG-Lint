<#
  run_v163_T6b_redcast_lib.ps1 -- 1.63 EXT-READERS T6 (b): redundant-cast proves a cast to a LIBRARY type whose operand
  is a LIBRARY member (`TStrings(Memo.Lines)`, `TComponent(Owner)`). The resolver binds such a member through
  refs.external_target and writes no ref_types row for it, so the planner never saw the site (no fix, no refusal).
  The reader now reads the member's declared type from the platform library index (property / field signature).
  X4 (CONTRACTS-163) stays dropped: no new fact; this is a reader of external_target + the library DB.
  Fixture tests\fixtures\v163\t6-redcast-lib: lib\LibT6.pas = the stand-in platform library, uT6Cast.pas = the project.
  PC 20 `TLibStrings(S)` (S: TLibStrings parameter) is a fix on every engine (the CASTLIB by-name path).
  D1 21 `TLibStrings(FMemo.Lines)` (Lines: TLibStrings, a library property) is a fix.        RED on 1.62: silent.
  D2 22 `TLibComp(Owner)` (Owner: TLibComp, an inherited library property) is a fix.        RED on 1.62: silent.
  N1 23 `TLibStringList(FMemo.Lines)` is a down-cast: no fix.
  N2 24 `TLibMemo(FMemo.Owner)` (Owner: TLibComp; the FIRST operand name is typed TLibMemo) is no fix.
  N3 25 `TLibStrings(FMemo)` (FMemo: TLibMemo) is no fix.
  L1 positive control: the same index planned with --library-db none fixes neither 21 nor 22 (the library decides).
  Usage: pwsh -File tests\autotest\run_v163_T6b_redcast_lib.ps1 [-Exe <drag-lint.exe>] [-KeepScratch]
#>
[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
$work = V163-NewWork 't6b'
function Plan-Fixes([string]$Db, [string]$Lib) {
  $o = & { $ErrorActionPreference = 'Continue'; & $Exe lint --fix --fix-rule redundant-cast --db $Db --library-db $Lib --format json 2>$null }
  try { $j = ($o -join "`n") | ConvertFrom-Json -NoEnumerate } catch { return $null }
  return ,@($j.fixes | ForEach-Object { [int]$_.line })
}
try {
  $fx  = Join-Path $repo 'tests\fixtures\v163\t6-redcast-lib'
  $lib = Join-Path $work 'lib.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index (Join-Path $fx 'lib') --db $lib --library-db none *> (Join-Path $work 'lib.log') }
  V163-Check 'I1 the stand-in library indexes' ($LASTEXITCODE -eq 0) "exit $LASTEXITCODE"
  $pdir = Join-Path $work 'p'
  [IO.Directory]::CreateDirectory($pdir) | Out-Null
  Copy-Item (Join-Path $fx 'uT6Cast.pas') $pdir
  $db = Join-Path $work 'p.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $pdir --db $db --library-db $lib *> (Join-Path $work 'p.log') }
  V163-Check 'I2 the project indexes' ($LASTEXITCODE -eq 0) "exit $LASTEXITCODE"
  $with = Plan-Fixes $db $lib
  $none = Plan-Fixes $db 'none'
  $wd = 'fixes=' + ($with -join ',')
  $nd = 'fixes=' + ($none -join ',')
  V163-Check 'PC 20 TLibStrings(S) is a fix' ($null -ne $with -and $with -contains 20) $wd
  V163-Check 'D1 21 TLibStrings(FMemo.Lines) is a fix' ($null -ne $with -and $with -contains 21) $wd
  V163-Check 'D2 22 TLibComp(Owner) is a fix' ($null -ne $with -and $with -contains 22) $wd
  V163-Check 'N1 23 TLibStringList(FMemo.Lines) (down-cast) is no fix' ($null -ne $with -and -not ($with -contains 23)) $wd
  V163-Check 'N2 24 TLibMemo(FMemo.Owner) is no fix' ($null -ne $with -and -not ($with -contains 24)) $wd
  V163-Check 'N3 25 TLibStrings(FMemo) is no fix' ($null -ne $with -and -not ($with -contains 25)) $wd
  V163-Check 'L1 control: --library-db none fixes neither 21 nor 22' ($null -ne $none -and -not ($none -contains 21) -and -not ($none -contains 22)) $nd
}
finally { }
V163-Finish 'run_v163_T6b_redcast_lib' $work -Keep:$KeepScratch