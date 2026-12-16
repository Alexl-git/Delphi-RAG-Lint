<#
  run_v161_nits.ps1 -- v161 lane NITS: the 1.60 review nits that are not in a runner of their own.
    1 hardcoded-connection-string  doubled-quote password (Password=''hunter2'') fires; a lone '' then end of
                                   literal, a placeholder and a bare keyword stay quiet   (REV nit)
    2 duplicate-global-decl        a type that names only LIBRARY names (TColor, TStrings) is compared as
                                   identical, not "NOT compared"; nor is a project record with an equal body (1.69 EXT-FP)
                                   not proven                                             (REV nit, ProjectRules)
    3 legacy marker span           a legacy (1.51.0) hash recorded a little higher still verifies; one recorded
                                   far higher no longer does (false-legacy rate ~0.5 % -> 0.06 % at metric 311)
    4 viewhost stage runner        a run that dies after its work dir exists leaves no dl-viewstage-* behind
  Positive controls are inside each shape. -Exe is the engine under test (a private copy), -Rules the rules dir.
  -ViewhostScript lets shape 4 run against a pre-fix copy of the runner to show RED.
  Usage: pwsh -File run_v161_nits.ps1 -Exe <engine> [-Rules <dir>] [-ViewhostScript <path>]    Exit 0 = pass.
#>
[CmdletBinding()]
param(
  [string]$Exe = '',
  [string]$Rules = '',
  [string]$ViewhostScript = '',
  [string]$WorkDir = ''
)
$ErrorActionPreference = 'Stop'
if (-not $Rules) { $Rules = (Resolve-Path "$PSScriptRoot\..\..\rules").Path }
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
if (-not $ViewhostScript) { $ViewhostScript = "$PSScriptRoot\run_v160_viewhost_stage.ps1" }
$MadeWorkDir = -not $WorkDir
if ($MadeWorkDir) { $WorkDir = Join-Path ([IO.Path]::GetTempPath()) "drag-lint-v161-nits-$PID" }
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $s = if ($Ok) { 'PASS' } else { 'FAIL' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $Name, $(if ($Ok) { '' } else { $Detail })) -ForegroundColor $(if ($Ok) { 'Green' } else { 'Red' })
  if (-not $Ok) { $script:Failed = $true }
}
function Write-Ascii([string]$Path, [string]$Body) {
  [IO.File]::WriteAllText($Path, ($Body -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII)
}
function Get-Findings($Raw) {
  $txt = ($Raw | ForEach-Object { "$_" }) -join "`n"
  $b = $txt.IndexOf('[')
  if ($b -lt 0) { return ,@() }
  try { return ,@($txt.Substring($b) | ConvertFrom-Json | ForEach-Object { $_ }) } catch { return ,@() }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: engine not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
[void][IO.Directory]::CreateDirectory($WorkDir)
try {

# ---------------------------------------------------------------- 1 hardcoded-connection-string
Write-Host 'shape 1: hardcoded-connection-string (doubled-quote value)' -ForegroundColor Cyan
$f1 = Join-Path $WorkDir 'uConnQuote.pas'
Write-Ascii $f1 @'
unit uConnQuote;

interface

implementation

procedure Run(AParams: TStrings; const AUser: string);
begin
  AParams.Add('Password=''hunter2''');                  // TP
  AParams.Add('Pwd=''x''; Server=''prod01''');          // TP
  AParams.Add('Password=masterkey');                    // TP
  AParams.Add('Password=''' + AUser + '''');
  AParams.Add('Password=''%s''');
  AParams.Add('Password=''<pw>''');
  AParams.Add('Server=');
end;

end.
'@
$want = @(); $n = 0
foreach ($l in [IO.File]::ReadAllLines($f1)) { $n++; if ($l -match '//\s*TP\b') { $want += $n } }
$raw = & { $ErrorActionPreference = 'Continue'; & $Exe lint $f1 --json --quiet --rules-dir $Rules --rule hardcoded-connection-string 2>&1 | ForEach-Object { "$_" } }
$fnd1 = Get-Findings $raw
$got = @($fnd1 | Where-Object { $_.rule -eq 'hardcoded-connection-string' } | ForEach-Object { [int]$_.start_line } | Sort-Object -Unique)
Check 'hardcoded-connection-string fires exactly on the TP lines' (($got -join ',') -eq ($want -join ',')) "want [$($want -join ',')] got [$($got -join ',')]"

# ---------------------------------------------------------------- 2 duplicate-global-decl, library names
Write-Host 'shape 2: duplicate-global-decl (library names are not a reason for "not proven")' -ForegroundColor Cyan
$d2 = Join-Path $WorkDir 'c2'; [void][IO.Directory]::CreateDirectory($d2)
foreach ($u in @('uLibA', 'uLibB')) {
  Write-Ascii (Join-Path $d2 "$u.pas") (@'
unit UNITNAME;

interface

type
  TLibColors = array [1..3] of TColor;
  TLibNames = array [1..2] of TStrings;
  TProjRec = record
    A: Integer;
  end;
  TProjArr = array [1..2] of TProjRec;

implementation

end.
'@ -replace 'UNITNAME', $u)
}
$db2 = Join-Path $WorkDir 'c2.sqlite'
$cfgEmpty = Join-Path $WorkDir 'empty.json'
Write-Ascii $cfgEmpty '{ }'
& { $ErrorActionPreference = 'Continue'; & $Exe index $d2 --db $db2 --quiet 2>&1 | ForEach-Object { "$_" } } | Out-Null
Check 'shape 2 scratch index built' (Test-Path $db2)
$all2 = Get-Findings (& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db2 --config $cfgEmpty --json --quiet --rules-dir $Rules --library-db none 2>&1 | ForEach-Object { "$_" } })
function Dup-Msg([string]$Name) { return ((@($all2 | Where-Object { $_.rule -eq 'duplicate-global-decl' -and $_.message -match ('^' + [regex]::Escape($Name) + '\b') }) | ForEach-Object { $_.message }) -join ' | ') }
$m = Dup-Msg 'TLibColors'
Check 'TLibColors (array of the library type TColor) is reported and says identical' (($m -ne '') -and ($m -match 'identical,') -and ($m -notmatch 'NOT compared')) $m
$m = Dup-Msg 'TLibNames'
Check 'TLibNames (array of the library type TStrings) says identical' (($m -ne '') -and ($m -match 'identical,') -and ($m -notmatch 'NOT compared')) $m
$m = Dup-Msg 'TProjArr'
Check 'TProjArr (names the project record TProjRec, same body) says identical since 1.69 EXT-FP' (($m -match 'identical,') -and ($m -notmatch 'NOT compared')) $m

# ---------------------------------------------------------------- 3 legacy marker span
Write-Host 'shape 3: legacy marker span (recorded far higher is no longer "unchanged")' -ForegroundColor Cyan
$pas3 = Join-Path $WorkDir 'uSpan.pas'
$db3  = Join-Path $WorkDir 'span.sqlite'
$Header = 'procedure Many(' + ((1..40 | ForEach-Object { "A${_}: Integer" }) -join '; ') + ');'
function LegacyHash([string]$Hdr, [int]$Metric) {
  $norm = ($Hdr -replace '[ \t]', '').ToLower()
  $sha = [Security.Cryptography.SHA256]::Create()
  $h1 = ($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($norm)) | ForEach-Object { $_.ToString('x2') }) -join ''
  $h2 = ($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($h1.Substring(0, 4) + '|' + $Metric)) | ForEach-Object { $_.ToString('x2') }) -join ''
  $h2.Substring(0, 4)
}
function Probe3([string]$Marker) {
  $hdr = $Header
  if ($Marker -ne '') { $hdr += '  // dl:ok too-many-parameters@' + $Marker + ' -- probe' }
  Write-Ascii $pas3 ((@('unit uSpan;', 'interface', $Header, 'implementation', '', $hdr, 'begin', 'end;', 'end.')) -join "`r`n")
}
function Lint3 {
  $out = & { $ErrorActionPreference = 'Continue'; & $Exe lint $pas3 --db $db3 --rule too-many-parameters 2>$null } | Out-String
  [pscustomobject]@{ Finding = ($out -match '\[\w+\] too-many-parameters:'); Stale = ($out -match 'review-marker-stale') }
}
Probe3 ''
& { $ErrorActionPreference = 'Continue'; & $Exe index $WorkDir --db $db3 2>&1 | ForEach-Object { "$_" } } | Out-Null
$r = Lint3
Check '3.1 too-many-parameters fires on the unmarked 40-parameter probe (positive control)' $r.Finding
Probe3 (LegacyHash $Header 44)
$r = Lint3
Check '3.2 legacy @44, measures 40 (small recount drop): suppressed' ((-not $r.Finding) -and (-not $r.Stale)) "finding=$($r.Finding) stale=$($r.Stale)"
Probe3 (LegacyHash $Header 60)
$r = Lint3
Check '3.3 legacy @60, measures 40 (far higher): stale, finding stays' ($r.Stale -and $r.Finding) "finding=$($r.Finding) stale=$($r.Stale)"
# REVFIX-161 boundary controls: the span is max(8, metric div 8) above the measured value (MarkerHash.LegacyRecordedHigher).
# metric 40 -> span 8 (the floor): @48 is the last suppressed value, @49 the first stale one.
Probe3 (LegacyHash $Header 48)
$r = Lint3
Check '3.4 legacy @48 = 40 + 8 (span floor edge): suppressed' ((-not $r.Finding) -and (-not $r.Stale)) "finding=$($r.Finding) stale=$($r.Stale)"
Probe3 (LegacyHash $Header 49)
$r = Lint3
Check '3.5 legacy @49 = one past the floor span: stale' ($r.Stale -and $r.Finding) "finding=$($r.Finding) stale=$($r.Stale)"
# metric 96 -> span 96 div 8 = 12 (the proportional part): @108 suppressed, @109 stale.
$Header = 'procedure Many(' + ((1..96 | ForEach-Object { "A${_}: Integer" }) -join '; ') + ');'
Probe3 ''
& { $ErrorActionPreference = 'Continue'; & $Exe index $WorkDir --db $db3 2>&1 | ForEach-Object { "$_" } } | Out-Null
Probe3 (LegacyHash $Header 108)
$r = Lint3
Check '3.6 legacy @108 = 96 + 96 div 8 (proportional edge): suppressed' ((-not $r.Finding) -and (-not $r.Stale)) "finding=$($r.Finding) stale=$($r.Stale)"
Probe3 (LegacyHash $Header 109)
$r = Lint3
Check '3.7 legacy @109 = one past the proportional span: stale' ($r.Stale -and $r.Finding) "finding=$($r.Finding) stale=$($r.Stale)"
# ---------------------------------------------------------------- 4 viewhost stage runner leak
Write-Host 'shape 4: viewhost stage runner removes its work dir when it dies' -ForegroundColor Cyan
$tmp4 = Join-Path $WorkDir 'tmp4'; [void][IO.Directory]::CreateDirectory($tmp4)
$bareRepo = Join-Path $WorkDir 'bare-repo'; [void][IO.Directory]::CreateDirectory($bareRepo)   # no build\stage-engine.ps1: Copy-Item throws under Stop
$cmd = "`$ErrorActionPreference='Stop'; try { & '$ViewhostScript' -Repo '$bareRepo' } catch { }"
$saveTemp = $env:TEMP; $saveTmp = $env:TMP
try {
  $env:TEMP = $tmp4; $env:TMP = $tmp4
  & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -Command $cmd 2>&1 | ForEach-Object { "$_" } } | Out-Null
} finally { $env:TEMP = $saveTemp; $env:TMP = $saveTmp }
$left = @(Get-ChildItem -LiteralPath $tmp4 -Directory -Filter 'dl-viewstage-*' -ErrorAction SilentlyContinue)
Check 'no dl-viewstage-* work dir is left behind after the runner dies' ($left.Count -eq 0) ("left: " + (($left | ForEach-Object Name) -join ', '))

Write-Host ''
if ($script:Failed) { Write-Host 'v161 NITS: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'v161 NITS: PASS' -ForegroundColor Green
exit 0
} finally {
  if ($MadeWorkDir -and (Test-Path -LiteralPath $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
}
