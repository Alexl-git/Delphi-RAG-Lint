unit DLT.V169alias.Alias2;

/// <summary>1.69 EXT169-ALIAS2: the three contract checks READ169-ALIAS asked of the alias facts for
/// G-66 slice 2 (C:\TEMP\claude\lanes\v169\READ169-ALIAS\ALIAS2-REQUEST.md, X-R1..X-R3), on
/// tests\fixtures\v169\alias\uAlias2.pas.</summary>
/// <remarks>X-R1 and X-R2 are white box through TAliasFacts.CollectTree (no DB, inproc and exe engine
/// mode alike). X-R3 is black box: the fixture is indexed by the engine under test
/// (DLTESTER_ENGINE_EXE) into a scratch DB and the alloc slot rows are joined to refs + call_edges
/// exactly as the reader joins them. P2 is the positive control of X-R2 (the fixture's Self routines
/// were collected at all), so "no row for SetCmd" cannot pass on an empty collection.
/// Category v169alias.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Core.Model,
  DRagLint.Index.AliasFacts;

type
  /// <summary>recv on method-call-only obj sets, Self escapes, alloc position at the ctor leaf.</summary>
  [TestFixture]
  [Category('v169alias')]
  TDLV169Alias2Test = class
  strict private
    FRows: TArray<TAliasRoutineRows>;
    function Routine(const pName: string): TAliasRoutineRows;
    function SetOf(const pKind, pName: string): Integer;
    function HasAlloc(pSet: Integer): Boolean;
    function Recv(const pCallee: string; pLine, pSet: Integer): Integer;
    function Escapes(const pRoutine: string): Integer;
    function Dump(const pRoutine: string): string;
  public
    /// <summary>Parses the fixture once and collects every routine.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>P2: the seam sees the 8 routine bodies of uAlias2 (ctor, 5 methods, Run, TwoInstances).</summary>
    [Test] procedure P2_EightRoutines;
    /// <summary>X-R1: TwoInstances -- K1 and K2 in two distinct sets, each with an alloc slot; one recv
    /// row (via obj, arg_index -1, at the member leaf) for K1.SetCmd@79, K2.SetCmd@80 and K2.GetCmd@81,
    /// each in its receiver's set.</summary>
    [Test] procedure XR1_RecvOnMethodCallOnlySets;
    /// <summary>X-R2: one depth-0 'self' / -1 'escapes' row each in Register (arg:Add:0), AttachTo
    /// (field:FKeeper) and Me (result, beside returns result); none in SetCmd.</summary>
    [Test] procedure XR2_SelfEscapes;
    /// <summary>X-R3 (white box): the alloc slot of `TKeeper.Create`@77 sits at the `Create` leaf, col 16.</summary>
    [Test] procedure XR3_AllocAtCreateLeaf;
    /// <summary>X-R3 (black box): every alloc slot of TwoInstances joins on (file, line, col) to a refs row
    /// whose call_edges row targets the constructor TKeeper.Create.</summary>
    [Test] procedure XR3_AllocJoinsCtorCallEdge;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Diagnostics.ParseCache,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T4f.Common,
  DLT.T4fs16.H2Common;

const
  UNIT_NAME = 'uAlias2';
  FIXTURE = 'tests\fixtures\v169\alias\uAlias2.pas';
  ROUTINES = 8;
  R_TWO = 'uAlias2.TwoInstances';
  R_REGISTER = 'uAlias2.TKeeper.Register';
  R_ATTACH = 'uAlias2.TKeeper.AttachTo';
  R_ME = 'uAlias2.TKeeper.Me';
  R_SETCMD = 'uAlias2.TKeeper.SetCmd';
  CALLEE_SET = 'SetCmd';
  CALLEE_GET = 'GetCmd';
  LINE_ALLOC1 = 77;
  LINE_SET1 = 79;
  LINE_SET2 = 80;
  LINE_GET2 = 81;
  COL_CREATE = 16;
  COL_SET1 = 6;
  ALLOCS_TWO = 2;
  NO_ARG = -1;

procedure TDLV169Alias2Test.SetupFixture;
var
  PF: TParsedFile;
begin
  PF:= TAstParseCache.Get(TDLPaths.Repo(FIXTURE));
  Assert.IsTrue(PF.Tree <> nil, 'fixture did not parse: ' + FIXTURE);
  FRows:= TAliasFacts.CollectTree(PF.Tree.RootNode, PF.Src, UNIT_NAME);
end;

function TDLV169Alias2Test.Routine(const pName: string): TAliasRoutineRows;
var
  R: TAliasRoutineRows;
begin
  for R in FRows do
    if R.QualifiedName = pName then Exit(R);
  Result:= Default(TAliasRoutineRows);
end;

function TDLV169Alias2Test.SetOf(const pKind, pName: string): Integer;
var
  S: TAliasSlotRow;
  Hits: Integer;
begin
  Result:= -1;
  Hits:= 0;
  for S in Routine(R_TWO).Slots do
    if (S.SlotKind = pKind) and (S.SlotName = pName) then
    begin
      Inc(Hits);
      Result:= S.SetNo;
    end;
  if Hits <> 1 then Result:= -1;
end;

function TDLV169Alias2Test.HasAlloc(pSet: Integer): Boolean;
var
  S: TAliasSlotRow;
begin
  Result:= False;
  for S in Routine(R_TWO).Slots do
    if (S.SetNo = pSet) and (S.SlotKind = ALIAS_SLOT_ALLOC) then Exit(True);
end;

{ The number of recv rows of TwoInstances for pCallee on pLine in set pSet, via obj, no argument index. }
function TDLV169Alias2Test.Recv(const pCallee: string; pLine, pSet: Integer): Integer;
var
  E: TAliasEventRow;
begin
  Result:= 0;
  for E in Routine(R_TWO).Events do
  begin
    var Site: Boolean:= (E.Callee = pCallee) and (E.Line = pLine) and (E.SetNo = pSet);
    if Site and (E.EvKind = ALIAS_EV_RECV) and (E.ViaKind = ALIAS_REF_OBJ) and (E.ArgIndex = NO_ARG) then Inc(Result);
  end;
end;

function TDLV169Alias2Test.Escapes(const pRoutine: string): Integer;
var
  M: TAliasSummaryRow;
begin
  Result:= 0;
  for M in Routine(pRoutine).Summaries do
    if (M.SlotKind = ALIAS_SLOT_SELF) and (M.SlotIndex = NO_ARG) and (M.Effect = ALIAS_EFF_ESCAPES)
      and (M.Depth = 0) then Inc(Result);
end;

function TDLV169Alias2Test.Dump(const pRoutine: string): string;
var
  R: TAliasRoutineRows;
  S: TAliasSlotRow;
  E: TAliasEventRow;
  M: TAliasSummaryRow;
begin
  R:= Routine(pRoutine);
  Result:= pRoutine + ' slots:';
  for S in R.Slots do Result:= Result + Format(' [%d %s %s %s @%d:%d]', [S.SetNo, S.SlotKind, S.SlotName, S.RefKind, S.Line, S.Col]);  // dl:ok concat-in-loop@bbeb -- REVIEWED 2026-12-13 EXT169-ALIAS2: failure-message dump of one routine (a handful of rows)
  Result:= Result + ' events:';
  for E in R.Events do Result:= Result + Format(' [%d %s via=%s %s#%d @%d:%d]', [E.SetNo, E.EvKind, E.ViaKind, E.Callee, E.ArgIndex, E.Line, E.Col]);  // dl:ok concat-in-loop@91ed -- REVIEWED 2026-12-13 EXT169-ALIAS2: failure-message dump of one routine (a handful of rows)
  Result:= Result + ' sums:';
  for M in R.Summaries do Result:= Result + Format(' [%s%d %s %s d%d]', [M.SlotKind, M.SlotIndex, M.Effect, M.Target, M.Depth]);  // dl:ok concat-in-loop@2477 -- REVIEWED 2026-12-13 EXT169-ALIAS2: failure-message dump of one routine (a handful of rows)
end;

procedure TDLV169Alias2Test.P2_EightRoutines;
begin
  Assert.AreEqual<Integer>(ROUTINES, Length(FRows), 'routine bodies seen');
end;

procedure TDLV169Alias2Test.XR1_RecvOnMethodCallOnlySets;
var
  S1, S2: Integer;
  E: TAliasEventRow;
  Col1: Integer;
begin
  S1:= SetOf(ALIAS_SLOT_LOCAL, 'K1');
  S2:= SetOf(ALIAS_SLOT_LOCAL, 'K2');
  Assert.IsTrue((S1 >= 1) and (S2 >= 1) and (S1 <> S2) and HasAlloc(S1) and HasAlloc(S2), 'sets: ' + Dump(R_TWO));
  Assert.IsTrue((Recv(CALLEE_SET, LINE_SET1, S1) = 1) and (Recv(CALLEE_SET, LINE_SET2, S2) = 1)
    and (Recv(CALLEE_GET, LINE_GET2, S2) = 1), 'recv: ' + Dump(R_TWO));
  Col1:= 0;
  for E in Routine(R_TWO).Events do
    if (E.EvKind = ALIAS_EV_RECV) and (E.Line = LINE_SET1) then Col1:= E.Col;
  Assert.AreEqual(COL_SET1, Col1, 'recv at the member leaf: ' + Dump(R_TWO));
end;

procedure TDLV169Alias2Test.XR2_SelfEscapes;

  function Has(const pRoutine, pEffect, pTarget: string): Boolean;
  var
    M: TAliasSummaryRow;
  begin
    Result:= False;
    for M in Routine(pRoutine).Summaries do
      if (M.SlotKind = ALIAS_SLOT_SELF) and (M.Effect = pEffect) and (M.Target = pTarget) then Exit(True);
  end;

begin
  Assert.IsTrue(Routine(R_SETCMD).QualifiedName = R_SETCMD, 'SetCmd collected (positive control)');
  Assert.IsTrue((Escapes(R_REGISTER) = 1) and Has(R_REGISTER, ALIAS_EFF_ESCAPES, 'arg:Add:0'), Dump(R_REGISTER));
  Assert.IsTrue((Escapes(R_ATTACH) = 1) and Has(R_ATTACH, ALIAS_EFF_ESCAPES, 'field:FKeeper'), Dump(R_ATTACH));
  Assert.IsTrue((Escapes(R_ME) = 1) and Has(R_ME, ALIAS_EFF_ESCAPES, ALIAS_SLOT_RESULT)
    and Has(R_ME, ALIAS_EFF_RETURNS, ALIAS_SLOT_RESULT), Dump(R_ME));
  Assert.AreEqual<Integer>(0, Length(Routine(R_SETCMD).Summaries), Dump(R_SETCMD));
end;

procedure TDLV169Alias2Test.XR3_AllocAtCreateLeaf;
var
  S: TAliasSlotRow;
  Col: Integer;
begin
  Col:= 0;
  for S in Routine(R_TWO).Slots do
    if (S.SlotKind = ALIAS_SLOT_ALLOC) and (S.Line = LINE_ALLOC1) then Col:= S.Col;
  Assert.AreEqual(COL_CREATE, Col, Dump(R_TWO));
end;

procedure TDLV169Alias2Test.XR3_AllocJoinsCtorCallEdge;
const
  SQL_ALLOCS = 'SELECT COUNT(*) FROM alias_slots a JOIN symbols p ON p.id = a.symbol_id ' +
    'WHERE a.slot_kind = ''alloc'' AND p.name = ''TwoInstances''';
  SQL_JOINED = 'SELECT COUNT(DISTINCT a.ordinal) FROM alias_slots a JOIN symbols p ON p.id = a.symbol_id ' +
    'JOIN refs r ON r.file_id = a.file_id AND r.start_line = a.line AND r.start_col = a.col ' +
    'JOIN call_edges ce ON ce.ref_id = r.id JOIN symbols t ON t.id = ce.target_symbol_id ' +
    'WHERE a.slot_kind = ''alloc'' AND p.name = ''TwoInstances'' AND t.kind = ''constructor'' AND t.name = ''Create''';
var
  Dir, Src, Db: string;
  R: TDLProcResult;
begin
  Dir:= TDLWorkDir.New('v169alias2-xr3');
  try
    Src:= TPath.Combine(Dir, 'src');
    TDirectory.CreateDirectory(Src);
    TDLWorkDir.CopyInto(TDLPaths.Repo(FIXTURE), Src);
    Db:= TT4fDb.Guard(TPath.Combine(Dir, 'xr3.sqlite'));
    R:= TH2.Eng(Dir, ['index', Src, '--db', Db]);
    Assert.AreEqual(0, R.ExitCode, 'index: ' + R.StdOut + R.StdErr);
    Assert.AreEqual(IntToStr(ALLOCS_TWO), TH2.Scalar(Db, SQL_ALLOCS), 'alloc slots of TwoInstances');
    Assert.AreEqual(IntToStr(ALLOCS_TWO), TH2.Scalar(Db, SQL_JOINED), 'alloc slots joined to the ctor call edge');
  finally
    TDLWorkDir.Drop(Dir);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169Alias2Test);

end.
