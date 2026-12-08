<#
  run_v167_MARKER_FIX.ps1 -- lane MARKER-FIX (1.67): G1 + G3 of the 1.68 verify lane report.

  G1  review-marker-unused judged a `dl:ok unit-used-by-no-unit` on a dl:shared unit as stale even
      under --shared-db: unit-used-by-no-unit was not a closure-dependent marker rule, so the peer
      union was never consulted. Fixture: Shr.pas is shared by SecA and SecB; UB (SecB) uses it, UA
      (SecA) does not -> the finding is LIVE in A, so the marker is not stale.
  G3  `shared-unit --add-project A --add-project B` kept only B (last wins, silently).

  RED before the fix: R1, R2, G3a, G3b, G3c. Positive controls: R3 (marker really stale when no
  project reports the finding) and R5 (a header naming one project is not shared: the stale hint stays).
  Run from a neutral cwd, pwsh 7.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$Scratch = '')
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }
try {
$ErrorActionPreference = 'Stop'; $fail = $false
function Check($n,$ok,$detail=''){ Write-Host ("[{0}] {1}{2}" -f (@('FAIL','PASS')[[int][bool]$ok]),$n,$(if($detail){" -- $detail"}else{''})) -ForegroundColor (@('Red','Green')[[int][bool]$ok]); if(-not $ok){$script:fail=$true} }
$exePath = (Resolve-Path $Exe).Path
if (-not $Scratch) { $Scratch = "C:\TEMP\draglint_v167_markerfix_$PID" }
$scratch = $Scratch
if (Test-Path $scratch) { [IO.Directory]::Delete($scratch, $true) }
foreach ($d in 'shared','a','b') { New-Item -ItemType Directory -Path (Join-Path $scratch $d) | Out-Null }
function WriteAscii([string]$Path, [string]$Text) {
  $t = $Text -replace "`r`n","`n" -replace "`n","`r`n"
  [System.IO.File]::WriteAllText($Path, $t, (New-Object System.Text.ASCIIEncoding))
}
function Run([string[]]$ArgList) { & { $ErrorActionPreference = 'Continue'; & $exePath @ArgList 2>&1 | ForEach-Object { "$_" } } | Out-String }
function ShrText([string]$Header) { "unit Shr;$Header  // dl:ok unit-used-by-no-unit@b55b -- fixture`n`ninterface`n`nprocedure ShrProc;`n`nimplementation`n`nprocedure ShrProc;`nbegin`nend;`n`nend.`n" }
$hdr = ' // dl:shared FxA, FxB'
WriteAscii (Join-Path $scratch 'shared\Shr.pas') (ShrText $hdr)
WriteAscii (Join-Path $scratch 'a\UA.pas') "unit UA;`n`ninterface`n`nprocedure AProc;`n`nimplementation`n`nprocedure AProc;`nbegin`nend;`n`nend.`n"
WriteAscii (Join-Path $scratch 'b\UB.pas') "unit UB;`n`ninterface`n`nprocedure BProc;`n`nimplementation`n`nuses Shr;`n`nprocedure BProc;`nbegin`n  ShrProc;`nend;`n`nend.`n"
WriteAscii (Join-Path $scratch 'a\FxA.dpr') "program FxA;`n`nuses`n  UA in 'UA.pas',`n  Shr in '..\shared\Shr.pas';`n`nbegin`n  AProc;`nend.`n"
WriteAscii (Join-Path $scratch 'b\FxB.dpr') "program FxB;`n`nuses`n  UB in 'UB.pas',`n  Shr in '..\shared\Shr.pas';`n`nbegin`n  BProc;`nend.`n"
New-Item -ItemType Directory -Path (Join-Path $scratch 'out') | Out-Null
$dbA = Join-Path $scratch 'out\a.sqlite'; $dbB = Join-Path $scratch 'out\b.sqlite'
function Reindex { Run @('index','--project',(Join-Path $scratch 'a\FxA.dpr'),'--db',$dbA) | Out-Null; Run @('index','--project',(Join-Path $scratch 'b\FxB.dpr'),'--db',$dbB) | Out-Null }
function Hint([string]$Out) { $Out -match '(?im)Shr\.pas[:\w\/.]*:\d+:\d+[^\r\n]*review-marker-unused' }

Push-Location C:\TEMP
try {
  Reindex
  Check '0. sanity: both DBs exist' ((Test-Path $dbA) -and (Test-Path $dbB))
  $ctl = Run @('lint-all','--db',$dbA,'--rule','unit-used-by-no-unit')
  Check '0b. control: in A the marker is accounted locally (finding live there): no hint' (-not (Hint $ctl))

  $r1 = Run @('lint-all','--db',$dbB,'--shared-db',$dbA,'--rule','review-marker-unused,unit-used-by-no-unit')
  Check 'R1. --db B --shared-db A (narrowed): marker is NOT stale (live in A)' (-not (Hint $r1)) ($r1 -split "`n" | Select-String 'Shr|judged' | Select-Object -First 3)
  Check 'R1b. run says it judged the marker' ($r1 -match '(?im)--shared-db: [1-9]\d* marker\(s\) judged')
  $r2 = Run @('lint-all','--db',$dbB,'--shared-db',$dbA)
  Check 'R2. full run (no --rule): marker is NOT stale' (-not (Hint $r2))
  $r6 = Run @('lint-all','--db',$dbA,'--shared-db',$dbB,'--rule','review-marker-unused,unit-used-by-no-unit')
  Check 'R6. reverse direction (--db A --shared-db B): no stale hint' (-not (Hint $r6))
  $r4 = Run @('lint-all','--db',$dbB,'--rule','review-marker-unused,unit-used-by-no-unit')
  Check 'R4. no --shared-db: no stale hint (left unjudged, not called stale)' (-not (Hint $r4))

  # R5 header naming ONE project: no peer union (needs >= 2 listed names); the ordinary stale hint stands
  WriteAscii (Join-Path $scratch 'shared\Shr.pas') (ShrText ' // dl:shared FxB')
  Reindex
  $r5 = Run @('lint-all','--db',$dbB,'--shared-db',$dbA,'--rule','review-marker-unused,unit-used-by-no-unit')
  Check 'R5. header listing ONE project is not shared: peer not consulted, plain stale hint stays (refusal pinned)' (Hint $r5)

  # R3 positive control: the finding is gone in every project -> marker really is stale -> hint reported
  WriteAscii (Join-Path $scratch 'shared\Shr.pas') (ShrText $hdr)
  WriteAscii (Join-Path $scratch 'a\UA.pas') "unit UA;`n`ninterface`n`nprocedure AProc;`n`nimplementation`n`nuses Shr;`n`nprocedure AProc;`nbegin`n  ShrProc;`nend;`n`nend.`n"
  Reindex
  $r3 = Run @('lint-all','--db',$dbB,'--shared-db',$dbA,'--rule','review-marker-unused,unit-used-by-no-unit')
  Check 'R3. positive control: finding gone everywhere -> hint IS reported' (Hint $r3) ($r3 -split "`n" | Select-Object -First 4)

  # G3: --add-project repeatable
  $g = Join-Path $scratch 'shared\G3.pas'
  WriteAscii $g "unit G3;`n`ninterface`n`nimplementation`n`nend.`n"
  $j = Run @('shared-unit','--in',$g,'--add-project','P1','--add-project','P2','--json')
  $jo = $null; try { $jo = $j | ConvertFrom-Json | ForEach-Object { $_ } } catch {}
  Check 'G3a. dry run lists both projects' ($jo -and (@($jo.projects) -contains 'P1') -and (@($jo.projects) -contains 'P2')) $j.Trim()
  Check 'G3b. dry run wrote nothing' (-not ((Get-Content $g -Raw) -match 'dl:shared'))
  Run @('shared-unit','--in',$g,'--add-project','P1','--add-project','P2','--apply') | Out-Null
  Check 'G3c. --apply writes `dl:shared P1, P2`' ((Get-Content $g -Raw) -match 'dl:shared P1, P2')
  $again = Run @('shared-unit','--in',$g,'--add-project','P1','--add-project','P2','--apply','--json')
  $ao = $null; try { $ao = $again | ConvertFrom-Json | ForEach-Object { $_ } } catch {}
  Check 'G3d. repeat is a no-op (was_added false)' ($ao -and ($ao.was_added -eq $false))
  Run @('shared-unit','--in',$g,'--add-project','P3','--apply') | Out-Null
  Check 'G3e. single --add-project still works (appends P3)' ((Get-Content $g -Raw) -match 'dl:shared P1, P2, P3')
} finally { Pop-Location; if (-not $PSBoundParameters.ContainsKey('Scratch')) { [IO.Directory]::Delete($scratch, $true) } }
if($fail){ Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
} catch { Write-Host "ERROR: $_" -ForegroundColor Red; exit 2 }
