<#
  run_v163_X4_cast_lib.ps1 -- 1.63 EXT163-RES row X4 (G-79 E6 d: a cast ref to a LIBRARY type has no symbol and no
  library binding). CONDITIONAL row: a `cast-lib` ref_types fact ships only if the reader cannot prove the cast
  from the platform library DB (CONTRACTS-163 section 2 X4; rule R1: no fact without a reader that needs it).
  T0 on the 1.61 engine + CASTLIB (1.62): the redundant-cast reader proves `TLibList(L)` (L: TLibList, a class only
  the library declares) BY NAME -> GREEN at T0 -> X4 DROPPED, this runner pins the reader.
  Fixture tests\fixtures\v163\x4-cast-lib: lib\LibCls.pas = the stand-in platform library, uX4.pas = the project.
  D1 line 17 `TLibList(L).Clear` is a fix with the library.
  N1 lines 15 / 16 `TLibList(O)` (O: TObject) are no fix (a real down-cast).
  L1 positive control: the same project planned with --library-db none does NOT fix line 17 (the library decides).
#>
[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
$work = V163-NewWork 'x4'
function Plan-Fixes([string]$Db, [string]$Lib) {
  $o = & { $ErrorActionPreference = 'Continue'; & $Exe lint --fix --fix-rule redundant-cast --db $Db --library-db $Lib --format json 2>$null }
  try { $j = ($o -join "`n") | ConvertFrom-Json -NoEnumerate } catch { return $null }
  return ,@($j.fixes | ForEach-Object { [int]$_.line })
}
try {
  $fx  = Join-Path $repo 'tests\fixtures\v163\x4-cast-lib'
  $lib = Join-Path $work 'lib.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index (Join-Path $fx 'lib') --db $lib --library-db none *> (Join-Path $work 'lib.log') }
  V163-Check 'I1 the stand-in library indexes' ($LASTEXITCODE -eq 0) "exit $LASTEXITCODE"
  $pdir = Join-Path $work 'p'
  [IO.Directory]::CreateDirectory($pdir) | Out-Null
  Copy-Item (Join-Path $fx 'uX4.pas') $pdir
  $db = Join-Path $work 'p.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $pdir --db $db --library-db $lib *> (Join-Path $work 'p.log') }
  V163-Check 'I2 the project indexes' ($LASTEXITCODE -eq 0) "exit $LASTEXITCODE"
  $with = Plan-Fixes $db $lib
  $none = Plan-Fixes $db 'none'
  V163-Check 'D1 17 TLibList(L) is a fix with the library' ($null -ne $with -and $with -contains 17) ("fixes=" + ($with -join ','))
  V163-Check 'N1 15/16 TLibList(O) (O: TObject) are no fix' ($null -ne $with -and -not ($with -contains 15) -and -not ($with -contains 16)) ("fixes=" + ($with -join ','))
  V163-Check 'L1 control: --library-db none does not fix 17' ($null -ne $none -and -not ($none -contains 17)) ("fixes=" + ($none -join ','))
}
finally { }
V163-Finish 'run_v163_X4_cast_lib' $work -Keep:$KeepScratch