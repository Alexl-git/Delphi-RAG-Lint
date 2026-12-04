# v164 CLI-TAILS item 7: reconcile-project accepts a package (.dpk) -- it used to look for a sibling .dpr and die
# "Project file not found: X.dpr". The package's `contains` clause is the member list; --apply on a .dpk writes nothing.
#   K1 reconcile-project X.dpk --json exits 0 and prints a JSON object with "missing"        (RED before: FATAL, exit 2)
#   K2 a unit the package contains but its .dproj does not list is reported missing
#   K3 --apply on the .dpk leaves every file byte-identical
# Usage: run_reconcile_dpk.ps1 [-Exe <drag-lint.exe>]
param([string]$Exe = 'third_party\dll-win64\drag-lint.exe')
$ErrorActionPreference = 'Continue'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (-not [IO.Path]::IsPathRooted($Exe)) { $Exe = Join-Path $repo $Exe }
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "SKIP: exe not found: $Exe"; exit 77 }
$work = Join-Path $env:TEMP ('reconciledpk-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($work)
$script:fail = 0
function Check([bool]$Ok, [string]$What) { if ($Ok) { Write-Host "PASS $What" } else { $script:fail++; Write-Host "FAIL $What" } }
function W([string]$n, [string]$b) { [IO.File]::WriteAllText((Join-Path $work $n), ($b -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII) }
try {
  W 'PkgA.pas' "unit PkgA;`ninterface`nimplementation`nend.`n"
  W 'PkgB.pas' "unit PkgB;`ninterface`nimplementation`nend.`n"
  W 'P.dpk' "package P;`nrequires`n  rtl;`ncontains`n  PkgA in 'PkgA.pas',`n  PkgB in 'PkgB.pas';`nend.`n"
  W 'P.dproj' "<Project xmlns=`"http://schemas.microsoft.com/developer/msbuild/2003`"><ItemGroup><DCCReference Include=`"PkgA.pas`"/></ItemGroup></Project>`n"
  $before = (Get-ChildItem $work -File | Sort-Object Name | ForEach-Object { (Get-FileHash $_.FullName).Hash }) -join ','
  $out = (& { $ErrorActionPreference = 'Continue'; & $Exe reconcile-project (Join-Path $work 'P.dpk') --json 2>$null }) -join "`n"
  $rc = $LASTEXITCODE
  $doc = $null; try { $doc = $out.Substring($out.IndexOf('{')) | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  Check (($rc -eq 0) -and ($null -ne $doc) -and ($null -ne $doc.PSObject.Properties['missing'])) "K1 .dpk accepted, JSON with 'missing' (exit $rc)"
  Check (($null -ne $doc) -and (@($doc.missing | Where-Object { ($_ | ConvertTo-Json -Compress) -match 'PkgB' }).Count -ge 1)) 'K2 PkgB (in contains, not in the .dproj) is missing'
  & { $ErrorActionPreference = 'Continue'; & $Exe reconcile-project (Join-Path $work 'P.dpk') --apply *> $null }
  $after = (Get-ChildItem $work -File | Sort-Object Name | ForEach-Object { (Get-FileHash $_.FullName).Hash }) -join ','
  Check ($before -ceq $after) 'K3 --apply on a .dpk writes nothing'
} finally { try { [IO.Directory]::Delete($work, $true) } catch { } }
if ($script:fail -gt 0) { Write-Host "run_reconcile_dpk: FAIL ($script:fail)"; exit 1 }
Write-Host 'run_reconcile_dpk: PASS'; exit 0
