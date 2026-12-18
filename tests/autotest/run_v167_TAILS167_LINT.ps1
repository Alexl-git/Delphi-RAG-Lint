<#
  run_v167_TAILS167_LINT.ps1 -- 1.67 lane TAILS167-LINT: four tails found by the 1.67 measurement lanes.

  T1 lint-all on a DB COPY (no --project, DB outside the project's _D-RAG, no manifest section) silently dropped the
     project-dependent rules (ifdef-undefined-symbol, platform-divergent-define, repo-* / schema-* / lookup-*):
     MEASURE-ON measured 228 findings that only appeared with --project. Now the project the index itself recorded
     (its one program / package file with project settings, whose .dproj exists) is used; when none resolves, a NOTE
     names every wanted project rule that did not run and the text summary counts them.
  T2 `lint-all --rule <list>` did not narrow execution when the list named review-marker-reason-unreviewed (a
     review-marker-* id switched narrowing off for the whole list): 139 OFF ids cost a full run. Only the marker rules
     computed FROM other findings (unused, stale, remeasured, placeholder-hash) still need every checker.
  T3 text-mode lint-all wrote lint-report-<date>.txt beside --project (else beside the DB) -- into the source tree.
     The default report now goes to <temp>\drag-lint\reports\<db base name>\; --output / --report still win.
  T4 repo seed-fb --ddl took a script whose statements end with a lone '^' line WITHOUT `SET TERM ^ ;` as ONE
     statement: the first domain swallowed the rest and corrupt facts were stored. Now refused (exit 1, file + line,
     nothing written). And a script that ends ordinary DDL with '^' under SET TERM is parsed (it was skipped whole).

  Every negative check has a positive control. Scratch only (-WorkDir); TEMP of every engine run points into it.
  Usage: pwsh -File tests/autotest/run_v167_TAILS167_LINT.ps1 [-Exe <drag-lint.exe>] [-Only T1,T2,T3,T4]
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$Only    = '',
  [string]$WorkDir = ''
)
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }
if (-not $WorkDir) { $WorkDir = Join-Path ([IO.Path]::GetTempPath()) "drag-lint-tails167-$PID" }
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$script:Passed = 0; $script:Failed = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:Passed++; Write-Host "  [PASS] $Name" -ForegroundColor Green }
  else     { $script:Failed++; Write-Host "  [FAIL] $Name  $Detail" -ForegroundColor Red }
}
function Want([string]$Row) { return ($Only -eq '') -or (($Only -split ',') -contains $Row) }
$Tmp = Join-Path $WorkDir 'tmp'

# One engine run, stdout and stderr apart, TEMP / TMP inside the scratch, optional extra environment.
function Invoke-Dl([string[]]$DlArgs, [string]$Cwd = $WorkDir, [hashtable]$Env = @{}) {
  $psi = New-Object Diagnostics.ProcessStartInfo
  $psi.FileName = $Exe
  foreach ($a in $DlArgs) { $psi.ArgumentList.Add($a) }
  $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
  $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
  $psi.WorkingDirectory = $Cwd
  $psi.Environment['TEMP'] = $Tmp; $psi.Environment['TMP'] = $Tmp
  foreach ($k in $Env.Keys) { $psi.Environment[$k] = $Env[$k] }
  $p = [Diagnostics.Process]::Start($psi)
  $o = $p.StandardOutput.ReadToEndAsync(); $e = $p.StandardError.ReadToEndAsync()
  if (-not $p.WaitForExit(600000)) { try { $p.Kill($true) } catch { } }
  $p.WaitForExit()
  return [pscustomobject]@{ Code = $p.ExitCode; Out = $o.Result; Err = $e.Result }
}
function Rules-Of([string]$Json) {
  try { return @(($Json | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_.rule }) } catch { return @('<no json>') }
}
function Parses([string]$Text) { try { $null = $Text | ConvertFrom-Json | ForEach-Object { $_ }; return $true } catch { return $false } }

# The schema lint fixture (tests\lint\schema) plus one unit line testing a define nobody sets; its repository is
# restored from repo.txt. $InDrag: the DB goes to the copy's own _D-RAG (convention) instead of a separate folder.
function New-Project([string]$Name, [bool]$WithRepo, [string]$DbDir = '') {
  $dir = Join-Path $WorkDir $Name
  Copy-Item -Recurse (Resolve-Path "$PSScriptRoot\..\lint\schema").Path $dir
  $lim = Join-Path $dir 'uLimits.pas'
  $txt = [IO.File]::ReadAllText($lim).Replace("implementation`r`n", "implementation`r`n`r`n{`$IFDEF TAILS167_NEVER_DEFINED}`r`nconst X = 1;`r`n{`$ENDIF}`r`n")
  [IO.File]::WriteAllText($lim, $txt, [Text.Encoding]::ASCII)
  if ($WithRepo) {
    $bk = Join-Path $WorkDir "$Name-repo.txt"
    Copy-Item (Join-Path $dir 'repo.txt') $bk
    $r = Invoke-Dl @('repo', 'restore', '--in', $bk, '--repo', (Join-Path $dir 'schema.dlrepo'))
    if ($r.Code -ne 0) { Write-Host "repo restore: $($r.Out) $($r.Err)" }
  } else {
    [IO.File]::Delete((Join-Path $dir '_D-RAG\drag-lint-project.json'))
  }
  if ($DbDir -eq '') { $DbDir = Join-Path $WorkDir "$Name-dbcopy" }
  New-Item -ItemType Directory -Force $DbDir | Out-Null
  $db = Join-Path $DbDir "$Name.sqlite"
  $proj = Join-Path $dir 'SchemaLintFixture.dproj'
  $ix = Invoke-Dl @('index', '--project', $proj, '--db', $db)
  return [pscustomobject]@{ Dir = $dir; Proj = $proj; Db = $db; Rc = $ix.Code }
}

try {
  if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
  New-Item -ItemType Directory -Force $Tmp | Out-Null

  if (Want 'T1') {
    Write-Host '-- T1 project-dependent rules on a DB copy'
    $cp = New-Project 'withrepo' $true
    Check 'T1.0 control: the fixture project indexes into a DB outside its folder' ($cp.Rc -eq 0)
    $ifd = 'ifdef-undefined-symbol'; $sml = 'schema-maxlen-drift'
    $a = Invoke-Dl @('lint-all', '--db', $cp.Db, '--project', $cp.Proj, '--rule', $ifd, '--json')
    Check 'T1.1 control: with --project, ifdef-undefined-symbol reports the undefined define' ((Rules-Of $a.Out) -contains $ifd) $a.Err
    $b = Invoke-Dl @('lint-all', '--db', $cp.Db, '--rule', $ifd, '--json')
    Check 'T1.2 without --project, the project the DB recorded is used: ifdef-undefined-symbol reports it' ((Rules-Of $b.Out) -contains $ifd) "rules=[$((Rules-Of $b.Out) -join ',')] err=[$($b.Err.Trim())]"
    $c = Invoke-Dl @('lint-all', '--db', $cp.Db, '--project', $cp.Proj, '--rule', $sml, '--json')
    Check 'T1.3 control: with --project, schema-maxlen-drift reads the repository and fires' ((Rules-Of $c.Out) -contains $sml) $c.Err
    $d = Invoke-Dl @('lint-all', '--db', $cp.Db, '--rule', $sml, '--json')
    $nC = @((Rules-Of $c.Out) | Where-Object { $_ -eq $sml }).Count; $nD = @((Rules-Of $d.Out) | Where-Object { $_ -eq $sml }).Count
    Check 'T1.4 without --project, schema-maxlen-drift finds the same repository through the recorded project' (($nD -gt 0) -and ($nD -eq $nC)) "with=$nC without=$nD err=[$($d.Err.Trim())]"

    # a DB that records no project at all: a directory index of the same units, without the program file
    $dirSrc = Join-Path $WorkDir 'dironly\src'; $dirDb = Join-Path $WorkDir 'dironly\dir.sqlite'
    New-Item -ItemType Directory -Force $dirSrc | Out-Null
    Get-ChildItem $cp.Dir -Filter '*.pas' | ForEach-Object { Copy-Item $_.FullName $dirSrc }
    $null = Invoke-Dl @('index', $dirSrc, '--db', $dirDb)
    $e = Invoke-Dl @('lint-all', '--db', $dirDb, '--rule', "$ifd,repo-visible-drift", '--json')
    Check 'T1.5 no project resolves (--json): stderr names both asked rules as not run' (($e.Err -match 'not run') -and ($e.Err -match [regex]::Escape($ifd)) -and ($e.Err -match 'repo-visible-drift')) "err=[$($e.Err.Trim())]"
    Check 'T1.5b control: stdout is still one JSON document' (Parses $e.Out)
    $f = Invoke-Dl @('lint-all', '--db', $dirDb, '--rule', "$ifd,repo-visible-drift")
    $sum = @($f.Out -split "`r?`n" | Where-Object { $_ -match '^lint-all: \d+ finding' }) -join ''
    Check 'T1.6 text mode: the summary line counts the 2 rules not run' ($sum -match '2 project rule\(s\) not run') "summary=[$sum]"
    $g = Invoke-Dl @('lint-all', '--db', $dirDb)
    Check 'T1.7 default run, no project: the note names the default-ON platform-divergent-define' (($g.Out + $g.Err) -match 'not run[^\r\n]*platform-divergent-define') (($g.Out + $g.Err) -split "`r?`n" | Where-Object { $_ -match 'not run' }) -join ' / '

    $dirDb2 = Join-Path $WorkDir 'dirproj\dir2.sqlite'
    New-Item -ItemType Directory -Force (Split-Path $dirDb2) | Out-Null
    $null = Invoke-Dl @('index', $cp.Dir, '--db', $dirDb2)
    $k = Invoke-Dl @('lint-all', '--db', $dirDb2, '--rule', $ifd, '--json')
    Check 'T1.10 a directory index holding exactly one program file (its .dproj beside it) resolves to that project' ((Rules-Of $k.Out) -contains $ifd) "rules=[$((Rules-Of $k.Out) -join ',')] err=[$($k.Err.Trim())]"

    $nr = New-Project 'norepo' $false
    $h = Invoke-Dl @('lint-all', '--db', $nr.Db, '--rule', 'repo-visible-drift', '--json')
    Check 'T1.8 project resolves but names no field repository: an asked repo rule is noted' (($h.Err -match 'not run') -and ($h.Err -match 'no field repository') -and ($h.Err -match 'repo-visible-drift')) "err=[$($h.Err.Trim())]"
    $i = Invoke-Dl @('lint-all', '--db', $nr.Db, '--json')
    Check 'T1.9 control (LINTJSON-STDERR): a default --json run on a resolvable project keeps stderr empty' ($i.Err.Trim().Length -eq 0) "err=[$($i.Err.Trim())]"
    Check 'T1.9b control: and its ifdef / schema rules are not claimed as not run' (-not (($i.Out + $i.Err) -match 'project rule\(s\) not run'))
  }

  if (Want 'T2') {
    Write-Host '-- T2 --rule narrows execution'
    $src = Join-Path $WorkDir 't2src'
    New-Item -ItemType Directory -Force $src | Out-Null
    $u = "unit T2Unit;`r`n`r`ninterface`r`n`r`nprocedure Noisy;`r`n`r`nimplementation`r`n`r`nprocedure Noisy; // dl:ok empty-procedure-body -- kept empty on purpose`r`nvar`r`n  Unused: Integer;`r`nbegin`r`nend;`r`n`r`nend.`r`n"
    [IO.File]::WriteAllText((Join-Path $src 'T2Unit.pas'), $u, [Text.Encoding]::ASCII)
    $t2db = Join-Path $WorkDir 't2db\t2.sqlite'
    New-Item -ItemType Directory -Force (Split-Path $t2db) | Out-Null
    $null = Invoke-Dl @('index', $src, '--db', $t2db)
    $prof = @{ DRAGLINT_PROFILE = '1' }
    $n = Invoke-Dl @('lint-all', '--db', $t2db, '--rule', 'unused-local,review-marker-reason-unreviewed', '--json') $WorkDir $prof
    $rs = Rules-Of $n.Out
    Check 'T2.1 a list with review-marker-reason-unreviewed narrows: no .scm rule is compiled' (-not ($n.Err -match 'rules compiled')) (($n.Err -split "`r?`n" | Where-Object { $_ -match 'rule-load' }) -join ' / ')
    Check 'T2.2 ... and the flow checker (not asked) does not run' (-not ($n.Err -match 'FlowChecker\.Check\s+\d')) (($n.Err -split "`r?`n" | Where-Object { $_ -match 'FlowChecker' }) -join ' / ')
    Check 'T2.3 control: the narrowed run still reports both asked rules' (($rs -contains 'unused-local') -and ($rs -contains 'review-marker-reason-unreviewed')) "rules=[$($rs -join ',')]"
    $m = Invoke-Dl @('lint-all', '--db', $t2db, '--rule', 'unused-local,review-marker-unused', '--json') $WorkDir $prof
    Check 'T2.4 control: a list with review-marker-unused still runs every checker (the .scm rules compile)' ($m.Err -match 'rules compiled') (($m.Err -split "`r?`n" | Where-Object { $_ -match 'rule-load' }) -join ' / ')
    Check 'T2.5 control: so the live empty-procedure-body marker is not reported unused' (-not ((Rules-Of $m.Out) -contains 'review-marker-unused')) "rules=[$((Rules-Of $m.Out) -join ',')]"
  }

  if (Want 'T3') {
    Write-Host '-- T3 the default report stays out of the source tree'
    $p3 = New-Project 'rep' $false (Join-Path $WorkDir 'rep\_D-RAG')
    $stamp = Get-Date -Format 'yyyyMMdd'; $name = "lint-report-$stamp.txt"
    $r1 = Invoke-Dl @('lint-all', '--db', $p3.Db, '--project', $p3.Proj)
    Check 'T3.1 with --project: no report in the project folder' (-not (Test-Path (Join-Path $p3.Dir $name))) $p3.Dir
    $r2 = Invoke-Dl @('lint-all', '--db', $p3.Db)
    Check 'T3.2 without --project: no report beside the DB (the project''s _D-RAG)' (-not (Test-Path (Join-Path (Split-Path $p3.Db) $name))) (Split-Path $p3.Db)
    $said = [regex]::Match($r2.Out, 'report: (.+?)\s*$', 'Multiline').Groups[1].Value
    $tmpFull = [IO.Path]::GetFullPath($Tmp)
    Check 'T3.3 the summary names the report, under the temp folder, and it exists' (($said -ne '') -and ([IO.Path]::GetFullPath($said).StartsWith($tmpFull, 'OrdinalIgnoreCase')) -and (Test-Path $said)) "said=[$said]"
    $left = @(Get-ChildItem -Recurse -Filter 'lint-report-*.txt' $p3.Dir -ErrorAction SilentlyContinue)
    Check 'T3.4 nothing named lint-report-* anywhere under the project copy' ($left.Count -eq 0) (($left | ForEach-Object FullName) -join ' ')
    $out = Join-Path $WorkDir 'explicit-report.txt'
    $null = Invoke-Dl @('lint-all', '--db', $p3.Db, '--project', $p3.Proj, '--output', $out)
    Check 'T3.5 control: --output still writes exactly there' (Test-Path $out) $out
  }

  if (Want 'T4') {
    Write-Host '-- T4 seed-fb --ddl and the statement terminator'
    $t4 = Join-Path $WorkDir 't4'
    New-Item -ItemType Directory -Force $t4 | Out-Null
    $nl = "`r`n"
    $caret = "-- statements end with a lone ^ line, no SET TERM$($nl)CREATE DOMAIN D_CODE AS VARCHAR(20) NOT NULL CHECK (VALUE <> '')$($nl)^$($nl)CREATE SEQUENCE G_ORD$($nl)^$($nl)CREATE TABLE CUSTOMER (ID INTEGER NOT NULL, CODE D_CODE, CONSTRAINT PK_CUSTOMER PRIMARY KEY (ID))$($nl)^$($nl)"
    $setterm = "SET TERM ^ ;$($nl)CREATE DOMAIN D_CODE AS VARCHAR(20) NOT NULL CHECK (VALUE <> '')^$($nl)CREATE SEQUENCE G_ORD^$($nl)CREATE TABLE CUSTOMER (ID INTEGER NOT NULL, CODE D_CODE, CONSTRAINT PK_CUSTOMER PRIMARY KEY (ID))^$($nl)CREATE TRIGGER T_BI FOR CUSTOMER BEFORE INSERT AS$($nl)BEGIN$($nl)  NEW.ID = NEXT VALUE FOR G_ORD;$($nl)END^$($nl)SET TERM ; ^$($nl)"
    $semi = "CREATE DOMAIN D_CODE AS VARCHAR(20) NOT NULL CHECK (VALUE <> '');$($nl)CREATE SEQUENCE G_ORD;$($nl)CREATE TABLE CUSTOMER (ID INTEGER NOT NULL, CODE D_CODE, CONSTRAINT PK_CUSTOMER PRIMARY KEY (ID));$($nl)"
    foreach ($kv in @(@('caret.sql', $caret), @('setterm.sql', $setterm), @('semi.sql', $semi))) { [IO.File]::WriteAllText((Join-Path $t4 $kv[0]), $kv[1], [Text.Encoding]::ASCII) }
    $repoA = Join-Path $t4 'a.dlrepo'
    $x = Invoke-Dl @('repo', 'seed-fb', '--repo', $repoA, '--ddl', (Join-Path $t4 'caret.sql'), '--apply')
    Check 'T4.1 a lone ^ line without SET TERM is refused: exit 1' ($x.Code -eq 1) "exit=$($x.Code) out=[$($x.Out.Trim())]"
    Check 'T4.2 ... the message names the file, the line and the terminator' (($x.Err -match 'caret\.sql\(3\)') -and ($x.Err -match "SET TERM")) "err=[$($x.Err.Trim())]"
    Check 'T4.3 ... and nothing was written (no repository file)' (-not (Test-Path $repoA))
    $y = Invoke-Dl @('repo', 'seed-fb', '--repo', (Join-Path $t4 'b.dlrepo'), '--ddl', (Join-Path $t4 'setterm.sql'), '--apply')
    Check 'T4.4 SET TERM ^ over the whole script: the ordinary DDL is read (domain, table, sequence applied)' (($y.Code -eq 0) -and ($y.Out -match 'D_CODE') -and ($y.Out -match 'CUSTOMER') -and ($y.Out -match 'G_ORD')) "exit=$($y.Code) out=[$($y.Out.Trim())] err=[$($y.Err.Trim())]"
    Check 'T4.5 ... the trigger body inside the block is still skipped, not listed as unknown' (-not (($y.Out + $y.Err) -match 'unknown statement')) "out=[$($y.Out.Trim())]"
    $z = Invoke-Dl @('repo', 'seed-fb', '--repo', (Join-Path $t4 'c.dlrepo'), '--ddl', (Join-Path $t4 'semi.sql'), '--apply')
    Check 'T4.6 control: the same DDL with ; is read' (($z.Code -eq 0) -and ($z.Out -match 'D_CODE') -and ($z.Out -match 'CUSTOMER')) "exit=$($z.Code) err=[$($z.Err.Trim())]"
    # the stored domain, read back from the repository's text backup: SET TERM script vs the ';' script
    function Domain-Text([string]$Repo) {
      $bk = "$Repo.txt"; $null = Invoke-Dl @('repo', 'backup', '--repo', $Repo, '--out', $bk)
      if (-not (Test-Path $bk)) { return '<no backup>' }
      $l = [IO.File]::ReadAllLines($bk); $i = [array]::IndexOf($l, '[DL_DOMAINS D_CODE]')
      if ($i -lt 0) { return '<no D_CODE>' }
      $j = $i + 1; while (($j -lt $l.Count) -and -not $l[$j].StartsWith('#end') -and -not $l[$j].StartsWith('[')) { $j++ }
      return ($l[$i..($j - 1)] -join "`n")
    }
    $dSemi = Domain-Text (Join-Path $t4 'c.dlrepo'); $dTerm = Domain-Text (Join-Path $t4 'b.dlrepo')
    Check 'T4.7 control: the ; script stores D_CODE with its CHECK text' ($dSemi -match "CHECK \(VALUE <> ''\)") $dSemi
    Check 'T4.8 the SET TERM script stores the very same D_CODE row' ($dTerm -ceq $dSemi) "semi=[$dSemi] term=[$dTerm]"
    $ex = [IO.File]::ReadAllText((Resolve-Path "$PSScriptRoot\run_regen_verify_exit_codes.ps1").Path)
    $m = [regex]::Match($ex, "fieldrepo\\regen\\verify\\([A-Za-z0-9_.-]+\.sql)")
    $fed = if ($m.Success) { Join-Path (Resolve-Path "$PSScriptRoot\..\fieldrepo\regen\verify").Path $m.Groups[1].Value } else { '' }
    $q = if ($fed -ne '') { Invoke-Dl @('repo', 'seed-fb', '--repo', (Join-Path $t4 'd.dlrepo'), '--ddl', $fed, '--apply') } else { $null }
    Check 'T4.9 the DDL run_regen_verify_exit_codes.ps1 feeds to seed-fb is accepted' (($null -ne $q) -and ($q.Code -eq 0)) "file=[$fed] exit=$(if ($q) { $q.Code }) err=[$(if ($q) { $q.Err.Trim() })]"
  }
}
finally {
  if (Test-Path $WorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { Write-Host "note: scratch kept: $WorkDir" } }
}
Write-Host ''
Write-Host "run_v167_TAILS167_LINT: $($script:Passed) passed, $($script:Failed) failed"
if ($script:Failed -gt 0) { exit 1 } else { exit 0 }
