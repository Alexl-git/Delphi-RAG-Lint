# v168 LINTPERF: lint-all's three measured hot spots stay fixed.
#   (1) taint: TTaintWalker reads the store through its read-through caches only (DL lint-all: taint 1756 s -> 348 s,
#       stats line identical) -- a direct FStores[..].<read> in a walker method re-opens a FireDAC query per visit.
#   (2) unused-global: the sibling-project check reads each sibling's refs ONCE for every suspect name
#       (TSiblingRefIndex), never FindRefsNamingInFiles per suspect inside the Judge callback (SERVER lint-all with
#       every OFF rule on: 5+ h, 30 of 30 stack samples in that one call).
#   (3) tls-verification-disabled: HEADER_RE / CERT_WORDS_RE are compiled once per file, and a header with no
#       certificate word skips the backtracking pattern.
# Each shape check has a POSITIVE CONTROL: the same counter run on a copy of the source with one offending call put
# back must see it -- a check that cannot fail is not a guard.
# (4) behaviour: the tls-verification-disabled lint fixtures stay green (the taint and shared-scope suites
#     run_taint_rules / run_shared_unit_scope pin the other two behaviours and run in the battery).
# Usage: run_v168_LINTPERF.ps1 [-Exe <drag-lint.exe>]
param(
  [string]$Exe = 'src\cli\Win64\Debug\drag-lint.exe'
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (-not [IO.Path]::IsPathRooted($Exe)) { $Exe = Join-Path $repo $Exe }
$fail = 0
function Check([bool]$Ok, [string]$Msg) {
  if ($Ok) { Write-Host "PASS $Msg" } else { Write-Host "FAIL $Msg"; $script:fail++ }
}

# ---- (1) taint walker: direct store reads only inside the seven cache helpers ----
$taintPath = Join-Path $repo 'src\lint\DRagLint.Lint.TaintRules.pas'
$taint = [IO.File]::ReadAllText($taintPath)
$reads = 'FindChildSymbolByName|GetTransitiveAncestors|FindDescendantNames|FindSymbolsByExactName|FindResolvedCallers|GetFieldWriters|GetGlobalWriters'
function CountDirectReads([string]$Text) {
  ([regex]::Matches($Text, "FStores\[\w+\]\.(?:$reads)\(")).Count
}
$n = CountDirectReads $taint
Check ($n -eq 7) "taint walker: $n direct store reads (expected 7, one per cache helper)"
$bad = ([regex]'for Anc in AncestorsOf\(AStore, P\.Id\) do').Replace($taint, 'for Anc in FStores[AStore].GetTransitiveAncestors(P.Id) do', 1)
Check ((CountDirectReads $bad) -eq 8) 'taint positive control: a direct GetTransitiveAncestors put back is counted'
Check ($taint -match 'function TTaintWalker\.Resolve\(' -and $taint -match 'FResolvedAt\.TryGetValue') 'taint walker: Resolve is memoised (FResolvedAt)'

# ---- (2) unused-global: one FindRefsNamingInFiles call, in TSiblingRefIndex.Load ----
$ugPath = Join-Path $repo 'src\lint\DRagLint.Lint.UnusedGlobal.pas'
$ug = [IO.File]::ReadAllText($ugPath)
function CountRefScans([string]$Text) {
  ([regex]::Matches($Text, '\.FindRefsNamingInFiles\(')).Count
}
$m = CountRefScans $ug
Check ($m -eq 1) "unused-global: $m FindRefsNamingInFiles call site(s) (expected 1, TSiblingRefIndex.Load)"
$badUg = $ug.Replace('Result:= SibRefs.NamedElsewhere(S, Low, Path, DeclLine);',
  'for var R in S.FindRefsNamingInFiles(S.GetAllFileIds, [Low]) do Exit(True);')
Check ((CountRefScans $badUg) -eq 2) 'unused-global positive control: a per-suspect scan put back is counted'
Check ($ug -match 'SibRefs\.NamedElsewhere\(S, Low, Path, DeclLine\)') 'unused-global: the Judge callback asks the sibling index'

# ---- (3) tls-verification-disabled: no per-routine class-function regex ----
$appPath = Join-Path $repo 'src\lint\v151\DRagLint.V151.APP.Support.pas'
$app = [IO.File]::ReadAllText($appPath)
function CountPerRoutineRegex([string]$Text) {
  ([regex]::Matches($Text, 'TRegEx\.(?:Match|IsMatch)\((?:Header|H\.Groups\[1\]\.Value), (?:HEADER_RE|CERT_WORDS_RE)')).Count
}
$k = CountPerRoutineRegex $app
Check ($k -eq 0) "tls-verification-disabled: $k per-routine TRegEx class-function call(s) on HEADER_RE / CERT_WORDS_RE (expected 0)"
$badApp = $app.Replace('H:= HeaderRx.Match(Header);', 'H:= TRegEx.Match(Header, HEADER_RE, [roIgnoreCase]);')
Check ((CountPerRoutineRegex $badApp) -eq 1) 'tls positive control: a per-routine TRegEx.Match put back is counted'
Check ($app -match 'if not CertRx\.IsMatch\(Header\) then Continue;') 'tls-verification-disabled: certificate-word pre-filter before HEADER_RE'

# ---- (3b) parameter-type-too-wide: the stale-file gate hashes each file once per planner ----
$npPath = Join-Path $repo 'src\refactor\DRagLint.Refactor.NarrowParam.pas'
$np = [IO.File]::ReadAllText($npPath)
function CountStampReads([string]$Text) {
  ([regex]::Matches($Text, '\bIsFileCurrent\(FStore,')).Count
}
$j = CountStampReads $np
Check ($j -eq 1) "param-too-wide: $j IsFileCurrent call site(s) in the planner (expected 1, inside the FileCurrent memo)"
$badNp = $np.Replace('if not FileCurrent(pR.Path) then', 'if not TFile.Exists(pR.Path) or not IsFileCurrent(FStore, pR.Path) then')
Check ((CountStampReads $badNp) -eq 2) 'param-too-wide positive control: a per-parameter IsFileCurrent put back is counted'

# ---- (4) behaviour: the tls fixtures ----
if (Test-Path -LiteralPath $Exe) {
  $out = & { $ErrorActionPreference = 'Continue'; & (Join-Path $repo 'tests\lint\run_lint_tests.ps1') -Exe $Exe -Filter 'tls-verification-disabled*' *>&1 | ForEach-Object { "$_" } } | Out-String
  Check (($out -match 'lint-tests: [1-9]\d* pass / 0 fail') -and ($out -cnotmatch 'FAIL')) 'behaviour: tls-verification-disabled fixtures'
} else {
  Write-Host "SKIP behaviour: no exe at $Exe"
}

if ($fail -gt 0) { Write-Host "run_v168_LINTPERF: $fail FAIL"; exit 1 }
Write-Host 'run_v168_LINTPERF: all PASS'
exit 0
