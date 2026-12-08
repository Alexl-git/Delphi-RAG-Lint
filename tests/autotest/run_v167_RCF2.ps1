<#
  run_v167_RCF2.ps1 -- lane RC-F2 (1.67, PLAN-RULES-167 P1.2): superfluous-semicolon, tab-character and
  trailing-whitespace, each with a coded fixer routed through the compile gate (GATE-A). tab-character is OFF by default;
  superfluous-semicolon and trailing-whitespace are ON by default since 1.67 (DEFAULTS167, $OnNow below).
  # positive-control: superfluous-semicolon
  # positive-control: tab-character
  # positive-control: trailing-whitespace

  Part R (rules, no compiler) on tests\lint\<rule>.pas + .config.json:
    R1 rules --json: the id is listed, default_enabled as $OnNow says (tab-character OFF; the other two ON), fixable,
       structure / hint (tab-character: param tab_width 8)
    R2 lint with the fixture config: the EXACT set of line:col findings (one per listed position, no other)
    R3 the same file with NO config: a rule that ships OFF (tab-character) -> 0 findings of the id (positive control);
       a rule ON by default (DEFAULTS167) -> exactly the R2 line:col set
    R4 tab-character: thresholds "tab-character.tab-width" = 4 -> the message names tab width 4
    R5 tab-character / trailing-whitespace: a sibling .dfm with TABs and trailing blanks -> no finding on the .dfm
  Part F (fixers) on tests\fixtures\v167\autofix\<rule>\{before,after,decline}.pas with the console project
  RcfTwoDemo.dpr/.dproj that compiles the unit (so the gate's build proof says "proved"); every case in a scratch copy
  deleted on every exit path:
    B  before.pas: the rule fires
    C  `lint --fix --fix-rule <rule> --apply` (gate on): exit 0, the proof line, the unit BYTE-IDENTICAL to after.pas,
       no `dlgp` proof line left
    D  reindex: the rule reports nothing on the fixed unit; a second --fix --apply changes no byte (idempotent)
    E  decline.pas: --fix --apply changes no byte and runs no gate (decided before the gate)
    F  the gate REFUSES the same fix of before.pas gated by a SIBLING copy's project -> exit 1, REFUSED (not-compiled)
  tab-character only: W  with tab width 4 (config) and --no-compile-gate the fix writes after-w4.pas (the fixer reads
  the width from the finding).
  Needs dcc for part F: part F SKIPs when rsvars.bat is missing.
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -Rsvars, -Only <rule id>, -RulesOnly.
#>
param(
  [string]$Exe    = '',
  [string]$Rsvars = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat',
  [string]$Only   = '',
  [switch]$RulesOnly
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Continue'
$script:Failed = $false
$script:Checks = 0
$script:Fails = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $script:Checks++
  if ($Ok) { Write-Host "  ok   $Name" } else { $script:Failed = $true; $script:Fails++; Write-Host "  FAIL $Name $Detail" -ForegroundColor Red }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe  = (Resolve-Path $Exe).Path
$Lint = (Resolve-Path "$PSScriptRoot\..\lint").Path
$Fx   = (Resolve-Path "$PSScriptRoot\..\fixtures\v167\autofix").Path
$Tmp  = Join-Path $env:TEMP ('v167rcf2_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
[IO.Directory]::CreateDirectory($Tmp) | Out-Null
$script:Seq = 0

# rule id -> the exact "line:col" findings of tests\lint\<rule>.pas
$Expected = [ordered]@{
  'superfluous-semicolon' = @('21:3', '22:7', '23:10', '25:3', '26:9', '33:5', '36:5', '38:10', '42:5', '43:9', '45:13',
                              '52:3', '54:21', '57:19', '68:3', '69:7')
  'tab-character'         = @('13:1', '14:10', '17:10', '18:10')
  'trailing-whitespace'   = @('13:10', '14:13', '19:10', '20:1')
}
$Rules = @($Expected.Keys)
# ON by default since 1.67 (DEFAULTS167); tab-character stays OFF
$OnNow = @('superfluous-semicolon', 'trailing-whitespace')
if ($Only) { $Rules = @($Rules | Where-Object { $_ -eq $Only }) }

function Invoke-Engine([string[]]$A) {
  $out = & { $ErrorActionPreference = 'Continue'; & $Exe @A 2>&1 | ForEach-Object { "$_" } } | Out-String
  return @{ Code = $LASTEXITCODE; Out = $out }
}
function Lint-Json([string]$File, [string]$Cfg, [string]$Rule) {
  $a = @('lint', $File, '--json')
  if ($Cfg) { $a += @('--config', $Cfg) }
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>$null } | Out-String
  $all = @()
  try { $all = @($raw | ConvertFrom-Json | ForEach-Object { $_ }) } catch { $all = @() }
  return @($all | Where-Object { $_.rule -eq $Rule })
}
function Put-Ascii([string]$Path, [string]$Text) { [IO.File]::WriteAllText($Path, $Text, [Text.Encoding]::ASCII) }

function New-Copy([string]$Rule, [string]$Variant) {
  $script:Seq++
  $d = Join-Path $Tmp ('c' + $script:Seq)
  [IO.Directory]::CreateDirectory($d) | Out-Null
  Copy-Item "$Fx\RcfTwoDemo.dpr", "$Fx\RcfTwoDemo.dproj" $d
  Copy-Item "$Fx\$Rule\$Variant.pas" (Join-Path $d 'RcfTwoUnit.pas')
  $c = @{ Dir = $d; Proj = (Join-Path $d 'RcfTwoDemo.dproj'); Unit = (Join-Path $d 'RcfTwoUnit.pas'); Db = (Join-Path $d 'p.sqlite') }
  Index-Copy $c
  return $c
}
function Index-Copy($C) {
  & { $ErrorActionPreference = 'Continue'; & $Exe index --project $C.Proj --db $C.Db --library-db none *> (Join-Path $C.Dir 'index.log') }
  if ($LASTEXITCODE -ne 0) { throw "index $($C.Dir) exit $LASTEXITCODE" }
}
function Found($C, [string]$Rule) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe lint --in $C.Unit --db $C.Db --enable $Rule --rule $Rule --json 2>$null } | Out-String
  return ([regex]::Matches($raw, '"rule"\s*:')).Count
}
function Fix($C, [string]$Rule, [string]$Proj, [string[]]$Extra = @()) {
  $a = @('lint', '--in', $C.Unit, '--db', $C.Db, '--enable', $Rule, '--fix', '--fix-rule', $Rule, '--apply', '--no-backup',
         '--rsvars', $Rsvars, '--project', $Proj) + $Extra
  return Invoke-Engine $a
}
function Hash($p) { return (Get-FileHash $p -Algorithm SHA1).Hash }
function NoMarker($C) {
  foreach ($f in Get-ChildItem $C.Dir -File -Include *.pas, *.dpr -Recurse) { if ([IO.File]::ReadAllText($f.FullName) -match 'dlgp-') { return $false } }
  return $true
}

try {
  $cat = $null
  try { $cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ } } catch { $cat = $null }
  foreach ($Rule in $Rules) {
    Write-Host "$Rule (rule)" -ForegroundColor Cyan
    $row = @(); if ($cat) { $row = @($cat.rules | Where-Object { $_.id -eq $Rule }) }
    $isOn = ($OnNow -contains $Rule)
    $rowOk = ($row.Count -eq 1) -and ([bool]$row[0].default_enabled -eq $isOn) -and ([bool]$row[0].fixable) -and
             ($row[0].category -eq 'structure') -and ($row[0].default_severity -eq 'hint')
    if ($rowOk -and ($Rule -eq 'tab-character')) {
      $prm = @($row[0].params | Where-Object { $_.name -eq 'tab_width' })
      $rowOk = ($prm.Count -eq 1) -and ("$($prm[0].default)" -eq '8')
    }
    Check "$Rule R1 rules --json: listed, default_enabled=$($isOn.ToString().ToLower()), fixable, structure/hint" $rowOk ($row | ConvertTo-Json -Compress -Depth 4)
    $file = Join-Path $Lint "$Rule.pas"
    $got = @(Lint-Json $file (Join-Path $Lint "$Rule.config.json") $Rule | ForEach-Object { "$($_.start_line):$($_.start_col)" })
    $want = @($Expected[$Rule])
    $diff = @(Compare-Object -ReferenceObject $want -DifferenceObject $got)
    Check "$Rule R2 exact findings ($($want.Count))" (($diff.Count -eq 0) -and ($got.Count -eq $want.Count)) ("got: " + ($got -join ' '))
    $off = @(Lint-Json $file '' $Rule)
    if ($isOn) {
      $gotOn = @($off | ForEach-Object { "$($_.start_line):$($_.start_col)" })
      $diffOn = @(Compare-Object -ReferenceObject $want -DifferenceObject $gotOn)
      Check "$Rule R3 no config (ON by default since 1.67): exactly the R2 findings" (($diffOn.Count -eq 0) -and ($gotOn.Count -eq $want.Count)) ("got: " + ($gotOn -join ' '))
    } else {
      Check "$Rule R3 positive control: rule OFF -> 0 findings" ($off.Count -eq 0) "findings=$($off.Count)"
    }
  }
  if ((-not $Only) -or ($Only -eq 'tab-character')) {
    $cfg4 = Join-Path $Tmp 'w4.config.json'
    Put-Ascii $cfg4 '{ "enabled": ["tab-character"], "thresholds": { "tab-character.tab-width": 4 } }'
    $w4 = @(Lint-Json (Join-Path $Lint 'tab-character.pas') $cfg4 'tab-character')
    Check "tab-character R4 tab width 4 named in the message" (($w4.Count -eq 4) -and (@($w4 | Where-Object { $_.message -match 'tab width 4\b' }).Count -eq 4)) (($w4 | ForEach-Object { $_.message }) -join ' | ')
  }
  if ((-not $Only) -or ($Only -ne 'superfluous-semicolon')) {
    $dd = Join-Path $Tmp 'dfm'
    [IO.Directory]::CreateDirectory($dd) | Out-Null
    Put-Ascii (Join-Path $dd 'FrmRcf.pas') ("unit FrmRcf;`r`n`r`ninterface`r`n`r`nimplementation`r`n`r`n{`$R *.dfm}`r`n`t`r`nend.`r`n")
    Put-Ascii (Join-Path $dd 'FrmRcf.dfm') ("object Form1: TForm1`r`n`tLeft = 0  `r`n  Top = 0`t`r`nend`r`n")
    $cfgT = Join-Path $Tmp 'tt.config.json'
    Put-Ascii $cfgT '{ "enabled": ["tab-character", "trailing-whitespace"] }'
    $raw = & { $ErrorActionPreference = 'Continue'; & $Exe lint (Join-Path $dd 'FrmRcf.pas') --config $cfgT --json 2>$null } | Out-String
    $tt = @(); try { $tt = @($raw | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { $_.rule -in 'tab-character', 'trailing-whitespace' }) } catch { $tt = @() }
    $onPas = @($tt | Where-Object { "$($_.file_path)" -match '\.pas$' }).Count
    $onDfm = @($tt | Where-Object { "$($_.file_path)" -match '\.dfm$' }).Count
    Check "R5 the .pas line with a TAB reports both rules (the run is live)" ($onPas -eq 2) "findings=$onPas"
    Check "R5 no tab-character / trailing-whitespace finding on the sibling .dfm" ($onDfm -eq 0) "findings=$onDfm"
  }

  if ($RulesOnly) { Write-Host 'part F skipped (-RulesOnly)' -ForegroundColor Yellow }
  elseif (-not (Test-Path $Rsvars)) { Write-Host "part F SKIP: no rsvars.bat ($Rsvars)" -ForegroundColor Yellow }
  else {
    foreach ($Rule in $Rules) {
      Write-Host "$Rule (fixer)" -ForegroundColor Cyan
      $After = "$Fx\$Rule\after.pas"
      $C = New-Copy $Rule 'before'
      $n = Found $C $Rule
      Check "$Rule B fires on before.pas" ($n -ge 1) "findings=$n"
      $r = Fix $C $Rule $C.Proj
      Check "$Rule C exit 0" ($r.Code -eq 0) "exit $($r.Code) $($r.Out)"
      Check "$Rule C proof line" ($r.Out -match 'compile gate: proof: build 2 compiled every rewritten source file \(1\)') $r.Out
      Check "$Rule C unit byte-identical to after.pas" ((Hash $C.Unit) -eq (Hash $After))
      Check "$Rule C no proof line left" (NoMarker $C)
      Index-Copy $C
      $n = Found $C $Rule
      Check "$Rule D rule silent on the fixed unit" ($n -eq 0) "findings=$n"
      $h1 = Hash $C.Unit
      $r2 = Fix $C $Rule $C.Proj
      Check "$Rule D second --fix: exit 0, no byte changed" (($r2.Code -eq 0) -and ((Hash $C.Unit) -eq $h1)) "exit $($r2.Code) $($r2.Out)"
      $D = New-Copy $Rule 'decline'
      $hD = Hash $D.Unit
      $nD = Found $D $Rule
      if ($Rule -eq 'tab-character') { Check "$Rule E decline.pas fires (the FIXER declines it)" ($nD -ge 1) "findings=$nD" }
      else { Check "$Rule E decline.pas: the rule's own exclusion keeps it silent" ($nD -eq 0) "findings=$nD" }
      $r = Fix $D $Rule $D.Proj
      Check "$Rule E decline.pas: no byte changed, no gate run" (((Hash $D.Unit) -eq $hD) -and ($r.Out -notmatch 'compile gate: build 1')) "exit $($r.Code) $($r.Out)"
      $A = New-Copy $Rule 'before'
      $B = New-Copy $Rule 'before'
      $hA = Hash $A.Unit
      $r = Fix $A $Rule $B.Proj
      Check "$Rule F gate refuses: exit 1, REFUSED (not-compiled)" (($r.Code -eq 1) -and ($r.Out -match 'REFUSED \(not-compiled\)')) "exit $($r.Code) $($r.Out)"
      Check "$Rule F unit byte-identical after the refusal" ((Hash $A.Unit) -eq $hA)
    }
    if ((-not $Only) -or ($Only -eq 'tab-character')) {
      $W = New-Copy 'tab-character' 'before'
      $r = Fix $W 'tab-character' $W.Proj @('--config', (Join-Path $Tmp 'w4.config.json'), '--no-compile-gate')
      Check "tab-character W tab width 4: the fix writes after-w4.pas" ((Hash $W.Unit) -eq (Hash "$Fx\tab-character\after-w4.pas")) "exit $($r.Code) $($r.Out)"
    }
  }
}
finally { try { [IO.Directory]::Delete($Tmp, $true) } catch { } }
if ($script:Failed) { Write-Host ("run_v167_RCF2: FAILED ({0} of {1} checks)" -f $script:Fails, $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("run_v167_RCF2: PASS ({0} checks)" -f $script:Checks)
exit 0
