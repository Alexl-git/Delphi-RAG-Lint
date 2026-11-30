<#
  run_v161_LINTSCOPE.ps1 -- lint scope traps (1.61 lane LINTSCOPE, PLAN-161 row 16).

  `lint <file>` and `lint-all` on the same index must agree, and a COPY of a project index must lint
  like the original.

    T1  a COPY of a project index (no _D-RAG parent) keeps the project's ownRoots / excludeRoots:
        the vendored folder and the out-of-root closure unit are not reported (they were: no anchor)
    T2  `lint <sibling-folder unit> --db <db>` takes the indexed project's drag-lint-lint.json, as
        lint-all does (ORM3 COMMON vs CLIENT: the file walk found nothing and used the defaults)
    T3  review-marker-unused: a dl:ok for a rule that no longer fires is reported by BOTH verbs
        (parity guard; not reproducible on 1.60 -- the 1.60 report compared two engines)
    T4  `lint <file> --enable is-never-true` reports what `--rule is-never-true` and
        `lint-all --enable` report (it printed nothing), and a marker for it is then judged

  Usage: pwsh -File tests\autotest\run_v161_LINTSCOPE.ps1 -Exe <drag-lint.exe>
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$WorkDir = "$env:TEMP\draglint-v161-lintscope-$PID")
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
. "$PSScriptRoot\lib\HermeticEngine.ps1"; $Exe = Get-HermeticEngine $Exe
$ErrorActionPreference = 'Continue'
$script:Fail = 0; $script:Pass = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:Pass++; Write-Host "  [PASS] $Name" -ForegroundColor Green }
  else     { $script:Fail++; Write-Host "  [FAIL] $Name -- $Detail" -ForegroundColor Red }
}
function Write-Ascii([string]$Path, [string]$Body) {
  New-Item -ItemType Directory -Path (Split-Path $Path) -Force | Out-Null
  [IO.File]::WriteAllText($Path, ($Body -replace "`r`n", "`n" -replace "`n", "`r`n"), [Text.Encoding]::ASCII)
}
function Invoke-Dl([string[]]$Arguments) {
  $o = "$WorkDir\o.txt"; $e = "$WorkDir\e.txt"
  $p = Start-Process -FilePath $Exe -ArgumentList $Arguments -NoNewWindow -Wait -PassThru -WorkingDirectory "$WorkDir\cwd" `
         -RedirectStandardOutput $o -RedirectStandardError $e; $null = $p.Handle
  [pscustomobject]@{ Exit = $p.ExitCode; Out = [IO.File]::ReadAllText($o); Err = [IO.File]::ReadAllText($e) }
}
# Findings of one rule, as "<file name>:<line>", sorted.
function Hits([string]$Text, [string]$Rule) {
  return , @(($Text -split "`r?`n") | Where-Object { $_ -match ":\d+:\d+\s+\[\w+\]\s+$([regex]::Escape($Rule)):" } |
    ForEach-Object { if ($_ -match '([^\\/]+\.(pas|dpr)):(\d+):') { '{0}:{1}' -f $Matches[1], $Matches[3] } } | Sort-Object)
}
function Copy-Db([string]$From, [string]$Name) {
  New-Item -ItemType Directory -Path "$WorkDir\copies\$Name" -Force | Out-Null
  [IO.File]::Copy($From, "$WorkDir\copies\$Name\$([IO.Path]::GetFileName($From))")
  return "$WorkDir\copies\$Name\$([IO.Path]::GetFileName($From))"
}
$swallow = "interface`nprocedure P;`nimplementation`nprocedure P;`nbegin`n  try`n  except`n  end;`nend;`nend.`n"
try {
  New-Item -ItemType Directory -Path "$WorkDir\cwd", "$WorkDir\copies" -Force | Out-Null

  # ---- T1: ownRoots / excludeRoots on a copy ----------------------------------------------------
  $t1 = "$WorkDir\t1"
  Write-Ascii "$t1\app\App.dpr" "program App;`nuses`n  M in 'M.pas',`n  V in 'vendor\V.pas',`n  L in '..\lib\L.pas';`nbegin`nend.`n"
  Write-Ascii "$t1\app\M.pas" ("unit M;`n" + $swallow)
  Write-Ascii "$t1\app\vendor\V.pas" ("unit V;`n" + $swallow)
  Write-Ascii "$t1\lib\L.pas" ("unit L;`n" + $swallow)
  Write-Ascii "$t1\app\_D-RAG\drag-lint-project.json" '{ "ownRoots": ["."], "excludeRoots": ["vendor"] }'
  $null = Invoke-Dl @('index', '--project', "$t1\app\App.dpr", '--db', "$t1\app\_D-RAG\App.sqlite")
  $orig = Invoke-Dl @('lint-all', '--db', "$t1\app\_D-RAG\App.sqlite")
  $files0 = @(($orig.Out -split "`r?`n") | Where-Object { $_ -match '\\(M|V|L)\.pas:\d+:' } | ForEach-Object { $Matches[1] } | Sort-Object -Unique)
  Check 'T1 control: the original index reports M only (V excluded, L outside the root)' (($files0 -join ',') -eq 'M') "got [$($files0 -join ',')] out=$($orig.Out)"
  $db1 = Copy-Db "$t1\app\_D-RAG\App.sqlite" 't1'
  $cp = Invoke-Dl @('lint-all', '--db', $db1)
  $files1 = @(($cp.Out -split "`r?`n") | Where-Object { $_ -match '\\(M|V|L)\.pas:\d+:' } | ForEach-Object { $Matches[1] } | Sort-Object -Unique)
  Check 'T1 a copy of the index keeps ownRoots / excludeRoots (reports M only)' (($files1 -join ',') -eq 'M') "got [$($files1 -join ',')]"
  Check 'T1 a copy of an index whose project is here: no "no ownership scoping" note' (($cp.Out + $cp.Err) -notmatch 'no ownership scoping') "err=$($cp.Err)"

  # ---- T2: a sibling-folder unit takes the indexed project's config -----------------------------
  $t2 = "$WorkDir\t2"
  Write-Ascii "$t2\client\App.dpr" "program App;`nuses`n  C in '..\common\C.pas';`nbegin`nend.`n"
  Write-Ascii "$t2\common\C.pas" "unit C;`ninterface`nfunction Twice(Count: Integer): Integer;`nimplementation`nfunction Twice(Count: Integer): Integer;`nbegin`n  Result := Count + Count;`nend;`nend.`n"
  Write-Ascii "$t2\client\drag-lint-lint.json" '{ "naming": { "param_prefix": "" } }'
  $null = Invoke-Dl @('index', '--project', "$t2\client\App.dpr", '--db', "$t2\client\_D-RAG\App.sqlite")
  $bare = Invoke-Dl @('lint', "$t2\common\C.pas", '--rule', 'param-name-prefix')
  Check 'T2 control: without an index the defaults apply (the rule is live)' ((Hits $bare.Out 'param-name-prefix').Count -gt 0) "out=$($bare.Out)"
  $all2 = Invoke-Dl @('lint-all', '--db', "$t2\client\_D-RAG\App.sqlite", '--rule', 'param-name-prefix')
  Check 'T2 control: lint-all on the index applies the project config (0)' ((($all2.Out -match 'scanned')) -and ((Hits $all2.Out 'param-name-prefix').Count -eq 0)) "out=$($all2.Out)"
  $one2 = Invoke-Dl @('lint', "$t2\common\C.pas", '--db', "$t2\client\_D-RAG\App.sqlite", '--rule', 'param-name-prefix')
  Check 'T2 lint <sibling unit> --db agrees with lint-all (0)' ((Hits $one2.Out 'param-name-prefix').Count -eq 0) "out=$($one2.Out)"
  $db2 = Copy-Db "$t2\client\_D-RAG\App.sqlite" 't2'
  $cp2 = Invoke-Dl @('lint', "$t2\common\C.pas", '--db', $db2, '--rule', 'param-name-prefix')
  Check 'T2 the same on a copy of the index (0)' ((Hits $cp2.Out 'param-name-prefix').Count -eq 0) "out=$($cp2.Out)"
  Write-Ascii "$t2\common\drag-lint-lint.json" '{ }'
  $near = Invoke-Dl @('lint', "$t2\common\C.pas", '--db', "$t2\client\_D-RAG\App.sqlite", '--rule', 'param-name-prefix')
  Check 'T2 control: a config at or above the file still wins (defaults -> fires)' ((Hits $near.Out 'param-name-prefix').Count -gt 0) "out=$($near.Out)"
  [IO.File]::Delete("$t2\common\drag-lint-lint.json")

  # ---- T3: review-marker-unused parity ----------------------------------------------------------
  $t3 = "$WorkDir\t3"
  Write-Ascii "$t3\app\App.dpr" "program App;`nuses`n  K in 'K.pas';`nbegin`nend.`n"
  Write-Ascii "$t3\app\K.pas" "unit K;`ninterface`nprocedure Q;`nimplementation`n// the parser leaves a TODO comment here  // dl:ok compiler-magic-comments -- prose`nprocedure Q;`nbegin`nend;`nend.`n"
  $null = Invoke-Dl @('index', '--project', "$t3\app\App.dpr", '--db', "$t3\app\_D-RAG\App.sqlite")
  $a3 = Invoke-Dl @('lint-all', '--db', "$t3\app\_D-RAG\App.sqlite")
  $f3 = Invoke-Dl @('lint', "$t3\app\K.pas", '--db', "$t3\app\_D-RAG\App.sqlite")
  $ha = Hits $a3.Out 'review-marker-unused'; $hf = Hits $f3.Out 'review-marker-unused'
  Check 'T3 lint-all reports the marker that suppresses nothing' ($ha -contains 'K.pas:5') "got [$($ha -join ',')]"
  Check 'T3 lint <file> reports the same review-marker-unused set' (($ha -join ',') -eq ($hf -join ',')) "all [$($ha -join ',')] file [$($hf -join ',')]"

  # ---- T4: --enable of an OFF opt-in-gated project rule on lint <file> ---------------------------
  $t4 = "$WorkDir\t4"
  New-Item -ItemType Directory -Path $t4 -Force | Out-Null
  Copy-Item "$PSScriptRoot\..\lint-project\ref-type-rules\*.pas" $t4
  $null = Invoke-Dl @('index', $t4, '--db', "$WorkDir\t4.sqlite")
  $rule = Hits (Invoke-Dl @('lint', "$t4\uRtUse.pas", '--db', "$WorkDir\t4.sqlite", '--rule', 'is-never-true')).Out 'is-never-true'
  $enab = Hits (Invoke-Dl @('lint', "$t4\uRtUse.pas", '--db', "$WorkDir\t4.sqlite", '--enable', 'is-never-true')).Out 'is-never-true'
  $alle = Hits (Invoke-Dl @('lint-all', '--db', "$WorkDir\t4.sqlite", '--enable', 'is-never-true')).Out 'is-never-true'
  $offr = Hits (Invoke-Dl @('lint', "$t4\uRtUse.pas", '--db', "$WorkDir\t4.sqlite")).Out 'is-never-true'
  Check 'T4 control: --rule reports is-never-true' ($rule.Count -gt 0) ''
  Check 'T4 control: a plain lint <file> keeps is-never-true OFF (Q161-6 B)' ($offr.Count -eq 0) "got [$($offr -join ',')]"
  Check 'T4 lint <file> --enable reports what --rule reports' (($enab -join ',') -eq ($rule -join ',')) "enable [$($enab -join ',')] rule [$($rule -join ',')]"
  Check 'T4 lint <file> --enable agrees with lint-all --enable' (($enab -join ',') -eq ($alle -join ',')) "enable [$($enab -join ',')] all [$($alle -join ',')]"
  # A marker for the enabled rule on a CONTROL line suppresses nothing: judged, so reported unused.
  $use = [IO.File]::ReadAllLines("$t4\uRtUse.pas")
  $ctl = 0; for ($i = 0; $i -lt $use.Count; $i++) { if ($use[$i] -match '// CONTROL-NEVER-DOWN') { $ctl = $i; break } }
  $use[$ctl] = $use[$ctl] -replace '// CONTROL-NEVER-DOWN', '// dl:ok is-never-true -- control line'
  [IO.File]::WriteAllLines("$t4\uRtUse.pas", $use, [Text.Encoding]::ASCII)
  $null = Invoke-Dl @('index', $t4, '--db', "$WorkDir\t4.sqlite")
  $mk = Hits (Invoke-Dl @('lint', "$t4\uRtUse.pas", '--db', "$WorkDir\t4.sqlite", '--enable', 'is-never-true')).Out 'review-marker-unused'
  Check 'T4 --enable: a dl:ok is-never-true that suppresses nothing is judged unused' ($mk -contains "uRtUse.pas:$($ctl + 1)") "got [$($mk -join ',')] want uRtUse.pas:$($ctl + 1)"
  $mk0 = Hits (Invoke-Dl @('lint', "$t4\uRtUse.pas", '--db', "$WorkDir\t4.sqlite")).Out 'review-marker-unused'
  Check 'T4 control: without --enable the OFF rule is not evaluated, so its marker is not judged' ($mk0 -notcontains "uRtUse.pas:$($ctl + 1)") "got [$($mk0 -join ',')]"
}
finally {
  if ((Test-Path -LiteralPath $WorkDir) -and -not $env:DL_KEEP_WORKDIR) { [IO.Directory]::Delete($WorkDir, $true) }
}
Write-Host "run_v161_LINTSCOPE: $script:Pass pass, $script:Fail fail"
exit $(if ($script:Fail) { 1 } else { 0 })
