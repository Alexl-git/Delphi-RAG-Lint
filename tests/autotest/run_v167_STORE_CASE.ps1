<#
  run_v167_STORE_CASE.ps1 -- 1.67 STORE-CASE: a binding lookup by name is Delphi-case-insensitive.

  INBOX-store-exact-case (lane FP-F2): FindSymbolsByExactName retries COLLATE NOCASE only when the
  exact pass finds NOTHING, so a lower-case parameter or field spelled exactly like the call
  (`power`) hid System.Math.Power from `power(...)`: libraryResolve left external_target NULL.
  The library oracle also caches candidates under the LOWER-CASED name, so whichever spelling was
  asked first decided the answer for every other spelling in the run.

  Fixture: tests\autotest\fixtures\v167-STORE-CASE
    lib\CaseMath.pas    Power (routine), TCaseRec.power (field), Scale(power) (param), Shade (enum),
                        Paint(shade) (param)
    lib\CaseOther.pas   power (a DIFFERENT routine, spelled lower case)
    proj\uCaseUse.pas       uses CaseMath:  power(...) / Power(...) / a param named power
    proj\uCaseOtherUse.pas  uses CaseOther: power(...) / POWER(...)
    proj\uCaseInherit.pas   TKid.dowork `inherited;` -> TBase.DoWork (FindChildSymbolByName)
    lib\CaseTwinA.pas / lib\CaseTwinB.pas  TWIN_YES / TwinRun / TTwinBox and, in B, the same
                        identifiers spelled in lower case (Winapi.Windows.IDYES beside
                        System.UITypes.idYes in the real library)
    proj\uCaseTwins.pas     uses both
    lib\CaseAliasA.pas / lib\CaseAliasB.pas, proj\uCaseAlias.pas  an alias and a record of one
                        spelling (c12)

    c1  `power(` in uCaseUse (uses CaseMath)  -> CaseMath.Power            (the INBOX repro)
    c2  `Power(` in uCaseUse, asked after `power` in the same run -> CaseMath.Power
    c3  POSITIVE CONTROL: `power(` in uCaseOtherUse (uses CaseOther) -> CaseOther.power -- a
        genuinely different routine is not merged into CaseMath.Power by case folding
    c4  `POWER(` in uCaseOtherUse -> CaseOther.power
    c5  NEGATIVE: Twice's parameter `power` read stays the parameter (symbol_id, no target)
    c6  the store contract for NON-binding consumers is unchanged: `query --name power --exact`
        lists no CaseMath.Power; `--name Power --exact` does (the instrument sees it)
    c7  `query typecat --name shade` -> enum (a parameter `shade` no longer hides type Shade);
        c7b `--name Shade` -> enum (instrument)
    c8  purity: TKid.dowork's bare `inherited;` finds TBase.DoWork -- its facts equal the
        exact-case twin TKidExact.DoWork's, not "ancestor method outside this DB";
        c8b the twin itself never carries that witness (instrument)
    c9-c10  Delphi scope: last unit in uses wins (X10/X11 ruling, EXT169-RES-B 150-RB2-c): TWIN_YES and TwinRun, declared in both
        CaseTwinA and CaseTwinB (uses CaseTwinA, CaseTwinB), bind to CaseTwinB (twin_yes / twinrun).
    c11     WHICH SYMBOL WINS IS UNCHANGED when the exact spelling decides: TWIN_YES, TwinRun
        and TTwinBox.Go still bind to CaseTwinA (the answer the exact-case lookup gave); the
        lower-case twins only take part when the exact spelling gives no answer. These pass
        on the base engine and failed on the first cut of the fix (every spelling at once:
        two visible twins -> ambiguous, or the later unit's twin).
    c12 the exact spelling of a type reached THROUGH AN ALIAS is the alias's: CaseAliasA's
        SOCKADDR_X_LH = sockaddr_x (DataCopy: Winapi.ShellAPI's SOCKADDR_IN6_LH = sockaddr_in6)
        keeps the binding; the second cut compared the target's name and bound CaseAliasB's
        record of that spelling, from a unit the file does not use.

  Every index run passes --db; no real project DB is touched. Run from a NEUTRAL CWD, pwsh 7.
  -Exe defaults to third_party\dll-win64\drag-lint.exe (was Mandatory: a non-interactive run waited at the prompt
  forever); a missing engine is exit 2 with a message.
#>
[CmdletBinding()]
param(
  [string]$Exe = '',
  [string]$WorkDir = "$env:TEMP\draglint_v167_store_case_$PID",
  [switch]$Quiet
)
$ErrorActionPreference = 'Stop'
if (-not $Exe) { $Exe = Join-Path $PSScriptRoot '..\..\third_party\dll-win64\drag-lint.exe' }
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FAIL  engine not found: $Exe -- build it or pass -Exe <path\drag-lint.exe>" -ForegroundColor Red; exit 2 }
$script:fail = $false
function Check([bool]$ok, [string]$what) {
  if ($ok) { if (-not $Quiet) { Write-Host "PASS  $what" } }
  else     { Write-Host "FAIL  $what" -ForegroundColor Red; $script:fail = $true }
}
function Invoke-Dl([string[]]$DlArgs) {
  return (& { $ErrorActionPreference = 'Continue'; & $script:exePath @DlArgs --quiet 2>$null | ForEach-Object { "$_" } }) -join "`n"
}
function Get-Rows([string]$Db, [string]$Query) {
  $j = (Invoke-Dl @('sql', '--query', $Query, '--db', $Db, '--json')) | ConvertFrom-Json | ForEach-Object { $_ }
  return ,@($j.rows)   # positional arrays: row[0], row[1], ...
}

$script:exePath = (Resolve-Path $Exe).Path
$fx = Join-Path $PSScriptRoot 'fixtures\v167-STORE-CASE'
Push-Location $env:TEMP
try {
  if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
  New-Item -ItemType Directory -Force $WorkDir | Out-Null
  Copy-Item (Join-Path $fx 'lib')  $WorkDir -Recurse -Force
  Copy-Item (Join-Path $fx 'proj') $WorkDir -Recurse -Force
  $lib  = Join-Path $WorkDir 'lib.sqlite'
  $proj = Join-Path $WorkDir 'proj.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $script:exePath index (Join-Path $WorkDir 'lib') --db $lib *> $null }
  & { $ErrorActionPreference = 'Continue'; & $script:exePath index (Join-Path $WorkDir 'proj') --db $proj --library-db $lib *> $null }

  $q = 'select s.name, f.path, r.kind, r.name_text, coalesce(r.external_target, ''''), coalesce(r.symbol_id, 0) ' +
       'from refs r join files f on f.id = r.file_id left join symbols s on s.id = r.enclosing_symbol_id ' +
       'where lower(r.name_text) = ''power'''
  $rows = Get-Rows $proj $q
  $refs = @($rows | ForEach-Object {
    [pscustomobject]@{ Encl = [string]$_[0]; File = [IO.Path]::GetFileName([string]$_[1]); Kind = [string]$_[2]
                       Name = [string]$_[3]; Target = [string]$_[4]; SymbolId = [long]$_[5] } })
  function One([string]$File, [string]$Encl, [string]$Kind, [string]$Name) {
    $h = @($refs | Where-Object { $_.File -eq $File -and $_.Encl -eq $Encl -and $_.Kind -eq $Kind -and $_.Name -ceq $Name })
    if ($h.Count -ne 1) { return [pscustomobject]@{ Target = "<$($h.Count) refs>"; SymbolId = -1 } }
    return $h[0]
  }

  $c1 = One 'uCaseUse.pas' 'Luminance' 'call' 'power'
  Check ($c1.Target -ceq 'CaseMath.Power') "c1 power(...) under uses CaseMath -> CaseMath.Power (got '$($c1.Target)')"
  $c2 = One 'uCaseUse.pas' 'Brighten' 'call' 'Power'
  Check ($c2.Target -ceq 'CaseMath.Power') "c2 Power(...) asked after power(...) -> CaseMath.Power (got '$($c2.Target)')"
  $c3 = One 'uCaseOtherUse.pas' 'Same' 'call' 'power'
  Check ($c3.Target -ceq 'CaseOther.power') "c3 positive control: power(...) under uses CaseOther -> CaseOther.power, not merged (got '$($c3.Target)')"
  $c4 = One 'uCaseOtherUse.pas' 'Loud' 'call' 'POWER'
  Check ($c4.Target -ceq 'CaseOther.power') "c4 POWER(...) under uses CaseOther -> CaseOther.power (got '$($c4.Target)')"
  $c5 = One 'uCaseUse.pas' 'Twice' 'read' 'power'
  Check (($c5.SymbolId -gt 0) -and ($c5.Target -eq '')) "c5 the parameter power stays the parameter (symbol_id $($c5.SymbolId), target '$($c5.Target)')"

  $low = Invoke-Dl @('query', '--name', 'power', '--exact', '--db', $lib)
  $up  = Invoke-Dl @('query', '--name', 'Power', '--exact', '--db', $lib)
  Check ((-not ($low -cmatch 'CaseMath\.Power\b')) -and ($low -cmatch 'CaseOther\.power\b') -and ($up -cmatch 'CaseMath\.Power\b')) "c6 query --name --exact unchanged: 'power' lists CaseOther.power, not CaseMath.Power; 'Power' lists CaseMath.Power"

  $t1 = Invoke-Dl @('query', 'typecat', '--name', 'shade', '--db', $lib)
  $t2 = Invoke-Dl @('query', 'typecat', '--name', 'Shade', '--db', $lib)
  Check ($t1 -match 'shade: enum') "c7 typecat shade -> enum (got '$t1')"
  Check ($t2 -match 'Shade: enum') "c7b instrument: typecat Shade -> enum (got '$t2')"

  $tq = 'select s.name, r.kind, r.name_text, coalesce(r.external_target, '''') from refs r join files f on f.id = r.file_id ' +
        'left join symbols s on s.id = r.enclosing_symbol_id where f.path like ''%uCaseTwins.pas'''
  $twins = @{}
  foreach ($r in (Get-Rows $proj $tq)) { $twins["$([string]$r[0])|$([string]$r[1])|$([string]$r[2])"] = [string]$r[3] }
  $t9 = [string]$twins['AnswerYes|read|TWIN_YES']; $t10 = [string]$twins['AnswerRun|read|TwinRun']; $t11 = [string]$twins['AnswerGo|call|Go']
  # Delphi scope: last unit in uses wins (X10/X11 ruling, EXT169-RES-B 150-RB2-c)
Check ($t9 -ceq 'CaseTwinB.twin_yes') "c9 last unit wins: TWIN_YES beside CaseTwinB.twin_yes -> CaseTwinB.twin_yes (got '$t9')"
  # Delphi scope: last unit in uses wins (X10/X11 ruling, EXT169-RES-B 150-RB2-c)
Check ($t10 -ceq 'CaseTwinB.twinrun') "c10 last unit wins: TwinRun beside CaseTwinB.twinrun -> CaseTwinB.twinrun (got '$t10')"
  Check ($t11 -ceq 'CaseTwinA.TTwinBox.Go') "c11 winner unchanged: ABox: TTwinBox beside CaseTwinB.ttwinbox -> CaseTwinA.TTwinBox.Go (got '$t11')"
  $aq = 'select coalesce(r.external_target, '''') from refs r join files f on f.id = r.file_id ' +
        'where f.path like ''%uCaseAlias.pas'' and r.name_text = ''sin_x'''
  $t12 = [string]@(Get-Rows $proj $aq | ForEach-Object { [string]$_[0] })[0]
  Check ($t12 -ceq 'CaseAliasA.sockaddr_x.sin_x') "c12 winner unchanged through an alias: PSOCKADDR_X_LH(P)^.sin_x under uses CaseAliasA -> CaseAliasA.sockaddr_x.sin_x (got '$t12')"

  $facts = @{}
  $frows = Get-Rows $proj ('select s.qualified_name, coalesce(f.effect_summary, ''''), coalesce(f.effect_witness, '''') ' +
      'from symbols s left join symbol_facts f on f.symbol_id = s.id where s.qualified_name like ''uCaseInherit.%''')
  foreach ($r in $frows) {
    $facts[[string]$r[0]] = "$([string]$r[1]) | $([string]$r[2])"
  }
  $kid = [string]$facts['uCaseInherit.TKid.dowork']; $twin = [string]$facts['uCaseInherit.TKidExact.DoWork']
  $outside = 'ancestor method outside this DB'
  Check (($kid -ne '') -and ($kid -eq $twin)) "c8 TKid.dowork inherited -> TBase.DoWork: facts '$kid' equal the exact twin's '$twin'"
  Check (($twin -ne '') -and -not $twin.Contains($outside)) "c8b instrument: the exact twin's facts '$twin' never say '$outside'"
} finally {
  Pop-Location
  if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
}

if ($script:fail) { Write-Host 'run_v167_STORE_CASE: FAIL'; exit 1 }
Write-Host 'run_v167_STORE_CASE: PASS'
exit 0
