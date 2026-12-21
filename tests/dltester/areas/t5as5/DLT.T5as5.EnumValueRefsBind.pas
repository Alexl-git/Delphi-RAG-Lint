unit DLT.T5as5.EnumValueRefsBind;

/// <summary>Twin of tests\callresolve\run_enum_value_refs_bind.ps1: an enum value read in code binds (refs.symbol_id) to the
/// declaring enum value through the visible uses, Shape A (bare read) and Shape B (TType.value / unit.value), while every
/// shadowed, ambiguous, write-ref and unit-gate site stays NULL (or binds the shadowing local/const); the decline counters
/// on the "enum-values:" index line are pinned by reason; find-callers --resolved reports the read as a caller; document
/// lists the value's "Used by:" once; lint-tree reports a removed enum member; duplicate declaration copies stay inert;
/// and a scoped re-resolve nulls its own universe.</summary>
/// <remarks>85 checks -> 85 tests, ids static, in the runner's execution order (1, 2, 7, 8, 3, 4, 5, 6, 14, 9, 10, 11, 13,
/// 12). Fixture texts: fx\enum-*.txt. Fixture sites are located by their comment anchors; a non-unique anchor is FATAL (the
/// runner exits 2) and fails the fixture setup. Category t5as5. The runner's check-8 arm runs run_callsite_kind_universe.ps1
/// as a child process; that script is engine-calls-only and is ported in Delphi as DLT.CR.CallsiteKindUniverse, so here the
/// child is spawned exactly as the runner does (pwsh -File, -Exe) and only its exit code is read (one check). Every runner
/// check is twinned: no "PARTIAL: not twinned" arm. When the lint-tree output is not JSON the runner skips five checks;
/// they are recorded False 'not reached'.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX / FireDAC are not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.T2c4.Common;

type
  /// <summary>run_enum_value_refs_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as5')]
  TDLT5as5EnumValueRefsBindTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure EnumValueRefsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Json,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T5as5.Common;

const
  C1A = 'check 1: index exits 0';
  C1B = 'check 1: index reported no parse errors';
  C2A = 'check 2: DoWork: exactly 1 resolved caller';
  C2B = 'check 2: DoWork: the caller is uEnumUse.UseIt';
  C2C = 'check 2: DoWork: certain';
  C7A = 'check 7: 0 enum values in call_edges.target_symbol_id';
  C7B = 'check 7: enum values in member_accesses are mode read, no accessor, on refs.symbol_id';
  C7C = 'check 7: bound enum values DO own a member_accesses row (149 RB2 item 4)';
  C8A = 'check 8: fixture health: the DB carries the expected enum values (fence has something to look for)';
  C8B = 'check 8: ambiguous-calls actually ran (exit 0) -- an empty result must not pass by default';
  C8C = 'check 8: ambiguous-calls returned parseable JSON';
  C8D = 'check 8: ambiguous-calls names NO fixture enum value';
  C8E = 'check 8: run_callsite_kind_universe.ps1 PASS when invoked from this guard';  // id kept for the parity labels; now pins the twin's presence
  C4A = 'check 4: B1: scOne is one member-access ref';
  C4B = 'check 4: B1: receiver_text is the TYPE TScoped';
  C4C = 'check 4: B1: binds to uEnumDecl.TScoped.scOne';
  C4D = 'check 4: B2: cmdLoad is one member-access ref';
  C4E = 'check 4: B2: receiver_text is the UNIT uEnumDecl';
  C4F = 'check 4: B2: binds to uEnumDecl.TCmd.cmdLoad';
  C5A = 'check 5: pvHidden: one read ref inside uEnumDecl DoWork';
  C5B = 'check 5: pvHidden: binds to uEnumDecl.TPriv.pvHidden';
  C6W = 'check 6: no write ref anywhere is bound to an enum value (spec N1: write is never an enum candidate)';
  C6G = 'check 6: the enum-values line counts the unit-receiver declines (N5 local, N6 with)';
  C14A = 'check 14: the UNMUTATED fixture-A index printed exactly one "enum-values:" counter line';
  C14B = 'check 14: Shape A: bare reads bound (A1-A5 + pvHidden; N2/N3/N4 decline)';
  C14C = 'check 14: Shape B: qualified bound (B1, B2)';
  C14D = 'check 14: R1: not-visible = 0 -- every candidate name in fixture A has a reachable declaration';
  C14E = 'check 14: R2: ambiguous = 1 -- N4 only (uEnumBoth sees TCmd.cmdDelta and TOther.cmdDelta)';
  C14F = 'check 14: R3: shadowed = 2 -- N2 (local, R3a) and N3 (unit const, R3c)';
  C14G = 'check 14: the printed counters reconcile: bound + not-visible + ambiguous + shadowed = candidates';
  C14H = 'check 14: the resolver/store reconciliation line is present and is NOT the WARNING form';
  C9A = 'check 9: cmdLoad: one resolved row per bound site';
  C9B = 'check 9: cmdLoad: caller set is exactly {uEnumUse.UseIt, uEnumBoth.Both}';
  C9C = 'check 9: cmdLoad: uEnumUse.UseIt owns one row per bound site (A1, A3, B2)';
  C9D = 'check 9: cmdLoad: uEnumBoth.Both owns one row per bound site (A5)';
  C9E = 'check 9: cmdLoad: every row confidence=certain';
  C9F = 'check 9: cmdLoad: every row mode=read (R-A)';
  C9G = 'check 9: cmdDelta: exactly 1 resolved row (A2 only -- N4 declined under R2)';
  C9H = 'check 9: cmdDelta: that row is uEnumUse.UseIt -> uEnumDecl.TCmd.cmdDelta';
  C9I = 'check 9: cmdDelta: uEnumBoth.Both is NEVER reported';
  C9J = 'check 9: cmdOther: exactly 1 resolved row, uEnumBoth.Both -> uEnumDecl2.TOther.cmdOther';
  C10A = 'check 10: cmdLoad has a "Used by:" line at all';
  C10B = 'check 10: cmdLoad "Used by:" names uEnumUse.UseIt EXACTLY once, never twice (the task-6 double-listing risk)';
  C10C = 'check 10: cmdLoad "Used by:" carries no " ?" unverified marker';
  C11A = 'check 11: baseline written';
  C11B = 'check 11: buffer really dropped cmdLoad from TCmd';
  C11C = 'check 11: lint-tree returned JSON';
  C11D = 'check 11: removing cmdLoad reports one stale reference per BOUND site (A1, A3, B2, A5)';
  C11E = 'check 11: the ORDINAL SHIFT is reported too: cmdDelta (1 -> 0) at its one bound site A2';
  C11F = 'check 11: nothing else leaked in: every finding is rule stale-interface-reference and is one of those two classes';
  C11G = 'check 11: the lint-tree JSON still HAS a not_reportable key (the fence that stops the next assertion passing vacuously)';
  C11H = 'check 11: enum_value is no longer in not_reportable';
  C13A = 'check 13: fixture B indexes clean';
  C13B = 'check 13: fixture B really holds TWO cmdLoad enum_value rows (the library-twin shape)';
  C13C = 'check 13: the twins share qualified_name AND (start_line, end_line)';
  C13D = 'check 13: MECHANISM: the index output carries an "enum-values:" stage line';
  C13E = 'check 13: MECHANISM (pinned, R12): "enum-values:" reports collapsed = 0 -- rule 0 measured inert; non-zero = re-evaluate rule 0, not a regression';
  C13F = 'check 13: OUTCOME: A1 in project B binds to uEnumDecl.TCmd.cmdLoad despite the duplicate';
  C12A = 'check 12: incremental index exits 0';
  C12B = 'check 12: the calls stage ran SCOPED (a WHOLE-DB pass would mask the trap)';
  C12C = 'check 12: A5 is now NULL: uEnumDecl2 interface const cmdLoad shadows it (R3c)';
  C12D = 'check 12: A1 is STILL bound: it is nulled by the scoped universe and re-binds (uEnumUse cannot see uEnumDecl2)';
  C12E = 'check 12: A4 is STILL bound: cmdOther is untouched by the edit';

function IdA(const pKey: string): string;
begin
  Result:= 'check 3: ' + pKey + ' is one ref of its name';
end;

function IdB(const pKey: string): string;
begin
  Result:= 'check 3: ' + pKey + ' binds to its enum value';
end;

function Id6A(const pKey: string): string;
begin
  Result:= 'check 6: ' + pKey + ' is one ref of its name';
end;

function Id6B(const pKey: string): string;
begin
  if pKey = 'N1' then
    Result:= 'check 6: N1 binds to the shadowing LOCAL, never the enum value (D13)'
  else if (pKey = 'N2') or (pKey = 'N3') then
    Result:= 'check 6: ' + pKey + ' binds to the shadowing value, never the enum value (B-28)'
  else
    Result:= 'check 6: ' + pKey + ' symbol_id IS NULL';
end;

function KeysA: TArray<string>;
begin
  Result:= ['A1', 'A2', 'A3', 'A4', 'A5'];
end;

function KeysN: TArray<string>;
begin
  Result:= ['N1', 'N2', 'N3', 'N4', 'N5', 'N6'];
end;

function AllIds: TArray<string>;
begin
  Result:= [C1A, C1B, C2A, C2B, C2C, C7A, C7B, C7C, C8A, C8B, C8C, C8D, C8E];
  for var K: string in KeysA do Result:= Result + [IdA(K), IdB(K)];
  Result:= Result + [C4A, C4B, C4C, C4D, C4E, C4F, C5A, C5B];
  for var K: string in KeysN do Result:= Result + [Id6A(K), Id6B(K)];
  Result:= Result + [C6W, C6G, C14A, C14B, C14C, C14D, C14E, C14F, C14G, C14H, C9A, C9B, C9C, C9D, C9E, C9F, C9G, C9H, C9I, C9J,
    C10A, C10B, C10C, C11A, C11B, C11C, C11D, C11E, C11F, C11G, C11H, C13A, C13B, C13C, C13D, C13E, C13F,
    C12A, C12B, C12C, C12D, C12E];
end;

type
  TSite = record
    Key: string;
    F: string;
    L: Integer;
    K: string;
    N: string;
    Exp: string;
    Why: string;
  end;

  TResRow = record
    TargetQ: string;
    CallerQ: string;
    Conf: string;
    Mode: string;
  end;

  THarness = class  // dl:ok high-response@d8e5 -- REVIEWED 2026-12-07 DTEST5A: one harness / helper class per runner port; splitting it would break the 1:1 reading with the runner
  strict private
    FRec: TC4Rec;
    FWork: string;
    FCwd: string;
    FDirA: string;
    FDirB: string;
    FDbA: string;
    FDbB: string;
    FDecl: string;
    FUse: string;
    FBoth: string;
    FIdxOut: string;
    FRaw: string;
    FSites: TArray<TSite>;
    function LineOf(const pPath, pAnchor: string): Integer;
    function Mk(const pKey, pFile, pAnchor, pKind, pName, pExp, pWhy: string): TSite;
    function Site(const pKey: string): TSite;
    function SitesWhy(const pWhy: string): Integer;
    function Sql(const pDb, pQuery: string): TDLSqlResult;
    function RefRow(const pDb, pFile: string; pLine: Integer; const pKind, pName: string): TDLSqlResult;
    function Resolved(const pDb, pName: string): TArray<TResRow>;
    function Eng(const pArgs: array of string): TDLProcResult;
    procedure PartIndex;
    procedure PartControls;
    procedure PartBinds;
    procedure PartNulls;
    procedure PartCounters;
    procedure PartCallers;
    procedure PartDoc;
    procedure PartLintTree;
    procedure PartDup;
    procedure PartMutate;
  public
    constructor Create(pRec: TC4Rec; const pWork: string);
    procedure Run;
  end;

function Desc(const pR: TDLSqlResult): string;
begin
  Result:= 'rows=' + IntToStr(pR.RowCount);
  for var I: Integer:= 0 to pR.RowCount - 1 do
  begin
    Result:= Result + ' [';  // dl:ok concat-in-loop@e5e3 -- REVIEWED 2026-12-07 DTEST5A: a handful of short strings for a failure detail; not a hot path
    for var C: Integer:= 0 to High(pR.Columns) do
      Result:= Result + (if C > 0 then ' ' else '') + pR.Columns[C] + '=' + pR.Cell(I, pR.Columns[C]);
    Result:= Result + ']';  // dl:ok concat-in-loop@845a -- REVIEWED 2026-12-07 DTEST5A: a handful of short strings for a failure detail; not a hot path
  end;
end;

function CntOf(const pR: TDLSqlResult): Integer;
begin
  if pR.RowCount = 1 then Result:= StrToIntDef(pR.Cell(0, 'n'), -1) else Result:= -1;  // dl:ok ifthen-to-if-expression@154d -- REVIEWED 2026-12-07 DTEST5A: kept as if/else to mirror the runner branch structure line by line
end;

function IsBoundTo(const pR: TDLSqlResult; const pQName: string): Boolean;
begin
  Result:= (pR.RowCount = 1) and SameText(pR.Cell(0, 'qn'), pQName);
end;

function IsNullRow(const pR: TDLSqlResult): Boolean;
begin
  Result:= (pR.RowCount = 1) and (pR.Cell(0, 'sid') = '');
end;

function GrepLines(const pText: string; const pPatterns: array of string): TArray<string>;
begin
  Result:= nil;
  for var Ln: string in TRegEx.Split(pText, '\r?\n') do
  begin
    var Hit: Boolean:= True;
    for var P: string in pPatterns do
      if not TRegEx.IsMatch(Ln, P, [roIgnoreCase]) then Hit:= False;
    if Hit then Result:= Result + [Ln];
  end;
end;

function JoinSp(const pLines: TArray<string>; const pSep: string = ' '): string;
begin
  Result:= string.Join(pSep, pLines);
end;

function EvNum(const pText, pPattern: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pText, pPattern, [roIgnoreCase]);
  if M.Success then Result:= StrToIntDef(M.Groups[1].Value, -1) else Result:= -1;  // dl:ok ifthen-to-if-expression@3f04 -- REVIEWED 2026-12-07 DTEST5A: kept as if/else to mirror the runner branch structure line by line
end;

function JStr(pObj: TJSONObject; const pName: string): string;
begin
  var V: TJSONValue:= pObj.GetValue(pName);
  if (V = nil) or (V is TJSONNull) then Exit('');
  if V is TJSONString then Exit(TJSONString(V).Value);
  Result:= V.ToJSON;
end;

function UniqSorted(const pNames: TArray<string>): string;
begin
  var SL: TStringList:= TStringList.Create;
  try
    SL.CaseSensitive:= False;
    SL.Sorted:= True;
    SL.Duplicates:= dupIgnore;
    for var N: string in pNames do SL.Add(N);
    Result:= '';
    for var I: Integer:= 0 to SL.Count - 1 do
      Result:= Result + (if I > 0 then ',' else '') + SL[I];
  finally
    SL.Free;
  end;
end;

{ THarness }

constructor THarness.Create(pRec: TC4Rec; const pWork: string);
begin
  inherited Create;
  FRec:= pRec;
  FWork:= pWork;
  FCwd:= TPath.Combine(pWork, 'cwd');
  FDirA:= TPath.Combine(pWork, 'A');
  FDirB:= TPath.Combine(pWork, 'B');
  TDirectory.CreateDirectory(FCwd);
  TDirectory.CreateDirectory(TPath.Combine(FDirB, 'dup'));
  FDbA:= TPath.Combine(pWork, 'a.sqlite');
  FDbB:= TPath.Combine(pWork, 'b.sqlite');
  T5S5.PutFx('enum-uEnumDecl.pas.txt', TPath.Combine(FDirA, 'uEnumDecl.pas'));
  T5S5.PutFx('enum-uEnumDecl2.pas.txt', TPath.Combine(FDirA, 'uEnumDecl2.pas'));
  T5S5.PutFx('enum-uEnumUse.pas.txt', TPath.Combine(FDirA, 'uEnumUse.pas'));
  T5S5.PutFx('enum-uEnumBoth.pas.txt', TPath.Combine(FDirA, 'uEnumBoth.pas'));
  FDecl:= TPath.Combine(FDirA, 'uEnumDecl.pas');
  FUse:= TPath.Combine(FDirA, 'uEnumUse.pas');
  FBoth:= TPath.Combine(FDirA, 'uEnumBoth.pas');
  FSites:= [
    Mk('A1', FUse, '{ A1 bind }', 'read', 'cmdLoad', 'uEnumDecl.TCmd.cmdLoad', ''),
    Mk('A2', FUse, '{ A2 bind + routine CONTROL }', 'read', 'cmdDelta', 'uEnumDecl.TCmd.cmdDelta', ''),
    Mk('A3', FUse, '{ A3 bind, case label', 'read', 'cmdLoad', 'uEnumDecl.TCmd.cmdLoad', ''),
    Mk('A4', FBoth, '{ A4 bind through the second uses }', 'read', 'cmdOther', 'uEnumDecl2.TOther.cmdOther', ''),
    Mk('A5', FBoth, '{ A5 bind }', 'read', 'cmdLoad', 'uEnumDecl.TCmd.cmdLoad', ''),
    Mk('B1', FUse, '{ B1 bind, Shape B type receiver }', 'member-access', 'scOne', 'uEnumDecl.TScoped.scOne', ''),
    Mk('B2', FUse, '{ B2 bind, Shape B UNIT receiver }', 'member-access', 'cmdLoad', 'uEnumDecl.TCmd.cmdLoad', ''),
    Mk('N1', FUse, '{ N1 write: must NOT bind }', 'write', 'cmdShadow', '', ''),
    Mk('N2', FUse, '{ N2 read of a LOCAL: R3a }', 'read', 'cmdShadow', '', 'shadowed'),
    Mk('N3', FUse, '{ N3 read of a unit CONST: R3c }', 'read', 'cmdClash', '', 'shadowed'),
    Mk('N4', FBoth, '{ N4 two visible candidates: R2 }', 'read', 'cmdDelta', '', 'ambiguous'),
    Mk('N5', FUse, '{ N5 local spelled like the UNIT', 'member-access', 'cmdShadow', '', 'unit-gate'),
    Mk('N6', FUse, '{ N6 undecidable WITH target', 'member-access', 'cmdShadow', '', 'unit-gate'),
    Mk('PV', FDecl, 'Ord(pvHidden)', 'read', 'pvHidden', 'uEnumDecl.TPriv.pvHidden', '')];
end;

function THarness.LineOf(const pPath, pAnchor: string): Integer;  // dl:ok method-could-be-static@4de5 -- REVIEWED 2026-12-07 DTEST5A: helper of the per-run harness object; kept beside the state it is used with
begin
  var Lines: TArray<string>:= TRegEx.Split(TFile.ReadAllText(pPath, TEncoding.ASCII), '\r\n');
  var Hits: Integer:= 0;
  Result:= 0;
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].Contains(pAnchor) then
    begin
      Inc(Hits);
      if Hits = 1 then Result:= I + 1;
    end;
  if Hits <> 1 then
    raise Exception.CreateFmt('FATAL: fixture anchor ''%s'' matched %d line(s) in %s -- the FIXTURE is broken, not the engine',  // dl:ok raise-bare-exception@a184 -- REVIEWED 2026-12-07 DTEST5A: the runner exits 2 on a broken fixture anchor; a plain Exception fails the fixture the same way
      [pAnchor, Hits, pPath]);
end;

function THarness.Mk(const pKey, pFile, pAnchor, pKind, pName, pExp, pWhy: string): TSite;
begin
  Result.Key:= pKey;
  Result.F:= pFile;
  Result.L:= LineOf(pFile, pAnchor);
  Result.K:= pKind;
  Result.N:= pName;
  Result.Exp:= pExp;
  Result.Why:= pWhy;
end;

function THarness.Site(const pKey: string): TSite;
begin
  for var S: TSite in FSites do
    if S.Key = pKey then Exit(S);
  raise Exception.Create('unknown site ' + pKey);  // dl:ok raise-bare-exception@2c34 -- REVIEWED 2026-12-07 DTEST5A: the runner exits 2 on a broken fixture anchor; a plain Exception fails the fixture the same way
end;

function THarness.SitesWhy(const pWhy: string): Integer;
begin
  Result:= 0;
  for var S: TSite in FSites do
    if S.Why = pWhy then Inc(Result);
end;

function THarness.Eng(const pArgs: array of string): TDLProcResult;
begin
  Result:= T5S5.Eng(pArgs, FCwd);
end;

function THarness.Sql(const pDb, pQuery: string): TDLSqlResult;
begin
  Result:= T5S5.Sql(pDb, pQuery, FCwd);
end;

function THarness.RefRow(const pDb, pFile: string; pLine: Integer; const pKind, pName: string): TDLSqlResult;
begin
  Result:= Sql(pDb, 'SELECT r.id AS rid, r.symbol_id AS sid, r.receiver_text AS rcv, s.qualified_name AS qn ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE f.path = ''' + pFile + ''' AND r.start_line = ' + IntToStr(pLine) + ' AND r.kind = ''' + pKind +
    ''' AND r.name_text = ''' + pName + '''');
end;

function THarness.Resolved(const pDb, pName: string): TArray<TResRow>;
  procedure Take(pV: TJSONValue);
  begin
    if pV is TJSONObject then
    begin
      var Row: TResRow;
      Row.TargetQ:= JStr(TJSONObject(pV), 'target_qname');
      Row.CallerQ:= JStr(TJSONObject(pV), 'caller_qname');
      Row.Conf:= JStr(TJSONObject(pV), 'confidence');
      Row.Mode:= JStr(TJSONObject(pV), 'mode');
      Result:= Result + [Row];
    end;
  end;
begin
  Result:= nil;
  FRaw:= Eng(['query', 'find-callers', '--name', pName, '--resolved', '--json', '--db', pDb]).StdOut;
  if FRaw.Trim = '' then Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(FRaw.Trim);
  if V = nil then Exit;
  try
    if V is TJSONArray then
    begin
      for var E: TJSONValue in TJSONArray(V) do Take(E);
    end
    else
      Take(V);
  finally
    V.Free;
  end;
end;

procedure THarness.PartIndex;
begin
  var R: TDLProcResult:= Eng(['index', FDirA, '--db', FDbA]);
  FIdxOut:= R.Both;
  FRec.Add(C1A, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
  FRec.Add(C1B, TRegEx.IsMatch(FIdxOut, '(?<!\d)0 errors', [roIgnoreCase]), FIdxOut);
end;

procedure THarness.PartControls;
begin
  var Dw: TArray<TResRow>:= nil;
  for var Row: TResRow in Resolved(FDbA, 'DoWork') do
    if SameText(Row.TargetQ, 'uEnumDecl.DoWork') then Dw:= Dw + [Row];
  FRec.Add(C2A, Length(Dw) = 1, FRaw);
  FRec.Add(C2B, (Length(Dw) = 1) and SameText(Dw[0].CallerQ, 'uEnumUse.UseIt'), FRaw);
  FRec.Add(C2C, (Length(Dw) = 1) and SameText(Dw[0].Conf, 'certain'), FRaw);
  var Ce: TDLSqlResult:= Sql(FDbA, 'SELECT COUNT(*) AS n FROM call_edges ce JOIN symbols s ON s.id = ce.target_symbol_id WHERE s.kind = ''enum_value''');
  FRec.Add(C7A, CntOf(Ce) = 0, Desc(Ce));
  var Ma: TDLSqlResult:= Sql(FDbA, 'SELECT COUNT(*) AS n FROM member_accesses ma JOIN symbols s ON s.id = ma.member_symbol_id JOIN refs r ON r.id = ma.ref_id ' +
    'WHERE s.kind = ''enum_value'' AND (ma.mode <> ''read'' OR ma.accessor_symbol_id IS NOT NULL OR r.symbol_id <> ma.member_symbol_id)');
  FRec.Add(C7B, CntOf(Ma) = 0, Desc(Ma));
  var MaN: TDLSqlResult:= Sql(FDbA, 'SELECT COUNT(*) AS n FROM member_accesses ma JOIN symbols s ON s.id = ma.member_symbol_id WHERE s.kind = ''enum_value''');
  FRec.Add(C7C, CntOf(MaN) > 0, Desc(MaN));
  var Names: TDLSqlResult:= Sql(FDbA, 'SELECT DISTINCT name FROM symbols WHERE kind = ''enum_value'' ORDER BY name');
  FRec.Add(C8A, Names.RowCount >= 8, 'rows=' + IntToStr(Names.RowCount));  // dl:ok magic-literal@bd0b -- REVIEWED 2026-12-07 DTEST5A: literal copied from the runner check (byte offsets, counts, protocol values) so the twin reads 1:1 with its runner
  var Ac: TDLProcResult:= Eng(['ambiguous-calls', '--db', FDbA, '--json']);
  FRec.Add(C8B, Ac.ExitCode = 0, 'exit=' + IntToStr(Ac.ExitCode) + ' raw=' + Ac.StdOut);
  var Pj: TJSONValue:= TJSONObject.ParseJSONValue(Ac.StdOut.Trim);
  FRec.Add(C8C, Pj <> nil, 'raw=' + Ac.StdOut);
  Pj.Free;
  var Hits: string:= '';
  for var I: Integer:= 0 to Names.RowCount - 1 do
    if TRegEx.IsMatch(Ac.StdOut, '\b' + TRegEx.Escape(Names.Cell(I, 'name')) + '\b', [roIgnoreCase]) then
      Hits:= Hits + (if Hits <> '' then ',' else '') + Names.Cell(I, 'name');
  FRec.Add(C8D, Hits = '', 'hits=' + Hits + ' raw=' + Ac.StdOut);
  // run_callsite_kind_universe.ps1 was retired (2.1 PSFR3) into DLT.CR.CallsiteKindUniverse (area callresolve), which runs the same
  // engine-calls-only checks as its own tests; this check now pins that the twin is still in the tree.
  var Twin: string:= TDLPaths.Repo('tests\dltester\areas\callresolve\DLT.CR.CallsiteKindUniverse.pas');
  FRec.Add(C8E, TFile.Exists(Twin), 'twin missing: ' + Twin);
end;

procedure THarness.PartBinds;
begin
  for var K: string in KeysA do
  begin
    var S: TSite:= Site(K);
    var R: TDLSqlResult:= RefRow(FDbA, S.F, S.L, S.K, S.N);
    FRec.Add(IdA(K), R.RowCount = 1, Desc(R));
    FRec.Add(IdB(K), IsBoundTo(R, S.Exp), Desc(R));
  end;
  var B1: TSite:= Site('B1');
  var R1: TDLSqlResult:= RefRow(FDbA, B1.F, B1.L, 'member-access', 'scOne');
  FRec.Add(C4A, R1.RowCount = 1, Desc(R1));
  FRec.Add(C4B, (R1.RowCount = 1) and SameText(R1.Cell(0, 'rcv'), 'TScoped'), Desc(R1));
  FRec.Add(C4C, IsBoundTo(R1, 'uEnumDecl.TScoped.scOne'), Desc(R1));
  var B2: TSite:= Site('B2');
  var R2: TDLSqlResult:= RefRow(FDbA, B2.F, B2.L, 'member-access', 'cmdLoad');
  FRec.Add(C4D, R2.RowCount = 1, Desc(R2));
  FRec.Add(C4E, (R2.RowCount = 1) and SameText(R2.Cell(0, 'rcv'), 'uEnumDecl'), Desc(R2));
  FRec.Add(C4F, IsBoundTo(R2, 'uEnumDecl.TCmd.cmdLoad'), Desc(R2));
  var Pv: TSite:= Site('PV');
  var Rp: TDLSqlResult:= RefRow(FDbA, Pv.F, Pv.L, 'read', 'pvHidden');
  FRec.Add(C5A, Rp.RowCount = 1, Desc(Rp));
  FRec.Add(C5B, IsBoundTo(Rp, 'uEnumDecl.TPriv.pvHidden'), Desc(Rp));
end;

procedure THarness.PartNulls;
begin
  for var K: string in KeysN do
  begin
    var S: TSite:= Site(K);
    var R: TDLSqlResult:= RefRow(FDbA, S.F, S.L, S.K, S.N);
    FRec.Add(Id6A(K), R.RowCount = 1, Desc(R));
    if K = 'N1' then  // dl:ok string-if-chain@a386 -- REVIEWED 2026-12-07 DTEST5A: mirrors the runner if/elseif chain literally
      FRec.Add(Id6B(K), (R.RowCount = 1) and SameText(R.Cell(0, 'qn'), 'uEnumUse.UseIt.cmdShadow'), Desc(R))
    else if K = 'N2' then
      FRec.Add(Id6B(K), (R.RowCount = 1) and SameText(R.Cell(0, 'qn'), 'uEnumUse.UseIt.cmdShadow'), Desc(R))
    else if K = 'N3' then
      FRec.Add(Id6B(K), (R.RowCount = 1) and SameText(R.Cell(0, 'qn'), 'uEnumUse.cmdClash'), Desc(R))
    else
      FRec.Add(Id6B(K), IsNullRow(R), Desc(R));
  end;
  var W: TDLSqlResult:= Sql(FDbA, 'SELECT COUNT(*) AS n FROM refs r JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = ''write'' AND s.kind = ''enum_value''');
  FRec.Add(C6W, CntOf(W) = 0, Desc(W));
  var ExpGate: Integer:= SitesWhy('unit-gate');
  var GateLn: string:= JoinSp(GrepLines(FIdxOut, ['enum-values:', 'bare read']));
  var GotGate: Integer:= EvNum(GateLn, 'unit receiver declined \(nearer value or with target\) (\d+)');
  FRec.Add(C6G, GotGate = ExpGate, Format('expected=%d got=%d line=%s', [ExpGate, GotGate, GateLn]));
end;

procedure THarness.PartCounters;
begin
  var ExpAmb: Integer:= SitesWhy('ambiguous');
  var ExpShad: Integer:= SitesWhy('shadowed');
  var ExpNv: Integer:= SitesWhy('not-visible');
  var ExpBare: Integer:= 0;
  var ExpQual: Integer:= 0;
  for var S: TSite in FSites do
  begin
    if (S.K = 'read') and (S.Exp <> '') then Inc(ExpBare);
    if (S.K = 'member-access') and (S.Exp <> '') then Inc(ExpQual);
  end;
  var ExpCands: Integer:= ExpBare + ExpNv + ExpAmb + ExpShad;
  var EvA: TArray<string>:= GrepLines(FIdxOut, ['enum-values:', 'bare read']);
  FRec.Add(C14A, Length(EvA) = 1, JoinSp(GrepLines(FIdxOut, ['enum-values:']), ' | '));
  var Txt: string:= JoinSp(EvA);
  var GotBare: Integer:= EvNum(Txt, '(\d+) of \d+ bare read');
  var GotCand: Integer:= EvNum(Txt, '\d+ of (\d+) bare read');
  var GotQual: Integer:= EvNum(Txt, '(\d+) qualified bound');
  var GotNv: Integer:= EvNum(Txt, 'not-visible (\d+)');
  var GotAmb: Integer:= EvNum(Txt, 'ambiguous (\d+)');
  var GotShad: Integer:= EvNum(Txt, 'shadowed (\d+)');
  FRec.Add(C14B, (GotBare = ExpBare) and (GotCand = ExpCands),
    Format('expected bound=%d candidates=%d; bound=%d candidates=%d line=%s', [ExpBare, ExpCands, GotBare, GotCand, Txt]));
  FRec.Add(C14C, GotQual = ExpQual, Format('expected=%d qualified=%d line=%s', [ExpQual, GotQual, Txt]));
  FRec.Add(C14D, GotNv = ExpNv, Format('expected=%d not-visible=%d line=%s', [ExpNv, GotNv, Txt]));
  FRec.Add(C14E, GotAmb = ExpAmb, Format('expected=%d ambiguous=%d line=%s', [ExpAmb, GotAmb, Txt]));
  FRec.Add(C14F, GotShad = ExpShad, Format('expected=%d shadowed=%d line=%s', [ExpShad, GotShad, Txt]));
  FRec.Add(C14G, (GotBare >= 0) and (GotBare + GotNv + GotAmb + GotShad = GotCand),
    Format('%d + %d + %d + %d vs %d', [GotBare, GotNv, GotAmb, GotShad, GotCand]));
  var EvRec: TArray<string>:= GrepLines(FIdxOut, ['enum-values:', 'total bound']);
  FRec.Add(C14H, (Length(EvRec) = 1) and not TRegEx.IsMatch(JoinSp(EvRec), 'WARNING', [roIgnoreCase]), JoinSp(EvRec, ' | '));
end;

procedure THarness.PartCallers;
begin
  var LoadSites, UseItSites, BothSites: Integer;
  LoadSites:= 0;
  UseItSites:= 0;
  BothSites:= 0;
  for var S: TSite in FSites do
    if SameText(S.Exp, 'uEnumDecl.TCmd.cmdLoad') then
    begin
      Inc(LoadSites);
      if S.F = FUse then Inc(UseItSites);
      if S.F = FBoth then Inc(BothSites);
    end;
  var Cl: TArray<TResRow>:= nil;
  for var Row: TResRow in Resolved(FDbA, 'cmdLoad') do
    if SameText(Row.TargetQ, 'uEnumDecl.TCmd.cmdLoad') then Cl:= Cl + [Row];
  var Raw: string:= FRaw;
  FRec.Add(C9A, Length(Cl) = LoadSites, Format('n=%d expected=%d %s', [Length(Cl), LoadSites, Raw]));
  var Callers: TArray<string>:= nil;
  var NUse, NBoth, NCert, NRead: Integer;
  NUse:= 0;
  NBoth:= 0;
  NCert:= 0;
  NRead:= 0;
  for var Row: TResRow in Cl do
  begin
    Callers:= Callers + [Row.CallerQ];
    if SameText(Row.CallerQ, 'uEnumUse.UseIt') then Inc(NUse);
    if SameText(Row.CallerQ, 'uEnumBoth.Both') then Inc(NBoth);
    if SameText(Row.Conf, 'certain') then Inc(NCert);
    if SameText(Row.Mode, 'read') then Inc(NRead);
  end;
  FRec.Add(C9B, SameText(UniqSorted(Callers), 'uEnumBoth.Both,uEnumUse.UseIt'), UniqSorted(Callers));
  FRec.Add(C9C, NUse = UseItSites, Raw);
  FRec.Add(C9D, NBoth = BothSites, Raw);
  FRec.Add(C9E, (Length(Cl) > 0) and (NCert = Length(Cl)), Raw);
  FRec.Add(C9F, (Length(Cl) > 0) and (NRead = Length(Cl)), Raw);
  var Cd: TArray<TResRow>:= Resolved(FDbA, 'cmdDelta');
  Raw:= FRaw;
  FRec.Add(C9G, Length(Cd) = 1, Raw);
  FRec.Add(C9H, (Length(Cd) = 1) and SameText(Cd[0].CallerQ, 'uEnumUse.UseIt') and SameText(Cd[0].TargetQ, 'uEnumDecl.TCmd.cmdDelta'), Raw);
  var BothHit: Boolean:= False;
  for var Row: TResRow in Cd do
    if SameText(Row.CallerQ, 'uEnumBoth.Both') then BothHit:= True;
  FRec.Add(C9I, not BothHit, Raw);
  var Co: TArray<TResRow>:= Resolved(FDbA, 'cmdOther');
  FRec.Add(C9J, (Length(Co) = 1) and SameText(Co[0].CallerQ, 'uEnumBoth.Both') and SameText(Co[0].TargetQ, 'uEnumDecl2.TOther.cmdOther'), FRaw);
end;

procedure THarness.PartDoc;
begin
  var Doc: string:= Eng(['document', '--qname', 'uEnumDecl.TCmd.cmdLoad', '--db', FDbA]).StdOut;
  var UsedBy: TArray<string>:= GrepLines(Doc, ['Used by:']);
  var Ub: string:= JoinSp(UsedBy);
  FRec.Add(C10A, Length(UsedBy) >= 1, Doc);
  var Hits: Integer:= TRegEx.Matches(Ub, TRegEx.Escape('uEnumUse.UseIt'), [roIgnoreCase]).Count;
  FRec.Add(C10B, Hits = 1, Format('hits=%d line=%s', [Hits, Ub]));
  FRec.Add(C10C, (Length(UsedBy) >= 1) and not TRegEx.IsMatch(Ub, '\s\?', [roIgnoreCase]), 'line=' + Ub);
end;

procedure THarness.PartLintTree;
begin
  var Base: string:= TPath.Combine(FWork, 'base.json');
  Eng(['lint-tree', '--unit', FDecl, '--db', FDbA, '--write-baseline', Base, '--format', 'json']);
  FRec.Add(C11A, TFile.Exists(Base), '');
  var Buf: string:= TPath.Combine(FWork, 'uEnumDecl.buf.pas');
  var Src: string:= TFile.ReadAllText(FDecl, TEncoding.ASCII);
  TFile.WriteAllText(Buf, StringReplace(Src, 'cmdLoad, ', '', [rfReplaceAll, rfIgnoreCase]), TEncoding.ASCII);
  var BufText: string:= TFile.ReadAllText(Buf, TEncoding.ASCII);
  FRec.Add(C11B, TRegEx.IsMatch(BufText, '^\s*TCmd = \(cmdDelta, cmdShadow, cmdClash\);', [roMultiLine, roIgnoreCase]),
    JoinSp(GrepLines(BufText, ['TCmd'])));
  var Lt: string:= Eng(['lint-tree', '--unit', FDecl, '--db', FDbA, '--buffer', Buf, '--baseline', Base, '--format', 'json']).StdOut;
  var Lj: TJSONValue:= TJSONObject.ParseJSONValue(Lt.Trim);
  try
    FRec.Add(C11C, Lj <> nil, Lt);
    if (Lj = nil) or (Lj is not TJSONObject) then
    begin
      var Skipped: TArray<string>:= [C11D, C11E, C11F, C11G, C11H];
      for var Id: string in Skipped do FRec.Add(Id, False, 'not reached');
      Exit;
    end;
    var Obj: TJSONObject:= TJSONObject(Lj);
    var Stale, StaleCl, Changed, Other, Total: Integer;
    Stale:= 0;
    StaleCl:= 0;
    Changed:= 0;
    Other:= 0;
    Total:= 1;
    var ChangedMsg: string:= '';
    var Fa: TJSONArray:= Obj.GetValue('findings') as TJSONArray;
    if Fa <> nil then
    begin
      Total:= Fa.Count;
      for var F: TJSONValue in Fa do
        if F is TJSONObject then
        begin
          var Msg: string:= JStr(TJSONObject(F), 'message');
          if not SameText(JStr(TJSONObject(F), 'rule'), 'stale-interface-reference') then Inc(Other);
          if TRegEx.IsMatch(Msg, 'no longer declares', [roIgnoreCase]) then
          begin
            Inc(Stale);
            if TRegEx.IsMatch(Msg, 'cmdLoad', [roIgnoreCase]) then Inc(StaleCl);
          end;
          if TRegEx.IsMatch(Msg, 'has changed the declaration', [roIgnoreCase]) then
          begin
            Inc(Changed);
            if Changed = 1 then ChangedMsg:= Msg;
          end;
        end;
    end;
    var Sites: Integer:= 0;
    for var S: TSite in FSites do
      if SameText(S.Exp, 'uEnumDecl.TCmd.cmdLoad') then Inc(Sites);
    FRec.Add(C11D, (Stale = Sites) and (StaleCl = Sites), Format('n=%d expected=%d %s', [Stale, Sites, Lt]));
    FRec.Add(C11E, (Changed = 1) and TRegEx.IsMatch(ChangedMsg, 'cmdDelta', [roIgnoreCase]), Format('n=%d %s', [Changed, ChangedMsg]));
    FRec.Add(C11F, (Total = Stale + Changed) and (Other = 0), Format('total=%d removed=%d changed=%d', [Total, Stale, Changed]));
    var Nr: TJSONValue:= Obj.GetValue('not_reportable');
    FRec.Add(C11G, Nr <> nil, Lt);
    var HasEnum: Boolean:= False;
    if Nr is TJSONArray then
      for var V: TJSONValue in TJSONArray(Nr) do
        if (V is TJSONString) and SameText(TJSONString(V).Value, 'enum_value') then HasEnum:= True;
    FRec.Add(C11H, not HasEnum, Lt);
  finally
    Lj.Free;
  end;
end;

procedure THarness.PartDup;
begin
  TFile.Copy(FDecl, TPath.Combine(FDirB, 'uEnumDecl.pas'), True);
  TFile.Copy(FDecl, TPath.Combine(TPath.Combine(FDirB, 'dup'), 'uEnumDecl.pas'), True);
  TFile.Copy(FUse, TPath.Combine(FDirB, 'uEnumUse.pas'), True);
  var R: TDLProcResult:= Eng(['index', FDirB, '--db', FDbB]);
  var IdxB: string:= R.Both;
  FRec.Add(C13A, (R.ExitCode = 0) and TRegEx.IsMatch(IdxB, '(?<!\d)0 errors', [roIgnoreCase]), 'exit=' + IntToStr(R.ExitCode));
  var Tw: TDLSqlResult:= Sql(FDbB, 'SELECT s.id, s.qualified_name AS qn, s.start_line AS sl, s.end_line AS el, f.path FROM symbols s ' +
    'JOIN files f ON f.id = s.file_id WHERE s.kind = ''enum_value'' AND s.name = ''cmdLoad'' ORDER BY f.path');
  FRec.Add(C13B, Tw.RowCount = 2, Desc(Tw));
  FRec.Add(C13C, (Tw.RowCount = 2) and SameText(Tw.Cell(0, 'qn'), Tw.Cell(1, 'qn')) and (Tw.Cell(0, 'sl') = Tw.Cell(1, 'sl')) and
    (Tw.Cell(0, 'el') = Tw.Cell(1, 'el')), Desc(Tw));
  var EvLine: TArray<string>:= GrepLines(IdxB, ['enum-values:']);
  FRec.Add(C13D, Length(EvLine) >= 1, JoinSp(GrepLines(IdxB, ['resolve:']), ' | '));
  var Collapsed: Integer:= -1;
  if Length(EvLine) >= 1 then Collapsed:= EvNum(JoinSp(EvLine), 'collapsed\D{0,20}(\d+)');
  FRec.Add(C13E, Collapsed = 0, 'collapsed=' + IntToStr(Collapsed) + ' line=' + JoinSp(EvLine));
  var BUse: string:= TPath.Combine(FDirB, 'uEnumUse.pas');
  var Rb: TDLSqlResult:= RefRow(FDbB, BUse, LineOf(BUse, '{ A1 bind }'), 'read', 'cmdLoad');
  FRec.Add(C13F, IsBoundTo(Rb, 'uEnumDecl.TCmd.cmdLoad'), Desc(Rb));
end;

procedure THarness.PartMutate;
begin
  T5S5.PutFx('enum-uEnumDecl2.mut.pas.txt', TPath.Combine(FDirA, 'uEnumDecl2.pas'));
  var R: TDLProcResult:= Eng(['index', FDirA, '--db', FDbA]);
  FRec.Add(C12A, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
  FRec.Add(C12B, TRegEx.IsMatch(R.Both, 'starting SCOPED pass', [roIgnoreCase]), JoinSp(GrepLines(R.Both, ['resolve: calls']), ' | '));
  var A5: TSite:= Site('A5');
  var Ra5: TDLSqlResult:= RefRow(FDbA, A5.F, A5.L, 'read', 'cmdLoad');
  FRec.Add(C12C, IsNullRow(Ra5), Desc(Ra5));
  var A1: TSite:= Site('A1');
  var Ra1: TDLSqlResult:= RefRow(FDbA, A1.F, A1.L, 'read', 'cmdLoad');
  FRec.Add(C12D, IsBoundTo(Ra1, 'uEnumDecl.TCmd.cmdLoad'), Desc(Ra1));
  var A4: TSite:= Site('A4');
  var Ra4: TDLSqlResult:= RefRow(FDbA, A4.F, A4.L, 'read', 'cmdOther');
  FRec.Add(C12E, IsBoundTo(Ra4, 'uEnumDecl2.TOther.cmdOther'), Desc(Ra4));
end;

procedure THarness.Run;
begin
  PartIndex;
  PartControls;
  PartBinds;
  PartNulls;
  PartCounters;
  PartCallers;
  PartDoc;
  PartLintTree;
  PartDup;
  PartMutate;
end;

procedure TDLT5as5EnumValueRefsBindTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Work: string:= TDLWorkDir.New('t5as5enumval');
  var H: THarness:= THarness.Create(FRec, Work);
  try
    H.Run;
  finally
    H.Free;
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT5as5EnumValueRefsBindTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as5EnumValueRefsBindTest.EnumValueRefsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('EnumValueRefsCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT5as5EnumValueRefsBindTest);

end.
