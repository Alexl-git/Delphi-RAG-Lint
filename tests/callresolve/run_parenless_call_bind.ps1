<#
  run_parenless_call_bind.ps1 -- a PARENLESS call binds (resolver 1.7.0-alpha).

  THE DEFECT (D1). Delphi lets a parameterless routine be called without
  parentheses. In STATEMENT position (`NextId;`) the parser records a `call`
  ref and it always resolved. In EXPRESSION position -- `Assert(NextId > 0)`,
  `N := NextId;`, `Consume(NextId)`, `N := Tick;` inside the class -- it records
  a `read` ref, and the calls stage never streamed `read` refs (only the enum
  stream did, for enum-value names). So those sites owned no call_edges row and
  every call-based consumer missed them: assert-with-side-effect, the purity
  callee walk, find-callers --resolved, the who-calls charts.
  Measured before the fix on ORM3 CLIENT (resolver 1.6.0-alpha): 1,715 unbound
  `read` refs named like a parameterless value-returning routine, 59 names.

  THE LAYER is the RESOLVER, not the extractor: the ref already exists with its
  name, position and enclosing routine; only the calls stage declined to look.

  WHAT THIS GUARD PINS
    check 1  fixture control: the statement-position call binds (green before)
    check 2  POS-*: six expression-position parenless calls each own exactly
             ONE certain call_edges row to the right routine, and refs.symbol_id
    check 3  POS-STMT: still exactly one edge (no twin from the new stream)
    check 4  NEG-*: fourteen look-alikes are not bound as a CALL of the name
             (1.8.0: three of them now bind to the member they name, 4b;
             D16b/c added a split argument list and two library spellings
             of the zero-argument function type)
    check 5  the calls-stage `parenless:` log line, every counter pinned
    check 6  SCOPED re-index: a new shadowing local UNBINDS the Driver sites
             (edges gone, symbol_id NULL) and leaves the class sites alone
    check 7  find-callers --resolved reports the parenless sites

  THE POSITIVE CONTROLS. Check 4 is what makes check 2 mean anything: a name
  join (bind every `read` ref whose name matches a function) turns check 2
  green AND check 4 red. Check 1 is the control on the FIXTURE -- if it ever
  reddens, the fixture broke, not the resolver.

  Every line number is READ FROM THE FIXTURE'S markers. `sql --json` rows are
  POSITIONAL arrays; Sql() maps them onto the column names.

  Usage: pwsh -File tests\callresolve\run_parenless_call_bind.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param([string]$Exe = '')
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\third_party\dll-win64\drag-lint.exe" }
try {

$ErrorActionPreference = 'Stop'
$script:fail = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $tag = if ($Ok) { 'PASS' } else { 'FAIL' }
  Write-Host ("[{0}] {1}{2}" -f $tag, $Name, $(if ($Detail) { "  ($Detail)" } else { '' }))
  if (-not $Ok) { $script:fail = $true }
}

$exePath = (Resolve-Path $Exe).Path
$fixDir  = (Resolve-Path (Join-Path $PSScriptRoot 'fixtures\parenless')).Path
$scratch = Join-Path C:\TEMP "draglint_parenless_bind_$PID"
if (Test-Path $scratch) { Remove-Item $scratch -Recurse -Force }
New-Item -ItemType Directory -Path $scratch | Out-Null
Copy-Item (Join-Path $fixDir '*.pas') $scratch
$use = Join-Path $scratch 'uParenlessUse.pas'
$db  = Join-Path $scratch 'parenless.sqlite'

function Sql([string]$Query) {
  $raw = (& { $ErrorActionPreference = 'Continue'; & $exePath sql --db $db --json --limit 1000 --query $Query 2>$null }) -join "`n"
  $b = $raw.IndexOf('{')
  if ($b -lt 0) { throw "sql returned no JSON for: $Query" }
  $o = $raw.Substring($b) | ConvertFrom-Json | ForEach-Object { $_ }
  $names = @($o.columns | ForEach-Object { $_.name })
  $out = @()
  foreach ($r in @($o.rows)) {
    $h = @{}
    for ($i = 0; $i -lt $names.Count; $i++) { $h[$names[$i]] = $r[$i] }
    $out += $h
  }
  return ,@($out)
}
function LineOf([string]$Marker) {
  # Anchored at end of line: POS-ARG is a prefix of POS-ARG-SPLIT.
  $m = @(Select-String -LiteralPath $use -Pattern ("// " + [regex]::Escape($Marker) + "\s*$"))
  if ($m.Count -ne 1) { throw "marker '$Marker' found $($m.Count) times in the fixture" }
  return [int]$m[0].LineNumber
}
# Every ref named ANAME on line ALINE of the use unit, with its edge (if any).
function RefsAt([int]$Line, [string]$Name) {
  return Sql ("SELECT r.id, r.kind, r.symbol_id, s.kind AS sk, s.qualified_name AS sq, ce.target_symbol_id AS tid, ce.confidence AS conf, COALESCE(ce.edge_kind, '') AS ek, " +
              "t.name AS tname, t.qualified_name AS tq FROM refs r JOIN files f ON f.id = r.file_id " +
              "LEFT JOIN symbols s ON s.id = r.symbol_id " +
              "LEFT JOIN call_edges ce ON ce.ref_id = r.id LEFT JOIN symbols t ON t.id = ce.target_symbol_id " +
              "WHERE f.path LIKE '%uParenlessUse.pas' AND r.start_line = $Line AND r.name_text = '$Name'")
}

Push-Location C:\TEMP
try {
  $log1 = (& { $ErrorActionPreference = 'Continue'; & $exePath index $scratch --db $db *>&1 | ForEach-Object { "$_" } }) -join "`n"

  # --- check 1: fixture control -------------------------------------------------
  $stmt = RefsAt (LineOf 'POS-STMT') 'NextId'
  $stmtCall = @($stmt | Where-Object { $_.kind -eq 'call' })
  Check 'check 1  fixture control: statement-position NextId; is a bound call ref' `
    (($stmtCall.Count -eq 1) -and ($stmtCall[0].tq -eq 'uParenlessLib.NextId'))

  # --- check 2: positives ---------------------------------------------------------
  $pos = @(
    @{ M = 'POS-ASSERT'; N = 'NextId'; Q = 'uParenlessLib.NextId' },
    @{ M = 'POS-ASSIGN'; N = 'NextId'; Q = 'uParenlessLib.NextId' },
    @{ M = 'POS-ARG';    N = 'NextId'; Q = 'uParenlessLib.NextId' },
    @{ M = 'POS-ARG-SPLIT'; N = 'NextId'; Q = 'uParenlessLib.NextId' },
    @{ M = 'POS-NESTED'; N = 'Local';  Q = 'Local' },
    @{ M = 'POS-METHOD'; N = 'Tick';   Q = 'TCounter.Tick' },
    @{ M = 'POS-SELF';   N = 'Tick';   Q = 'TCounter.Tick' })
  foreach ($p in $pos) {
    $rows = @(RefsAt (LineOf $p.M) $p.N | Where-Object { $_.kind -eq 'read' })
    $ok = ($rows.Count -eq 1) -and ($null -ne $rows[0].tid) -and
          ([string]$rows[0].tq).EndsWith($p.Q) -and ($rows[0].conf -eq 'certain') -and
          ($rows[0].symbol_id -eq $rows[0].tid)
    $det = if ($rows.Count -eq 1) { "tq=$($rows[0].tq) conf=$($rows[0].conf) sid=$($rows[0].symbol_id)" } else { "rows=$($rows.Count)" }
    Check ("check 2  {0}: read ref {1} owns one certain edge to ...{2}" -f $p.M, $p.N, $p.Q) $ok $det
  }

  # --- check 3: no twin on the statement call -------------------------------------
  $stmtEdges = @($stmt | Where-Object { $null -ne $_.tid })
  Check 'check 3  POS-STMT still owns exactly ONE edge (no twin from the new stream)' ($stmtEdges.Count -eq 1) "edges=$($stmtEdges.Count)"

  # --- check 4: negatives ---------------------------------------------------------
  $neg = @(
    @{ M = 'NEG-LOCAL';         N = 'NextId' },
    @{ M = 'NEG-PROCTYPED-VAR'; N = 'NextId' },
    @{ M = 'NEG-PROCVAR';       N = 'NextId' },
    @{ M = 'NEG-ADDR';          N = 'NextId' },
    @{ M = 'NEG-PROCARG';       N = 'NextId' },
    @{ M = 'NEG-PROCARG-SPLIT'; N = 'NextId' },
    @{ M = 'NEG-PROCARG-QUAL';  N = 'NextId' },
    @{ M = 'NEG-PROCARG-FUNC';  N = 'NextId' },
    @{ M = 'NEG-PARAMS';        N = 'NextKey' },
    @{ M = 'NEG-OVERLOAD';      N = 'Pick' },
    @{ M = 'NEG-WITH';          N = 'NextId' },
    @{ M = 'NEG-FIELD';         N = 'NextId' },
    @{ M = 'NEG-PROPGETTER';    N = 'NextId' },
    @{ M = 'NEG-PROPERTY';      N = 'Total' })
  # "Not a call of N": no edge TO a routine named N, and refs.symbol_id not on a
  # routine -- except the procedure-VALUE sites of check 4c. Since 1.8.0 three of
  # these reads DO bind -- to the member they name (check 4b) -- so "no binding
  # at all" is no longer the negative.
  # 1.42 GAP-CALLERS: a procedure value whose name reaches ONE routine binds that
  # routine's IDENTITY (refs.symbol_id) with NO call edge, so for the 4c markers
  # only the edge half of "bound as a call" applies; 4c pins the identity.
  $procValue = @('NEG-PROCVAR', 'NEG-ADDR', 'NEG-PROCARG', 'NEG-PROCARG-SPLIT', 'NEG-PROCARG-QUAL', 'NEG-PROCARG-FUNC', 'NEG-PARAMS')
  foreach ($n in $neg) {
    $rows = @(RefsAt (LineOf $n.M) $n.N)
    $isPv = $procValue -contains $n.M
    # 1.68 (EXT168-GH24ADDR): an 'address' edge to N is not a call of N (check 4c pins it).
    $bad = @($rows | Where-Object { (($_.tname -eq $n.N) -and ($_.ek -ne 'address')) -or ((-not $isPv) -and ($_.sk -eq 'function' -or $_.sk -eq 'method') -and ([string]$_.sq).EndsWith('.' + $n.N)) })
    Check ("check 4  {0}: {1} is not bound as a call of {1}" -f $n.M, $n.N) (($rows.Count -ge 1) -and ($bad.Count -eq 0)) "refs=$($rows.Count) boundAsCall=$($bad.Count)"
  }
  # --- check 4c: procedure values bind identity, never a CALL edge (1.42) -------------
  # 1.68 (EXT168-GH24ADDR, GitHub #24): the routine's address is taken -- one call_edges row of
  # edge_kind 'address' to that routine, which also carries the identity.
  foreach ($pv in $procValue) {
    $pvN = if ($pv -eq 'NEG-PARAMS') { 'NextKey' } else { 'NextId' }
    $rows = @(RefsAt (LineOf $pv) $pvN | Where-Object { $_.kind -eq 'read' })
    Check ("check 4c {0}: the value read {1} binds uParenlessLib.{1} with no CALL edge (an 'address' edge)" -f $pv, $pvN) `
      (($rows.Count -eq 1) -and ($rows[0].sq -eq "uParenlessLib.$pvN") -and ($rows[0].tq -eq "uParenlessLib.$pvN") -and ($rows[0].ek -eq 'address')) "sq=$($rows[0].sq) tid=$($rows[0].tid) tq=$($rows[0].tq) ek=$($rows[0].ek)"
  }
  # (NEG-PARAMS: `K := NextKey` with K: TKeyFunc is the routine's VALUE, so it binds.)
  # The overload-set negative stays UNBOUND: which member the source means is not
  # decidable from one bare name.
  foreach ($nc in @(@{ M = 'NEG-OVERLOAD'; N = 'Pick' })) {
    $rows = @(RefsAt (LineOf $nc.M) $nc.N | Where-Object { $_.kind -eq 'read' })
    Check ("check 4c {0}: {1} stays unbound (not decidable)" -f $nc.M, $nc.N) `
      (($rows.Count -eq 1) -and ([string]::IsNullOrEmpty([string]$rows[0].sq))) "sq=$($rows[0].sq)"
  }

  # --- check 4b: the member these reads DO name (resolver 1.8.0) -------------------
  # NEG-WITH reads the with target's FIELD, NEG-PROPERTY / NEG-PROPGETTER the
  # enclosing class's PROPERTY (D14, D16a). NEG-FIELD is an own-class FIELD,
  # bound since resolver 1.12.0 (DEC-19, owner ruled YES 2026-10-05; it stayed
  # unbound by design until then).
  $mem = @(
    @{ M = 'NEG-WITH';       N = 'NextId'; Q = 'uParenlessUse.THolder.NextId' },
    @{ M = 'NEG-FIELD';      N = 'NextId'; Q = 'uParenlessUse.THolder.NextId' },
    @{ M = 'NEG-PROPERTY';   N = 'Total';  Q = 'uParenlessUse.TCounter.Total' },
    @{ M = 'NEG-PROPGETTER'; N = 'NextId'; Q = 'uParenlessUse.TPropHolder.NextId' })
  foreach ($x in $mem) {
    $rows = @(RefsAt (LineOf $x.M) $x.N | Where-Object { $_.kind -eq 'read' })
    Check ("check 4b {0}: {1} binds the member {2}" -f $x.M, $x.N, $x.Q) (($rows.Count -eq 1) -and ($rows[0].sq -eq $x.Q)) "sq=$($rows[0].sq)"
  }

  # --- check 5: the counters ------------------------------------------------------
  # 7 bound; declines: shadowed 5 (local, proc-typed local, field, property, and
  # -- since 1.8.0 -- the with target's FIELD NextId, which the with scope now
  # identifies instead of declining on any `with`), proc-value 6 (procedural
  # var, @, procedural parameter, and the D16b/D16c three: a split argument
  # list, a qualified System.SysUtils.TFunc<T>, a Spring Func<T>; and since 1.42
  # NEG-PARAMS, `K := NextKey` into a TKeyFunc -- the single routine it names
  # needs an argument, so the read is its VALUE and binds for identity),
  # not-callable 1 (an overload set with a member needing an argument),
  # with-scope 0. 20 candidates in all.
  # 1.67 (EXT168-PIN, RES REQ-1): the 7 certain proc-value reads write an 'address' edge (GitHub #24); the
  # line counts them apart -- "7 of 20 bound as call(s), 7 address edge(s)" -- and proc-value still tallies them.
  $m = [regex]::Match($log1, 'parenless: (\d+) of (\d+) bare read\(s\) bound as call\(s\), (\d+) address edge\(s\); declined not-found (\d+), shadowed (\d+), not-callable (\d+), proc-value (\d+), with-scope (\d+), qualified (\d+), unreadable (\d+)')
  if ($m.Success) {
    $v = @(1..10 | ForEach-Object { [int]$m.Groups[$_].Value })
    Check 'check 5  parenless log line: bound 7 of 20, 7 address edge(s); not-found 0, shadowed 5, not-callable 1, proc-value 7, with-scope 0, qualified 0, unreadable 0' `
      (($v[0] -eq 7) -and ($v[1] -eq 20) -and ($v[2] -eq 7) -and ($v[3] -eq 0) -and ($v[4] -eq 5) -and ($v[5] -eq 1) -and ($v[6] -eq 7) -and ($v[7] -eq 0) -and ($v[8] -eq 0) -and ($v[9] -eq 0)) `
      ($m.Value)
  } else {
    Check 'check 5  parenless log line present' $false 'no `parenless:` line in the index output'
  }

  # --- check 7: consumer reach (run before the mutation below) ---------------------
  # find-callers --resolved emits a `certain` row per resolved edge (its "line" is
  # the SITE since C1, 2026-09-23; the caller's declaration is `caller_line`) and a `callback` row per `read`
  # of the routine's name that no call covers. So: four certain Driver rows, the
  # three parenless Driver sites NOT ALSO listed as callbacks (the double listing
  # the new edges would otherwise cause), and the genuine callback passes --
  # procedural var, procedural parameter -- still listed (positive control).
  $fc = (& { $ErrorActionPreference = 'Continue'; & $exePath query find-callers --name NextId --resolved --db $db --json 2>$null }) -join "`n"
  $fb = $fc.IndexOf('[')
  $fr = @(); if ($fb -ge 0) { $fr = @(($fc.Substring($fb) | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ }) }
  $certDriver = @($fr | Where-Object { $_.confidence -eq 'certain' -and $_.caller_qname -eq 'uParenlessUse.Driver' })
  $cbLines = @($fr | Where-Object { $_.confidence -eq 'callback' } | ForEach-Object { [int]$_.line })
  $dbl  = @(@((LineOf 'POS-ASSERT'), (LineOf 'POS-ASSIGN'), (LineOf 'POS-ARG')) | Where-Object { $cbLines -contains $_ })
  $keep = @(@((LineOf 'NEG-PROCVAR'), (LineOf 'NEG-PROCARG')) | Where-Object { $cbLines -notcontains $_ })
  Check 'check 7  find-callers --resolved NextId: 4 certain Driver rows, no parenless site double-listed as callback, real callbacks kept' `
    (($certDriver.Count -eq 4) -and ($dbl.Count -eq 0) -and ($keep.Count -eq 0)) `
    ("certain=$($certDriver.Count) doubleListed=$($dbl -join ',') lostCallbacks=$($keep -join ',')")

  # --- check 6: scoped re-index unbinds ------------------------------------------
  $txt = [IO.File]::ReadAllText($use)
  $mut = $txt.Replace("procedure Driver;`r`nvar`r`n  N: Integer;", "procedure Driver;`r`nvar`r`n  N, NextId: Integer;")
  if ($mut -eq $txt) { throw 'mutation anchor not found in uParenlessUse.pas' }
  [IO.File]::WriteAllText($use, $mut, [Text.Encoding]::ASCII)
  $log2 = (& { $ErrorActionPreference = 'Continue'; & $exePath index $scratch --db $db *>&1 | ForEach-Object { "$_" } }) -join "`n"
  $scoped = $log2 -match 'starting SCOPED pass'
  $after = @()
  foreach ($mk in 'POS-ASSERT', 'POS-ASSIGN', 'POS-ARG') {
    $after += @(RefsAt (LineOf $mk) 'NextId' | Where-Object { $_.kind -eq 'read' })
  }
  # B-28 (resolver value-read stream): the reads now bind to the shadowing LOCAL;
  # what this check guards is unchanged -- no edge and no binding to the function.
  $still = @($after | Where-Object { ($null -ne $_.tid) -or (($null -ne $_.symbol_id) -and ($_.sk -ne 'local_var')) })
  $meth  = @(RefsAt (LineOf 'POS-METHOD') 'Tick' | Where-Object { $_.kind -eq 'read' -and $null -ne $_.tid })
  Check 'check 6  SCOPED re-index: a new shadowing local unbinds the three Driver reads; POS-METHOD keeps its edge' `
    ($scoped -and ($after.Count -eq 3) -and ($still.Count -eq 0) -and ($meth.Count -eq 1)) `
    ("scoped=$scoped reads=$($after.Count) stillBound=$($still.Count) methodEdge=$($meth.Count)")
}
finally {
  Pop-Location
}

if ($script:fail) { Write-Host 'FAIL  run_parenless_call_bind'; exit 1 }
Write-Host 'PASS  run_parenless_call_bind'
exit 0
} finally {
  # D23: this run's scratch is $PID-suffixed; remove it so per-run folders do not pile up in TEMP.
  foreach ($d23 in @((Join-Path C:\TEMP "draglint_parenless_bind_$PID"))) { if (Test-Path -LiteralPath $d23) { Remove-Item -LiteralPath $d23 -Recurse -Force -ErrorAction SilentlyContinue } }
}
