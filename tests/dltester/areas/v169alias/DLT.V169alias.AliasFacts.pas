unit DLT.V169alias.AliasFacts;

/// <summary>1.69 EXT169-ALIAS (G-57): the alias facts of tests\fixtures\v169\alias\uAlias.pas, white
/// box through TAliasFacts.CollectTree -- the same per-routine collector the indexer hook runs.</summary>
/// <remarks>Contract: C:\TEMP\claude\lanes\v168\EXT169-PREP\CONTRACT.txt row ALIAS, checks X2-X11 of
/// tests\autotest\run_v169_EXT_ALIAS.ps1 (branch lane/v169-ext-prep). X1 (tables exist) and X12
/// (re-index keeps counts) need EXT169-STORE's DDL + writer and stay black-box (lane design D7).
/// P1 is this twin's own positive control: the seam sees all 10 routine bodies. No DB, no engine
/// process: works in inproc and exe engine mode alike. Category v169alias.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Core.Model,
  DRagLint.Index.AliasFacts;

type
  /// <summary>Alias sets, events and depth-0 summaries on the uAlias fixture.</summary>
  [TestFixture]
  [Category('v169alias')]
  TDLV169AliasFactsTest = class
  strict private
    FRows: TArray<TAliasRoutineRows>;
    function Routine(const pName: string): TAliasRoutineRows;
    function SetOf(const pRoutine, pKind, pName: string): Integer;
    function Events(const pRoutine, pKind: string; pLine: Integer): TArray<TAliasEventRow>;
    function SumCount(const pRoutine, pEffect, pTarget: string): Integer;
    function Dump(const pRoutine: string): string;
  public
    /// <summary>Parses the fixture once and collects every routine.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>P1: the seam sees the 10 routine bodies of the fixture.</summary>
    [Test] procedure P1_ElevenRoutines;
    /// <summary>X2: SameRoutine -- vObj (obj), vIntf (intf) and alloc TWork@72 share one set.</summary>
    [Test] procedure X2_SameRoutineOneSet;
    /// <summary>X3: SameRoutine -- to_intf@73 and free@75 (via obj) in that set.</summary>
    [Test] procedure X3_SameRoutineEvents;
    /// <summary>X4: AcrossCalls -- arg 0 of Keep@83, Consume@84, Kill@85 all in vObj's set.</summary>
    [Test] procedure X4_AcrossCallsArgs;
    /// <summary>X5: ThroughReturn -- vB holds callres Pass@93, arg 0 of Pass@93 is in vA's set, the sets differ.</summary>
    [Test] procedure X5_ThroughReturn;
    /// <summary>X6: Unrelated -- vOne and vTwo stay in different sets.</summary>
    [Test] procedure X6_UnrelatedApart;
    /// <summary>X7: THolder.Keep p0 stores_intf field:FIntf (depth 0).</summary>
    [Test] procedure X7_KeepStoresIntf;
    /// <summary>X8: THolder.KeepObj p0 stores_obj field:FObj (depth 0).</summary>
    [Test] procedure X8_KeepObjStoresObj;
    /// <summary>X9: Kill p0 frees (depth 0).</summary>
    [Test] procedure X9_KillFrees;
    /// <summary>X10: Pass p0 returns result (depth 0).</summary>
    [Test] procedure X10_PassReturns;
    /// <summary>X11: Consume p0 has no frees / stores / returns row (precision control; needs a
    /// non-empty collection so it cannot pass vacuously).</summary>
    [Test] procedure X11_ConsumeNoEffect;
    /// <summary>P2 (PERF-INDEX3): on every node of the fixture the wrapper's cached NodeType equals the raw
    /// grammar name, twice over, and ChildByField by name equals the lookup by field id; a field name the
    /// grammar lacks, a long one and a non-ASCII one answer the null node.</summary>
    [Test] procedure P2_WrapperNamesMatchRaw;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Diagnostics.ParseCache,
  TreeSitter,
  TreeSitterLib,
  DLT.Paths;

const
  UNIT_NAME = 'uAlias';
  FIXTURE = 'tests\fixtures\v169\alias\uAlias.pas';
  ROUTINES = 10; { routine BODIES (the runner's P1 counts 11 routine symbols: IWork.Run has no body) }
  R_SAME = 'uAlias.SameRoutine';
  R_ACROSS = 'uAlias.AcrossCalls';
  R_RETURN = 'uAlias.ThroughReturn';
  R_UNREL = 'uAlias.Unrelated';
  LINE_ALLOC = 72;
  LINE_TOINTF = 73;
  LINE_FREE = 75;
  LINE_KEEP = 83;
  LINE_CONSUME = 84;
  LINE_KILL = 85;
  LINE_PASS = 93;

procedure TDLV169AliasFactsTest.SetupFixture;
var
  PF: TParsedFile;
begin
  PF:= TAstParseCache.Get(TDLPaths.Repo(FIXTURE));
  Assert.IsTrue(PF.Tree <> nil, 'fixture did not parse: ' + FIXTURE);
  FRows:= TAliasFacts.CollectTree(PF.Tree.RootNode, PF.Src, UNIT_NAME);
end;

function TDLV169AliasFactsTest.Routine(const pName: string): TAliasRoutineRows;
var
  R: TAliasRoutineRows;
begin
  for R in FRows do
    if R.QualifiedName = pName then Exit(R);
  Result:= Default(TAliasRoutineRows);
end;

function TDLV169AliasFactsTest.SetOf(const pRoutine, pKind, pName: string): Integer;
var
  S: TAliasSlotRow;
  Hits: Integer;
begin
  Result:= -1;
  Hits:= 0;
  for S in Routine(pRoutine).Slots do
    if (S.SlotKind = pKind) and (S.SlotName = pName) then
    begin
      Inc(Hits);
      Result:= S.SetNo;
    end;
  if Hits <> 1 then Result:= -1;
end;

function TDLV169AliasFactsTest.Events(const pRoutine, pKind: string; pLine: Integer): TArray<TAliasEventRow>;
var
  E: TAliasEventRow;
begin
  Result:= nil;
  for E in Routine(pRoutine).Events do
    if (E.EvKind = pKind) and (E.Line = pLine) then Result:= Result + [E];
end;

function TDLV169AliasFactsTest.SumCount(const pRoutine, pEffect, pTarget: string): Integer;
var
  S: TAliasSummaryRow;
begin
  Result:= 0;
  for S in Routine(pRoutine).Summaries do
    if (S.SlotKind = ALIAS_SLOT_PARAM) and (S.SlotIndex = 0) and (S.Effect = pEffect) and (S.Target = pTarget)
      and (S.Depth = 0) then Inc(Result);
end;

function TDLV169AliasFactsTest.Dump(const pRoutine: string): string;
var
  R: TAliasRoutineRows;
  S: TAliasSlotRow;
  E: TAliasEventRow;
  M: TAliasSummaryRow;
begin
  R:= Routine(pRoutine);
  Result:= pRoutine + ' slots:';
  for S in R.Slots do Result:= Result + Format(' [%d %s %s %s @%d]', [S.SetNo, S.SlotKind, S.SlotName, S.RefKind, S.Line]);  // dl:ok concat-in-loop@1035 -- REVIEWED 2026-12-10 EXT169-ALIAS: failure-message dump of one routine (a handful of rows)
  Result:= Result + ' events:';
  for E in R.Events do Result:= Result + Format(' [%d %s via=%s %s#%d @%d]', [E.SetNo, E.EvKind, E.ViaKind, E.Callee, E.ArgIndex, E.Line]);  // dl:ok concat-in-loop@1bb4 -- REVIEWED 2026-12-10 EXT169-ALIAS: failure-message dump of one routine (a handful of rows)
  Result:= Result + ' sums:';
  for M in R.Summaries do Result:= Result + Format(' [%s%d %s %s d%d]', [M.SlotKind, M.SlotIndex, M.Effect, M.Target, M.Depth]);  // dl:ok concat-in-loop@2477 -- REVIEWED 2026-12-10 EXT169-ALIAS: failure-message dump of one routine (a handful of rows)
end;

procedure TDLV169AliasFactsTest.P2_WrapperNamesMatchRaw;
const
  FIELDS: array[0..3] of string = ('name', 'body', 'entity', 'lhs');
  LONG_NAME = 80; { past the wrapper's stack buffer }
  NON_ASCII = #$00E9;
var
  Root : TTSNode;
  Nodes: Integer;
  Found: Integer;

  procedure Visit(const pNode: TTSNode);
  var
    Raw: string;
    F: string;
    ById: TTSNode;
  begin
    Inc(Nodes);
    Raw:= string(AnsiString(ts_node_type(pNode)));
    Assert.AreEqual<string>(Raw, pNode.NodeType, 'first read');
    Assert.AreEqual<string>(Raw, pNode.NodeType, 'cached read');
    for F in FIELDS do
    begin
      ById:= pNode.ChildByField(Root.Language.FieldId[F]);
      Assert.AreEqual<Boolean>(ById.IsNull, pNode.ChildByField(F).IsNull, Raw + '.' + F);
      if ById.IsNull then Continue;
      Inc(Found);
      Assert.AreEqual<Integer>(Integer(ById.StartByte), Integer(pNode.ChildByField(F).StartByte), Raw + '.' + F);
    end;
    for var I: Integer:= 0 to pNode.ChildCount - 1 do Visit(pNode.Child(I));
  end;

begin
  Root := TAstParseCache.Get(TDLPaths.Repo(FIXTURE)).Tree.RootNode;
  Nodes:= 0;
  Found:= 0;
  Visit(Root);
  Assert.IsTrue((Nodes > ROUTINES) and (Found > ROUTINES), Format('nodes %d, fields %d', [Nodes, Found]));
  Assert.IsTrue(Root.ChildByField('no_such_field').IsNull, 'unknown field');
  Assert.IsTrue(Root.ChildByField(StringOfChar('n', LONG_NAME)).IsNull, 'long name');
  Assert.IsTrue(Root.ChildByField('nam' + NON_ASCII).IsNull, 'non-ASCII name');
end;

procedure TDLV169AliasFactsTest.P1_ElevenRoutines;
begin
  Assert.AreEqual<Integer>(ROUTINES, Length(FRows), 'routine bodies seen');
end;

procedure TDLV169AliasFactsTest.X2_SameRoutineOneSet;
var
  SObj, SIntf, SAlloc: Integer;
  S: TAliasSlotRow;
begin
  SObj:= SetOf(R_SAME, ALIAS_SLOT_LOCAL, 'vObj');
  SIntf:= SetOf(R_SAME, ALIAS_SLOT_LOCAL, 'vIntf');
  SAlloc:= -1;
  for S in Routine(R_SAME).Slots do
    if (S.SlotKind = ALIAS_SLOT_ALLOC) and (S.Line = LINE_ALLOC) then SAlloc:= S.SetNo;
  Assert.IsTrue((SObj >= 1) and (SObj = SIntf) and (SAlloc = SObj), Dump(R_SAME));
  for S in Routine(R_SAME).Slots do
  begin
    if S.SlotName = 'vObj' then Assert.AreEqual<string>(ALIAS_REF_OBJ, S.RefKind, Dump(R_SAME));
    if S.SlotName = 'vIntf' then Assert.AreEqual<string>(ALIAS_REF_INTF, S.RefKind, Dump(R_SAME));
  end;
end;

procedure TDLV169AliasFactsTest.X3_SameRoutineEvents;
var
  SObj: Integer;
  E73, E75: TArray<TAliasEventRow>;
begin
  SObj:= SetOf(R_SAME, ALIAS_SLOT_LOCAL, 'vObj');
  E73:= Events(R_SAME, ALIAS_EV_TO_INTF, LINE_TOINTF);
  E75:= Events(R_SAME, ALIAS_EV_FREE, LINE_FREE);
  Assert.IsTrue((Length(E73) = 1) and (E73[0].SetNo = SObj) and (Length(E75) = 1) and (E75[0].SetNo = SObj)
    and (E75[0].ViaKind = ALIAS_REF_OBJ), Dump(R_SAME));
end;

procedure TDLV169AliasFactsTest.X4_AcrossCallsArgs;

  function OneArg(const pCallee: string; pLine, pSet: Integer): Boolean;
  var
    E: TAliasEventRow;
    N: Integer;
  begin
    N:= 0;
    for E in Events(R_ACROSS, ALIAS_EV_ARG, pLine) do
      if (E.Callee = pCallee) and (E.ArgIndex = 0) and (E.SetNo = pSet) then Inc(N);
    Result:= N = 1;
  end;

var
  SObj: Integer;
begin
  SObj:= SetOf(R_ACROSS, ALIAS_SLOT_LOCAL, 'vObj');
  Assert.IsTrue((SObj >= 1) and OneArg('Keep', LINE_KEEP, SObj) and OneArg('Consume', LINE_CONSUME, SObj)
    and OneArg('Kill', LINE_KILL, SObj), Dump(R_ACROSS));
end;

procedure TDLV169AliasFactsTest.X5_ThroughReturn;
var
  SA, SB, SCall: Integer;
  S: TAliasSlotRow;
  Arg: TArray<TAliasEventRow>;
begin
  SA:= SetOf(R_RETURN, ALIAS_SLOT_LOCAL, 'vA');
  SB:= SetOf(R_RETURN, ALIAS_SLOT_LOCAL, 'vB');
  SCall:= -1;
  for S in Routine(R_RETURN).Slots do
    if (S.SlotKind = ALIAS_SLOT_CALLRES) and (S.SlotName = 'Pass') and (S.Line = LINE_PASS) then SCall:= S.SetNo;
  Arg:= Events(R_RETURN, ALIAS_EV_ARG, LINE_PASS);
  Assert.IsTrue((SB >= 1) and (SCall = SB) and (Length(Arg) = 1) and (Arg[0].Callee = 'Pass') and (Arg[0].ArgIndex = 0)  // dl:ok boolean-expression-complexity@f1b2 -- REVIEWED 2026-12-10 EXT169-ALIAS: the contract row X5 as one conjunction, mirrored 1:1 from the runner
    and (Arg[0].SetNo = SA) and (SA <> SB), Dump(R_RETURN));
end;

procedure TDLV169AliasFactsTest.X6_UnrelatedApart;
var
  S1, S2: Integer;
begin
  S1:= SetOf(R_UNREL, ALIAS_SLOT_LOCAL, 'vOne');
  S2:= SetOf(R_UNREL, ALIAS_SLOT_LOCAL, 'vTwo');
  Assert.IsTrue((S1 >= 1) and (S2 >= 1) and (S1 <> S2), Dump(R_UNREL));
end;

procedure TDLV169AliasFactsTest.X7_KeepStoresIntf;
begin
  Assert.AreEqual(1, SumCount('uAlias.THolder.Keep', ALIAS_EFF_STORES_INTF, 'field:FIntf'), Dump('uAlias.THolder.Keep'));
end;

procedure TDLV169AliasFactsTest.X8_KeepObjStoresObj;
begin
  Assert.AreEqual(1, SumCount('uAlias.THolder.KeepObj', ALIAS_EFF_STORES_OBJ, 'field:FObj'), Dump('uAlias.THolder.KeepObj'));
end;

procedure TDLV169AliasFactsTest.X9_KillFrees;
begin
  Assert.AreEqual(1, SumCount('uAlias.Kill', ALIAS_EFF_FREES, ''), Dump('uAlias.Kill'));
end;

procedure TDLV169AliasFactsTest.X10_PassReturns;
begin
  Assert.AreEqual(1, SumCount('uAlias.Pass', ALIAS_EFF_RETURNS, ALIAS_SLOT_RESULT), Dump('uAlias.Pass'));
end;

procedure TDLV169AliasFactsTest.X11_ConsumeNoEffect;
var
  M: TAliasSummaryRow;
  Total, Bad: Integer;
  R: TAliasRoutineRows;
begin
  Total:= 0;
  for R in FRows do Inc(Total, Length(R.Summaries));
  Bad:= 0;
  for M in Routine('uAlias.Consume').Summaries do
    if (M.Effect = ALIAS_EFF_FREES) or (M.Effect = ALIAS_EFF_STORES_INTF) or (M.Effect = ALIAS_EFF_STORES_OBJ)
      or (M.Effect = ALIAS_EFF_RETURNS) then Inc(Bad);
  Assert.IsTrue((Total > 0) and (Bad = 0), Dump('uAlias.Consume'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169AliasFactsTest);

end.
