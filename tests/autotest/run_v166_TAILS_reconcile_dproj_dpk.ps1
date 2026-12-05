<#
  run_v166_TAILS_reconcile_dproj_dpk.ps1 -- 1.66 TAILS166 (docs\INBOX-reconcile-project-no-dpk.md).
  `reconcile-project X.dproj` whose <MainSource> is a package (X.dpk) died "Project file not found: X.dpr" (exit 3):
  the v164 fix (run_reconcile_dpk.ps1) accepts the .dpk itself, but a .dproj still mapped to the sibling .dpr.
  Main source now follows TClosureResolver (B12): <MainSource> when it exists, else sibling .dpr, else sibling .dpk.
    D1 reconcile-project P.dproj (MainSource P.dpk) --json exits 0 and reports PkgB (in contains, not in the .dproj) missing
    D2 --apply on that .dproj writes nothing (a package has `contains`, not uses): every file byte-identical
    D3 <MainSource> wins over a stale sibling .dpr of the same base name
    D4 control: a program .dproj with only a sibling .dpr still reconciles
  pwsh 7, neutral CWD.
#>
param([string]$Exe = '')
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }
if (-not (Test-Path $Exe)) { Write-Host "FAIL: engine not found: $Exe (pass -Exe)" -ForegroundColor Red; exit 1 }
$ErrorActionPreference = 'Stop'
$fails = 0; $passes = 0
function Check($n, $ok) {
  if ($ok) { $script:passes++ } else { $script:fails++ }
  Write-Host ("  [{0}] {1}" -f $(if ($ok) {'PASS'} else {'FAIL'}), $n) -ForegroundColor $(if ($ok) {'Green'} else {'Red'})
}
$w = "$env:TEMP\draglint_recon_dpk_$PID"
function W($d, $n, $t) { [IO.Directory]::CreateDirectory($d) | Out-Null; [IO.File]::WriteAllText("$d\$n", ($t -replace "`r?`n","`r`n"), [Text.Encoding]::ASCII) }
function Run([string[]]$a) { $o = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } }; [pscustomobject]@{ Rc = $LASTEXITCODE; Text = ($o -join "`n") } }
function JsonOf($t) { $i = $t.IndexOf('{'); if ($i -lt 0) { return $null }; try { $t.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ } } catch { $null } }
function Hashes($d) { Get-ChildItem $d -File | Sort-Object Name | ForEach-Object { $_.Name + '=' + (Get-FileHash $_.FullName -Algorithm SHA256).Hash } }
$dproj = { param($main, $refs) "<Project xmlns=`"http://schemas.microsoft.com/developer/msbuild/2003`"><PropertyGroup><MainSource>$main</MainSource></PropertyGroup><ItemGroup><DelphiCompile Include=`"`$(MainSource)`"><MainSource>MainSource</MainSource></DelphiCompile>$refs</ItemGroup></Project>`n" }
Push-Location C:\TEMP
try {
  # D1/D2: package project
  $a = "$w\pkg"
  W $a 'P.dpk' "package P;`nrequires`n  rtl;`ncontains`n  PkgA in 'PkgA.pas',`n  PkgB in 'PkgB.pas';`nend.`n"
  W $a 'P.dproj' (& $dproj 'P.dpk' '<DCCReference Include="PkgA.pas"/>')
  W $a 'PkgA.pas' "unit PkgA;`ninterface`nimplementation`nend.`n"
  W $a 'PkgB.pas' "unit PkgB;`ninterface`nimplementation`nend.`n"
  $r = Run @('reconcile-project', "$a\P.dproj", '--json'); $doc = JsonOf $r.Text
  Check "D1 package .dproj reconciles (exit $($r.Rc), no 'not found')" (($r.Rc -eq 0) -and ($r.Text -notmatch 'not found') -and ($null -ne $doc))
  Check 'D1 PkgB (in contains, not in the .dproj) is missing' (($null -ne $doc) -and (@($doc.missing | Where-Object { $_.unit -eq 'PkgB' }).Count -eq 1))
  $before = Hashes $a
  $r = Run @('reconcile-project', "$a\P.dproj", '--apply')
  Check "D2 --apply on the package .dproj exits 0 (exit $($r.Rc))" ($r.Rc -eq 0)
  Check 'D2 --apply wrote nothing (all files byte-identical)' ((@(Compare-Object $before (Hashes $a)).Count -eq 0) -and -not (Test-Path "$a\P.dpr"))

  # D3: <MainSource> names App.dpr; a stale sibling Q.dpr of the .dproj's own base name must not be read
  $b = "$w\main"
  W $b 'App.dpr' "program App;`nuses`n  uReal in 'uReal.pas';`nbegin`nend.`n"
  W $b 'Q.dpr' "program Q;`nuses`n  uStaleOnly in 'uStaleOnly.pas';`nbegin`nend.`n"
  W $b 'Q.dproj' (& $dproj 'App.dpr' '')
  W $b 'uReal.pas' "unit uReal;`ninterface`nuses uRealDep;`nimplementation`nend.`n"; W $b 'uRealDep.pas' "unit uRealDep;`ninterface`nimplementation`nend.`n"
  W $b 'uStaleOnly.pas' "unit uStaleOnly;`ninterface`nuses uStaleDep;`nimplementation`nend.`n"; W $b 'uStaleDep.pas' "unit uStaleDep;`ninterface`nimplementation`nend.`n"
  $r = Run @('reconcile-project', "$b\Q.dproj", '--json'); $doc = JsonOf $r.Text
  $miss = @($doc.missing | ForEach-Object unit)
  Check "D3 <MainSource> App.dpr wins over sibling Q.dpr (missing: $($miss -join ','))" (($r.Rc -eq 0) -and ($miss -contains 'uRealDep') -and ($miss -notcontains 'uStaleDep'))

  # D4: control -- plain program project, sibling .dpr, no MainSource element
  $c = "$w\plain"
  W $c 'App.dpr' "program App;`nuses`n  uMain in 'uMain.pas';`nbegin`nend.`n"
  W $c 'App.dproj' "<Project xmlns=`"http://schemas.microsoft.com/developer/msbuild/2003`"><ItemGroup></ItemGroup></Project>`n"
  W $c 'uMain.pas' "unit uMain;`ninterface`nuses uDep;`nimplementation`nend.`n"; W $c 'uDep.pas' "unit uDep;`ninterface`nimplementation`nend.`n"
  $r = Run @('reconcile-project', "$c\App.dproj", '--json'); $doc = JsonOf $r.Text
  Check 'D4 control: program .dproj with only a sibling .dpr reports uDep (used by uMain, unlisted) missing' (($r.Rc -eq 0) -and (@($doc.missing | Where-Object { $_.unit -eq 'uDep' }).Count -eq 1))
} finally { Pop-Location; if (Test-Path $w) { [IO.Directory]::Delete($w, $true) } }
Write-Host ("v166 TAILS reconcile dproj->dpk: {0} pass, {1} fail" -f $passes, $fails)
if ($fails) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
