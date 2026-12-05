<#
  run_nested_routine_symbols.ps1 -- a NESTED routine is a symbol, qualified by
  its enclosing routine.

  WHY (the gap, logged in stats\draglint-gaps.log as class `unsupported`)
  --------------------------------------------------------------------------------
  `drag-lint query --name EmitTagged` returns 0 exact matches for a real function
  at src\doc\DRagLint.Doc.Regions.pas:1882, because it is declared inside another
  routine. The parser has always WALKED nested routines (at RoutineDepth > 0) to
  collect their references -- that was a deliberate earlier fix -- but emitted no
  SYMBOL for them, so they are invisible to query / find-callers / the call
  resolver.

  On YADF this is not a curiosity. 4,005 unresolved call refs name no symbol
  anywhere in the index, and two of the loudest -- StartsWordCI (93 refs) and
  EndsWordCI (62) -- are nested routines.

  WHY THE QUALIFIED NAME IS THE POINT, NOT THE SYMBOL
  --------------------------------------------------------------------------------
  YADF.Layout.pas declares StartsWordCI THREE times (lines 1925, 2351, 2900),
  each local to a DIFFERENT enclosing routine, with different parameter names.
  They are three distinct routines that happen to share a name, and the compiler
  tells them apart by scope: an unqualified identifier resolves innermost-first,
  so each call site sees only its own. A flat name-keyed symbol cannot represent
  that -- only Unit.Outer.Nested can. Assertion 2 is that case, and it is the one
  that would silently "pass" under a naive implementation that emits one symbol
  and lets the second overwrite it.

  THE SAFETY PROPERTY (assertion 4)
  --------------------------------------------------------------------------------
  A nested routine is NOT public API and must never be documented by the batch
  modes. That falls out of DRagLint.Doc.Batch's existing public-surface gate
  (Section='interface'), since a nested routine is implementation-section -- but
  it falls out only if the emitted symbol carries the right Section, so it is
  asserted rather than assumed. `document --qname` deliberately bypasses that
  gate, so documenting one ON PURPOSE stays possible.

  Run from a NEUTRAL CWD (C:\TEMP), pwsh 7.
#>
[CmdletBinding()]
param([string]$Exe = '')
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
try {

$ErrorActionPreference = 'Continue'
$script:Failed = $false
function Check($n,$ok,$d=''){ Write-Host ("[{0}] {1} {2}" -f (@('FAIL','PASS')[[int]$ok]),$n,$d) -ForegroundColor (@('Red','Green')[[int]$ok]); if(-not $ok){$script:Failed=$true} }

$exePath = (Resolve-Path $Exe).Path
$scratch = Join-Path C:\TEMP "draglint_nestedsyms_$PID"
if (Test-Path $scratch) { Remove-Item $scratch -Recurse -Force }
New-Item -ItemType Directory -Path $scratch | Out-Null

function Write-Ascii([string]$Path, [string]$Body) {
  $norm = $Body -replace "`r`n", "`n" -replace "`n", "`r`n"
  [System.IO.File]::WriteAllText($Path, $norm, [System.Text.Encoding]::ASCII)
}

# TwinHost/TwinGuest each declare a nested SharedName -- the YADF StartsWordCI
# shape. OuterOne's nested Helper is called from its own body, so the ref exists
# and a resolver can later bind it.
Write-Ascii (Join-Path $scratch 'nestsyms.pas') @'
unit nestsyms;

interface

function OuterOne(const A: string): Integer;
procedure TwinHost;
procedure TwinGuest;

implementation

function OuterOne(const A: string): Integer;
var
  OuterLocal: Integer;
  ResolvedYadf: string ;

  function NestedHelper(const S: string): Integer;
  var
    NestedLocal: Integer;
    NestedOther: Boolean;
  begin
    var InlineOne: Integer := Length(S);
    for var LoopVar := 0 to 1 do NestedLocal := LoopVar;
    NestedOther := InlineOne > 0;
    Result := NestedLocal;
  end;

begin
  OuterLocal := 1;
  ResolvedYadf := A;
  Result := NestedHelper(A) + OuterLocal;
end;

procedure TwinHost;

  function SharedName(const HostArg: string): Boolean;
  var
    HostOnly: Integer;
  begin
    HostOnly := Length(HostArg);
    Result := HostOnly > 0;
  end;

begin
  if SharedName('x') then Exit;
end;

procedure TwinGuest;

  function SharedName(const GuestArg: Integer): Boolean;
  var
    GuestOnly: Integer;
  begin
    GuestOnly := GuestArg;
    Result := GuestOnly > 0;
  end;

begin
  if SharedName(1) then Exit;
end;

end.
'@

# duploc: two sibling `for var Item: T in` loops in ONE routine give two
# local_var rows under ONE qualified name with DIFFERENT signatures. The call
# resolver must not type the receiver from whichever row came first -- the
# second loop's Item.Ping would then bind to TAlpha.Ping, confidently wrong.
# OneLoop is the control: a single typed loop still resolves.
Write-Ascii (Join-Path $scratch 'duploc.pas') @'
unit duploc;

interface

type
  TAlpha = class
    procedure Ping;
  end;
  TBeta = class
    procedure Ping;
  end;
  THost = class
    FAs: TArray<TAlpha>;
    FBs: TArray<TBeta>;
    procedure TwoLoops;
    procedure OneLoop;
    procedure Late;
  end;

implementation

procedure TAlpha.Ping;
begin
end;

procedure TBeta.Ping;
begin
end;

procedure THost.TwoLoops;
begin
  for var Item: TAlpha in FAs do Item.Ping;
  for var Item: TBeta in FBs do Item.Ping;
end;

procedure THost.OneLoop;
begin
  for var Item: TAlpha in FAs do Item.Ping;
end;

procedure THost.Late;
begin
  Item.Ping;
  for var Item: TAlpha in FAs do Item.Ping;
end;

end.
'@

$db = Join-Path $scratch 'nestsyms.sqlite'

Push-Location C:\TEMP
try {
  & { $ErrorActionPreference = 'Continue'; & $exePath index $scratch --db $db --quiet 2>$null } | Out-Null
  Check 'index exits 0' ($LASTEXITCODE -eq 0)

  function Get-Rows([string]$name) {
    $j = (& { $ErrorActionPreference = 'Continue'; & $exePath query --name $name --db $db --json 2>$null }) -join "`n"
    try { return @(($j | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ }) } catch { return @() }
  }

  # --- 1. the nested routine is a symbol at all ------------------------------
  $nh = @(Get-Rows 'NestedHelper')
  Check 'NestedHelper is indexed as a symbol' ($nh.Count -ge 1) "rows=$($nh.Count)"
  if ($nh.Count -ge 1) {
    Check 'NestedHelper is qualified by its enclosing routine (nestsyms.OuterOne.NestedHelper)' `
      ($nh[0].qualified_name -match '(?i)nestsyms\.OuterOne\.NestedHelper') "qname=$($nh[0].qualified_name)"
    Check 'NestedHelper is a routine kind' ($nh[0].kind -match '(?i)function|procedure') "kind=$($nh[0].kind)"
  }

  # --- 2. THE DISCRIMINATOR: two same-named nested routines stay distinct ----
  $tw = @(Get-Rows 'SharedName')
  Check 'both SharedName routines are indexed, not collapsed into one' ($tw.Count -eq 2) "rows=$($tw.Count)"
  if ($tw.Count -eq 2) {
    $q = @($tw | ForEach-Object { $_.qualified_name }) | Sort-Object
    Check 'their qualified names name their DIFFERENT enclosing routines' `
      (($q -join '|') -match '(?i)TwinGuest\.SharedName.*TwinHost\.SharedName') "qnames=$($q -join ', ')"
  }

  # --- 3. the enclosing routines are unharmed --------------------------------
  Check 'OuterOne is still indexed exactly once' ((@(Get-Rows 'OuterOne')).Count -eq 1)

  # --- 4. SAFETY: batch documentation must not touch a nested routine --------
  # Asserted as the public-surface COUNT, not as "the name never appears": the
  # names legitimately appear in their ENCLOSING routine's `Calls:` fact, which
  # is correct output and not a documentation of the nested routine. declCount is
  # exactly what Doc.Batch's Section='interface' gate admits -- the three
  # interface decls -- so a nested routine leaking into the public surface shows
  # up here as 4, 5 or 6 and nowhere else.
  $docJson = (& { $ErrorActionPreference = 'Continue'; & $exePath document --unit (Join-Path $scratch 'nestsyms.pas') --db $db --json 2>$null }) -join "`n"
  $dc = -1; try { $dc = ([int](($docJson | ConvertFrom-Json | ForEach-Object { $_ }).declCount)) } catch { }
  Check 'document --unit public surface is still exactly the 3 interface decls' ($dc -eq 3) `
    "declCount=$dc -- a nested routine leaking into the public surface raises this"

  # `sql --json` returns {columns:[{name,type}], rows:[[...]]} -- rows are
  # POSITIONAL arrays, so each row is mapped onto columns[].name here to give
  # the assertions below named fields ($_.name, $_.qualified_name, $_.n).
  # The `,@()` / `,$out` form keeps a 0/1-element result an array.
  function Sql([string]$q) {
    $j = (& { $ErrorActionPreference = 'Continue'; & $exePath sql --db $db --query $q --json 2>$null }) -join "`n"
    if ([string]::IsNullOrWhiteSpace($j)) { return ,@() }
    try { $o = $j | ConvertFrom-Json | ForEach-Object { $_ } } catch { return ,@() }
    $cols = @($o.columns | ForEach-Object { $_.name })
    $out = @()
    foreach ($r in @($o.rows)) {
      $h = [ordered]@{}
      for ($i = 0; $i -lt $cols.Count; $i++) { $h[$cols[$i]] = @($r)[$i] }
      $out += [pscustomobject]$h
    }
    return ,$out
  }
  function LocalsOf([string]$qname) {
    return @(Sql "SELECT l.name FROM symbols l JOIN symbols r ON l.parent_id=r.id WHERE l.kind='local_var' AND r.qualified_name='$qname' ORDER BY l.name" | ForEach-Object { $_.name })
  }

  # --- 5. N1: a nested routine's classic var block is extracted ---------------
  $nl = @(LocalsOf 'nestsyms.OuterOne.NestedHelper')
  Check 'N1 NestedHelper has local_var NestedLocal, NestedOther' (($nl -contains 'NestedLocal') -and ($nl -contains 'NestedOther')) "locals=$($nl -join ',')"

  # --- 6. N2: inline var and for-var inside the nested routine ----------------
  Check 'N2 NestedHelper has inline local InlineOne' ($nl -contains 'InlineOne') "locals=$($nl -join ',')"
  Check 'N2 NestedHelper has for-var local LoopVar' ($nl -contains 'LoopVar') "locals=$($nl -join ',')"
  $qn = Sql "SELECT qualified_name FROM symbols WHERE kind='local_var' AND name='InlineOne'"
  Check 'N1/N2 qualified_name is Unit.Outer.Nested.X' (($qn.Count -eq 1) -and ($qn[0].qualified_name -eq 'nestsyms.OuterOne.NestedHelper.InlineOne')) "qn=$($qn[0].qualified_name)"

  # --- 7. N3: NO LEAK into the enclosing routine ------------------------------
  $ol = @(LocalsOf 'nestsyms.OuterOne')
  Check 'N3 OuterOne keeps exactly its own two locals' ((($ol -join ',') -eq 'OuterLocal,ResolvedYadf')) "locals=$($ol -join ',')"
  Check 'N3 OuterOne did NOT gain NestedLocal/InlineOne/LoopVar' (-not (($ol -contains 'NestedLocal') -or ($ol -contains 'InlineOne') -or ($ol -contains 'LoopVar')))

  # --- 8. N4: twins keep their OWN locals -------------------------------------
  $hl = @(LocalsOf 'nestsyms.TwinHost.SharedName')
  $gl = @(LocalsOf 'nestsyms.TwinGuest.SharedName')
  Check 'N4 TwinHost.SharedName has HostOnly only' (($hl -join ',') -eq 'HostOnly') "locals=$($hl -join ',')"
  Check 'N4 TwinGuest.SharedName has GuestOnly only' (($gl -join ',') -eq 'GuestOnly') "locals=$($gl -join ',')"

  # --- 9. N5: whitespace before the semicolon extracts ------------------------
  Check 'N5 ResolvedYadf (space before ;) is a local of OuterOne' ($ol -contains 'ResolvedYadf')

  # --- 11. D1: duplicate local QNs with DIFFERENT signatures DECLINE ----------
  # (final review #2). Both rows exist, so a resolver picking the first would
  # type line 32's receiver as TAlpha; each TwoLoops call binds to its own nearest declaration
  # (see below); a call with no preceding declaration declines.
  $dl = Sql "SELECT signature FROM symbols WHERE kind='local_var' AND qualified_name='duploc.THost.TwoLoops.Item' ORDER BY start_line"
  Check 'D1 TwoLoops has TWO local_var Item rows with distinct signatures (TAlpha, TBeta)' (($dl.Count -eq 2) -and ($dl[0].signature -eq 'TAlpha') -and ($dl[1].signature -eq 'TBeta')) "sigs=$(@($dl | ForEach-Object signature) -join ',')"
  # Since d22d73f3 a same-named local binds to the NEAREST declaration that
  # precedes the call site, so each TwoLoops call binds to ITS OWN loop's type.
  $de = Sql "SELECT r.start_line AS ln, t.qualified_name AS target FROM refs r JOIN symbols s ON s.id=r.enclosing_symbol_id JOIN call_edges e ON e.ref_id=r.id JOIN symbols t ON t.id=e.target_symbol_id WHERE r.kind='call' AND r.name_text='Ping' AND s.qualified_name='duploc.THost.TwoLoops' ORDER BY r.start_line"
  $dtg = (@($de | ForEach-Object { "$($_.ln)=$($_.target)" }) -join ',')
  Check 'D1 each TwoLoops Item.Ping binds to its OWN declaration (1st -> TAlpha.Ping, 2nd -> TBeta.Ping, distinct lines)' (($de.Count -eq 2) -and ($de[0].ln -lt $de[1].ln) -and ($de[0].target -eq 'duploc.TAlpha.Ping') -and ($de[1].target -eq 'duploc.TBeta.Ping')) "edges=$dtg"
  # Negative control: in Late the first Item.Ping precedes any Item declaration
  # and must still DECLINE; only the call after the loop declaration binds.
  $dn = Sql "SELECT r.start_line AS ln, e.target_symbol_id AS tid FROM refs r JOIN symbols s ON s.id=r.enclosing_symbol_id LEFT JOIN call_edges e ON e.ref_id=r.id WHERE r.kind='call' AND r.name_text='Ping' AND s.qualified_name='duploc.THost.Late' ORDER BY r.start_line"
  Check 'D1 negative control: Late.Item.Ping with no preceding declaration declines; the later one binds' (($dn.Count -eq 2) -and ($null -eq $dn[0].tid) -and ($null -ne $dn[1].tid)) "rows=$(@($dn | ForEach-Object { "$($_.ln):$($_.tid)" }) -join ',')"
  $dc = Sql "SELECT t.qualified_name AS target FROM refs r JOIN symbols s ON s.id=r.enclosing_symbol_id JOIN call_edges e ON e.ref_id=r.id JOIN symbols t ON t.id=e.target_symbol_id WHERE r.kind='call' AND r.name_text='Ping' AND s.qualified_name='duploc.THost.OneLoop'"
  Check 'D1 control: OneLoop Item.Ping still resolves to duploc.TAlpha.Ping (the rung is alive)' (($dc.Count -eq 1) -and ($dc[0].target -eq 'duploc.TAlpha.Ping')) "target=$($dc[0].target)"

  # --- 10. POSITIVE CONTROL: the count is exact, so a dropped local goes red ---
  $cnt = Sql "SELECT COUNT(*) AS n FROM symbols l JOIN symbols r ON l.parent_id=r.id WHERE l.kind='local_var' AND r.qualified_name='nestsyms.OuterOne.NestedHelper'"
  Check 'control: NestedHelper has exactly 4 locals (delete one from the fixture -> red)' ($cnt[0].n -eq 4) "n=$($cnt[0].n)"
} finally { Pop-Location }

if($script:Failed){ Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
} finally {
  # D23: this run's scratch is $PID-suffixed; remove it so per-run folders do not pile up in TEMP.
  foreach ($d23 in @((Join-Path C:\TEMP "draglint_nestedsyms_$PID"))) { if (Test-Path -LiteralPath $d23) { Remove-Item -LiteralPath $d23 -Recurse -Force -ErrorAction SilentlyContinue } }
}
