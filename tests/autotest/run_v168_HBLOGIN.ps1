<#
  run_v168_HBLOGIN.ps1 -- 1.68 lane HB-LOGIN (competitor row G-67, 1.52 question HBEVORD-Q1): a modal login
  form shown before Application.Run.

  Two parts, both over the CLI (no harness build):
    L  `happens-before --preset before-login --a <event>`: B = app-modal:* = every place where the program-block
       prefix (the statements before Application.Run) can pump messages: ShowModal, ProcessMessages, a dialog,
       written in the block or inside a routine the block calls (call edges, any depth).
         L1 login-yes     LoadConfig; DoLogin (-> ShowLogin -> ShowModal); Run       YES
         L2 login-no      DoLogin; LoadConfig (twin of L1, swapped)                  MAY  a-in-other-routine; the why
                          says the order solve saw A after the pump. Not NO: the order solve does not carry a
                          B of a CALLEE back up to the program block, so b-first is proven only for L5c.
         L3 login-may     if .. then LoadConfig; DoLogin (twin of L1)                MAY  a-in-other-routine
         L4 login-inside  DoLogin calls LoadConfig, then ShowLogin                    YES  (never NO: the B site is
                          the ShowModal inside ShowLogin, not the program-block statement that calls DoLogin)
         L5 login-direct  LoadConfig; LoginForm.ShowModal written in the block        YES
         L5c login-direct-no  LoginForm.ShowModal; LoadConfig (twin of L5, swapped)    NO   b-first
         L6 no-login      no pump before Application.Run                              MAY  no-b-site
    H  the handler-order heuristic (ruling HB5) of check-init / happens-before: a pump inside a ROUTINE the
       prefix calls now switches the ordering off (it used to see only a pump written in the block).
         H1 handlers-login    CreateForm(TMainForm); DoLogin (pumps); GCfg:= 1; Run  check-init MAY-BE-UNSET,
                              unordered-root, why names ShowModal and the chain
         H2 handlers-nologin  the same, DoLogin pumps nothing (twin)                  check-init SET,
                              relied-on-handler-order (POSITIVE CONTROL: the heuristic still orders)
         H3 / H4              the same two through happens-before write: -> read:     MAY / YES

  POSITIVE CONTROL: every family is twins that differ by ONE construct and must give DIFFERENT verdicts, so an
  engine that answers one verdict for everything fails.

  -BaseExe <engine before the lane>: asserts THAT engine does not know --preset before-login and answers SET for
  H1 (the RED of the lane).

  Run from a NEUTRAL CWD (C:\TEMP), pwsh 7.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$BaseExe = '', [string]$WorkDir = '', [switch]$KeepScratch)

$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'run_v168_HBLOGIN: needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
if ($Exe -eq '') {
  $Exe = Join-Path $repo 'src\cli\Win64\Debug\drag-lint.exe'
  if (-not (Test-Path $Exe)) { $Exe = Join-Path $repo 'third_party\dll-win64\drag-lint.exe' }
}
if (-not (Test-Path $Exe)) { Write-Host "run_v168_HBLOGIN: no engine at $Exe" -ForegroundColor Red; exit 2 }
$fxSrc = Join-Path $repo 'tests\fixtures\v168-hblogin'
if ($WorkDir -eq '') { $WorkDir = Join-Path $env:TEMP ('dl-v168-hblogin-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)) }
New-Item -ItemType Directory -Force $WorkDir | Out-Null

$script:fail = 0
$script:pass = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:pass++; Write-Host "  PASS  $Name  $Detail" -ForegroundColor Green }
  else     { $script:fail++; Write-Host "  FAIL  $Name  $Detail" -ForegroundColor Red }
}

function Lane-Index([string]$Engine, [string]$Folder) {
  $tag = [IO.Path]::GetFileNameWithoutExtension([IO.Path]::GetFileName((Split-Path $Engine)))
  $fx = Join-Path $WorkDir "fx-$Folder-$tag"
  New-Item -ItemType Directory -Force $fx | Out-Null
  Copy-Item (Join-Path $fxSrc "$Folder\*") $fx -Force
  $db = Join-Path $WorkDir "hbl-$Folder-$tag.sqlite"
  $log = Join-Path $WorkDir "index-$Folder-$tag.log"
  & { $ErrorActionPreference = 'Continue'; & $Engine index $fx --db $db *> $log }
  if ($LASTEXITCODE -ne 0) { Check "I $Folder indexes" $false "rc=$LASTEXITCODE" }
  return @{ rc = $LASTEXITCODE; db = $db; fx = $fx }
}

# <verb> -> @{ rc; out (stdout lines); err (stderr text); j (parsed JSON or $null) }
function Lane-Run([string]$Engine, [string[]]$VerbArgs) {
  $errFile = Join-Path $WorkDir 'stderr.txt'
  $raw = & { $ErrorActionPreference = 'Continue'; & $Engine @VerbArgs 2>$errFile }
  $rc = $LASTEXITCODE
  $j = $null
  if ($raw) { try { $j = (($raw -join "`n") | ConvertFrom-Json | ForEach-Object { $_ }) } catch { $j = $null } }
  $err = if (Test-Path $errFile) { [IO.File]::ReadAllText($errFile) } else { '' }
  return [pscustomobject]@{ rc = $rc; out = @($raw); err = $err; j = $j }
}

function Check-Verdict([string]$Name, $Ans, [string]$Verdict, [string]$Reason = '') {
  $v = if ($Ans.j) { [string]$Ans.j.verdict } else { '(no JSON)' }
  $wantRc = if ($Verdict -eq 'YES') { 0 } else { 1 }
  $reasons = @(if ($Ans.j) { $Ans.j.reasons } else { @() })
  $ok = ($v -eq $Verdict) -and ($Ans.rc -eq $wantRc)
  if ($Reason -ne '') { $ok = $ok -and ($reasons -contains $Reason) }
  Check $Name $ok "verdict=$v rc=$($Ans.rc) reasons=[$($reasons -join ',')] methods=[$(@($Ans.j.methods) -join ',')] (want $Verdict $Reason) $($Ans.err.Trim())"
}

function Ask-Login([string]$Engine, [string]$Folder, [string]$A = 'call:uCfg.LoadConfig') {
  $ix = Lane-Index $Engine $Folder
  $ans = Lane-Run $Engine @('happens-before', '--preset', 'before-login', '--a', $A, '--db', $ix.db, '--json')
  return [pscustomobject]@{ ix = $ix; a = $ans }
}

function Ask-CheckInit([string]$Engine, [string]$Folder) {
  $ix = Lane-Index $Engine $Folder
  $ans = Lane-Run $Engine @('check-init', 'hlData.GCfg', '--db', $ix.db, '--json')
  return [pscustomobject]@{ ix = $ix; a = $ans }
}

function Use-Of($Ans) {
  if (-not $Ans.j) { return $null }
  return @($Ans.j.uses | Where-Object { $_.routine -eq 'hlMain.TMainForm.btnGoClick' })[0]
}

Write-Host "run_v168_HBLOGIN: engine $Exe"
Write-Host "run_v168_HBLOGIN: scratch $WorkDir"

# ---- RED of the lane, on request ------------------------------------------------------------
if ($BaseExe -ne '') {
  $b = Ask-Login $BaseExe 'login-yes'
  Check 'BASE L1 the engine before the lane does not know --preset before-login (exit 2)' ($b.a.rc -eq 2 -and $null -eq $b.a.j) "rc=$($b.a.rc) $($b.a.err.Trim())"
  $b = Ask-CheckInit $BaseExe 'handlers-login'
  $u = Use-Of $b.a
  Check 'BASE H1 the engine before the lane orders the handler across the login pump: SET' ($u -and $u.verdict -eq 'SET' -and @($u.reasons) -contains 'relied-on-handler-order') "use=$($u.verdict) [$(@($u.reasons) -join ',')]"
}

# ---- L: --preset before-login ---------------------------------------------------------------
$l1 = Ask-Login $Exe 'login-yes'
Check-Verdict 'L1 LoadConfig; DoLogin -> ShowLogin -> ShowModal' $l1.a 'YES'
$bs = @(if ($l1.a.j) { $l1.a.j.b.sites } else { @() })
Check 'L1b the answer names the preset, B = app-modal:* with ONE site: the ShowModal in uLogin.TLoginBox.ShowLogin' ($l1.a.j -and $l1.a.j.preset -eq 'before-login' -and $l1.a.j.b.event -eq 'app-modal:*' -and $bs.Count -eq 1 -and (Split-Path ([string]$bs[0].file) -Leaf) -eq 'uLogin.pas' -and [int]$bs[0].line -eq 25) "b=$($l1.a.j.b.event) sites=$(@($bs | ForEach-Object { (Split-Path ([string]$_.file) -Leaf) + ':' + $_.line }) -join ',')"
$l2 = Ask-Login $Exe 'login-no'
Check-Verdict 'L2 DoLogin; LoadConfig (twin of L1, swapped): not YES' $l2.a 'MAY' 'a-in-other-routine'
Check 'L2b the why says the order solve saw A only after the pump' ($l2.a.j -and @($l2.a.j.judged | Where-Object { $_.why -like '*program-order: a site of A runs only after this site*' }).Count -eq 1) "judged=$(@($l2.a.j.judged).Count)"
$l3 = Ask-Login $Exe 'login-may'
Check-Verdict 'L3 if .. then LoadConfig; DoLogin (twin of L1, conditional)' $l3.a 'MAY' 'a-in-other-routine'
$l4 = Ask-Login $Exe 'login-inside'
Check-Verdict 'L4 DoLogin calls LoadConfig before ShowLogin' $l4.a 'YES'
$l5 = Ask-Login $Exe 'login-direct'
Check-Verdict 'L5 LoadConfig; LoginForm.ShowModal in the program block' $l5.a 'YES'
$bs = @(if ($l5.a.j) { $l5.a.j.b.sites } else { @() })
Check 'L5b the B site is the ShowModal line of the program block' ($bs.Count -eq 1 -and (Split-Path ([string]$bs[0].file) -Leaf) -eq 'LoginDirect.dpr' -and [int]$bs[0].line -eq 16) "sites=$(@($bs | ForEach-Object { (Split-Path ([string]$_.file) -Leaf) + ':' + $_.line }) -join ',')"
$l5c = Ask-Login $Exe 'login-direct-no'
Check-Verdict 'L5c LoginForm.ShowModal; LoadConfig (twin of L5, swapped)' $l5c.a 'NO' 'b-first'
$l6 = Ask-Login $Exe 'no-login'
Check-Verdict 'L6 no modal login before Application.Run: nothing to judge' $l6.a 'MAY' 'no-b-site'
$x = Lane-Run $Exe @('happens-before', '--preset', 'before-login', '--db', $l1.ix.db)
Check 'L7 before-login without --a -> exit 2' ($x.rc -eq 2 -and $x.err -match '--a') "rc=$($x.rc)"
$x = Lane-Run $Exe @('happens-before', '--preset', 'before-login', '--a', 'call:uCfg.LoadConfig', '--b', 'extcall:Random', '--db', $l1.ix.db)
Check 'L8 before-login with --b -> exit 2' ($x.rc -eq 2) "rc=$($x.rc)"
$a = Lane-Run $Exe @('happens-before', '--a', 'call:uCfg.LoadConfig', '--b', 'app-modal:LoginYes', '--db', $l1.ix.db, '--json')
Check-Verdict 'L9 the event app-modal:<program> by name' $a 'YES'
$x = Lane-Run $Exe @('happens-before', '--a', 'call:uCfg.LoadConfig', '--b', 'app-modal:NoSuchProgram', '--db', $l1.ix.db)
Check 'L10 app-modal: of a program the index does not hold -> exit 2' ($x.rc -eq 2 -and $x.err -match 'no program') "rc=$($x.rc)"
$a = Lane-Run $Exe @('happens-before', '--preset', 'before-app-run', '--a', 'call:uCfg.LoadConfig', '--db', $l2.ix.db, '--json')
Check-Verdict 'L11 control: before-app-run on login-no is still YES (the presets ask different questions)' $a 'YES'

# ---- H: the handler-order heuristic sees a pump inside a called routine ---------------------
$h1 = Ask-CheckInit $Exe 'handlers-login'
$u = Use-Of $h1.a
Check 'H1 check-init: btnGoClick can run inside the login pump: MAY-BE-UNSET unordered-root' ($u -and $u.verdict -eq 'MAY-BE-UNSET' -and @($u.reasons) -contains 'unordered-root') "use=$($u.verdict) [$(@($u.reasons) -join ',')] why=$($u.why)"
Check 'H1b the why names ShowModal and the routine chain from the program block' ($u -and $u.why -like '*ShowModal*hlLogin.ShowLogin*hlLogin.DoLogin*') "why=$($u.why)"
$h2 = Ask-CheckInit $Exe 'handlers-nologin'
$u = Use-Of $h2.a
Check 'H2 positive control: DoLogin pumps nothing: SET relied-on-handler-order' ($u -and $u.verdict -eq 'SET' -and @($u.reasons) -contains 'relied-on-handler-order') "use=$($u.verdict) [$(@($u.reasons) -join ',')]"
$a = Lane-Run $Exe @('happens-before', '--a', 'write:hlData.GCfg', '--b', 'read:hlData.GCfg', '--db', $h1.ix.db, '--json')
Check 'H3 happens-before write: -> read: across the login pump is not YES' ($a.j -and $a.j.verdict -ne 'YES') "verdict=$($a.j.verdict)"
$a = Lane-Run $Exe @('happens-before', '--a', 'write:hlData.GCfg', '--b', 'read:hlData.GCfg', '--db', $h2.ix.db, '--json')
Check-Verdict 'H4 positive control: the same without a pump is YES' $a 'YES'

# ---- T: help --------------------------------------------------------------------------------
$h = Lane-Run $Exe @('happens-before', '--help')
$help = $h.out -join "`n"
Check 'T1 --help names the preset before-login and the event app-modal:' ($h.rc -eq 0 -and $help -match 'before-login' -and $help -match 'app-modal:') "rc=$($h.rc)"

if (-not $KeepScratch) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { } }
Write-Host ("run_v168_HBLOGIN: {0} passed, {1} failed" -f $script:pass, $script:fail) -ForegroundColor $(if ($script:fail -eq 0) { 'Green' } else { 'Red' })
exit $(if ($script:fail -eq 0) { 0 } else { 1 })
