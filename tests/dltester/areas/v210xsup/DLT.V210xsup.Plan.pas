unit DLT.V210xsup.Plan;

/// <summary>extract-superclass engine, first slice (plan only, base class in the same unit): a golden plan for a
/// three-member pull-up, one fixture per refusal reason, and a positive control per refusal (the same class with a
/// member choice that has no blocker is planned).</summary>
/// <remarks>The fixture project (fixtures\xs) is copied once per run (SetupFixture) into the scratch folder and indexed
/// with `--library-db none`; a second copy is indexed and then edited, for the stale-file refusal. Every test reads
/// an index through PlanExtractSuperclass in-process and applies the edits in memory with
/// TTextEditApplier.ApplyToText. Nothing is written to the fixture files. Category v210xsup.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common,
  DRagLint.Core.Interfaces,
  DRagLint.Refactor.ExtractSuperclass;

type
  /// <summary>extract-superclass planner: golden, refusals, controls.</summary>
  [TestFixture]
  [Category('v210xsup')]
  TDLV210xsupPlanTest = class
  strict private
    FFx: TT4e7Fx;
    FStore: ISymbolStore;
    FStale: ISymbolStore;
    function Applied(const pPlan: TExtractSuperclassPlan; const pUnit: string): string;
    procedure ExpectRefused(const pClass: string; const pMembers: TArray<string>; pWhy: TExtractSuperclassRefusal;
      const pNamed: TArray<string>);
    procedure ExpectPlanned(const pClass: string; const pMembers: TArray<string>);
  public
    /// <summary>Copies and indexes the fixture project twice (the second copy is then edited: stale).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Releases the stores and deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Golden: TGold pulls FCount, Calc (virtual) and Count up into TGoldBase = class(TAnc); TGold's heritage
    /// names TGoldBase, the declarations leave TGold, TGold.Calc's implementation becomes TGoldBase.Calc.</summary>
    [Test] procedure GoldenThreeMemberPullUp;
    /// <summary>Two plans of the same request render byte-equal.</summary>
    [Test] procedure PlanIsDeterministic;
    /// <summary>RED-first anchor. A pulled method that reads a field that stays refuses and names both; so does a
    /// pulled property whose accessor is a field that stays. Control: pulling the field too is planned, and so is Lone:
    /// it calls a routine no index knows, which is no use of the first member of the class (2.7).</summary>
    [Test] procedure RefuseReadsStayingMember;
    /// <summary>A pulled private field, and a pulled strict private field, used by a method that stays refuse.
    /// Control: pulling the user too is planned.</summary>
    [Test] procedure RefusePrivateUsedByStaying;
    /// <summary>In a unit with a .dfm, a default-visibility (published) field or method refuses; a public method of
    /// the same form class is planned.</summary>
    [Test] procedure RefuseFormStreaming;
    /// <summary>Pulling one of the two methods that implement IShape refuses; pulling both, or a method no interface
    /// names, is planned.</summary>
    [Test] procedure RefuseInterfaceSplit;
    /// <summary>2.2 REFLIM: a generic class is planned in its own unit (TBase&lt;T&gt;) and refuses only with a base
    /// unit; a plain class's member is planned.</summary>
    [Test] procedure RefuseGenericClass;
    /// <summary>2.2 REFLIM: a class nested in another class is planned in its own unit and refuses only with a base unit.</summary>
    [Test] procedure RefuseNestedClass;
    /// <summary>A pulled method whose header names the class itself refuses; its sibling is planned.</summary>
    [Test] procedure RefuseNamesOwnScope;
    /// <summary>Pulling one of two fields declared on one line refuses; pulling both is planned.</summary>
    [Test] procedure RefuseSharedLine;
    /// <summary>A base name that already names a class of the index refuses.</summary>
    [Test] procedure RefuseNameTaken;
    /// <summary>No member, an unknown member, a base name that is not an identifier, an unknown class and a bare class
    /// name declared in two units refuse; the qualified twin is planned.</summary>
    [Test] procedure RefuseBadRequestsAndTargets;
    /// <summary>The class's file changed after it was indexed: refused; the same request on the current index is
    /// planned.</summary>
    [Test] procedure RefuseStaleFile;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DRagLint.Storage.SQLite,
  DRagLint.Refactor.TextEdit;

const
  CRLF = #13#10;
  XS = 'uXs.pas';
  MIN_PLANNED_EDITS = 3;  // the base insert, the heritage rewrite and at least one declaration delete

  GOLDEN_GOLD =
    'extract-superclass uXs.TGold -> TGoldBase' + CRLF +
    'ancestor: TAnc' + CRLF +
    'pulled: FCount, Calc, Count' + CRLF +
    'insert uXs.pas after 15: "  TGoldBase = class(TAnc)\n  protected\n    FCount: Integer;\n' +
      '    function Calc: Integer; virtual;\n  public\n    property Count: Integer read FCount;\n  end;\n"' + CRLF +
    'replace uXs.pas:16:17-21 "TAnc" -> "TGoldBase"' + CRLF +
    'delete uXs.pas 18-19' + CRLF +
    'delete uXs.pas 22-22' + CRLF +
    'replace uXs.pas:88:10-15 "TGold" -> "TGoldBase"';

  APPLIED_GOLD_BLOCK =
    '  TGoldBase = class(TAnc)' + CRLF +
    '  protected' + CRLF +
    '    FCount: Integer;' + CRLF +
    '    function Calc: Integer; virtual;' + CRLF +
    '  public' + CRLF +
    '    property Count: Integer read FCount;' + CRLF +
    '  end;' + CRLF +
    CRLF +
    '  TGold = class(TGoldBase)' + CRLF +
    '  protected' + CRLF +
    '  public' + CRLF +
    '    procedure Keep;' + CRLF +
    '  end;' + CRLF;

function Req(const pClass, pBase: string; const pMembers: TArray<string>): TExtractSuperclassRequest;
begin
  Result:= Default(TExtractSuperclassRequest);
  Result.ClassName:= pClass;
  Result.BaseName:= pBase;
  Result.Members:= pMembers;
end;

procedure TDLV210xsupPlanTest.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v210xsup');
  var Src:= TDLPaths.Repo('tests\dltester\areas\v210xsup\fixtures\xs');
  TDirectory.Copy(Src, FFx.P('xs'));
  TDirectory.Copy(Src, FFx.P('stale'));
  var Ix:= FFx.IndexProj(FFx.P('xs\xs.dpr'), FFx.P('xs.sqlite'), ['--library-db', 'none']);
  Assert.AreEqual(0, Ix.Code, 'index of the fixture project: ' + Ix.Out);
  Ix:= FFx.IndexProj(FFx.P('stale\xs.dpr'), FFx.P('stale.sqlite'), ['--library-db', 'none']);
  Assert.AreEqual(0, Ix.Code, 'index of the stale copy: ' + Ix.Out);
  var StalePath:= FFx.P('stale\' + XS);
  TFile.WriteAllText(StalePath, TFile.ReadAllText(StalePath, TEncoding.ASCII) + '{ edited after the index }' + CRLF,
    TEncoding.ASCII);
  FStore:= TSQLiteSymbolStore.Create(FFx.P('xs.sqlite'), True);
  FStale:= TSQLiteSymbolStore.Create(FFx.P('stale.sqlite'), True);
end;

procedure TDLV210xsupPlanTest.TearDownFixture;
begin
  FStore:= nil;
  FStale:= nil;
  FreeAndNil(FFx);
end;

{ The text of one fixture unit after the plan's edits, applied in memory. }
function TDLV210xsupPlanTest.Applied(const pPlan: TExtractSuperclassPlan; const pUnit: string): string;
begin
  var Path:= FFx.P('xs\' + pUnit);
  Result:= TTextEditApplier.ApplyToText(Path, TFile.ReadAllText(Path, TEncoding.ASCII), pPlan.Edits);
end;

procedure TDLV210xsupPlanTest.ExpectRefused(const pClass: string; const pMembers: TArray<string>;
  pWhy: TExtractSuperclassRefusal; const pNamed: TArray<string>);
begin
  var P:= PlanExtractSuperclass(FStore, Req(pClass, 'TXsBase', pMembers));
  Assert.AreEqual(ExtractSuperclassRefusalCode(pWhy), ExtractSuperclassRefusalCode(P.Refusal),
    pClass + ': ' + RenderExtractSuperclassPlan(P));
  Assert.AreEqual(0, Integer(Length(P.Edits)), pClass + ': a refused plan carries no edit');
  for var N in pNamed do
    Assert.Contains(P.Reason, N, pClass + ': the reason names ' + N);
end;

procedure TDLV210xsupPlanTest.ExpectPlanned(const pClass: string; const pMembers: TArray<string>);
begin
  var P:= PlanExtractSuperclass(FStore, Req(pClass, 'TXsBase', pMembers));
  Assert.AreEqual('none', ExtractSuperclassRefusalCode(P.Refusal), pClass + ': ' + P.Reason);
  Assert.IsTrue(Length(P.Edits) >= MIN_PLANNED_EDITS, pClass + ': insert + heritage + delete at least');
end;

procedure TDLV210xsupPlanTest.GoldenThreeMemberPullUp;
begin
  var P:= PlanExtractSuperclass(FStore, Req('uXs.TGold', 'TGoldBase', ['Count', 'FCount', 'Calc']));
  Assert.AreEqual('none', ExtractSuperclassRefusalCode(P.Refusal), P.Reason);
  Assert.AreEqual(GOLDEN_GOLD, RenderExtractSuperclassPlan(P));
  for var E in P.Edits do
    Assert.AreEqual('extract-superclass:uXs.TGold', E.AtomGroup, 'one atomic group');
  var Text:= Applied(P, XS);
  Assert.Contains(Text, APPLIED_GOLD_BLOCK, 'TGoldBase in front of TGold, the members moved');
  Assert.Contains(Text, 'function TGoldBase.Calc: Integer;', 'the implementation now belongs to TGoldBase');
  Assert.DoesNotContain(Text, 'TGold.Calc', 'no implementation left under TGold');
  Assert.Contains(Text, 'procedure TGold.Keep;', 'a member that stays keeps its qualifier');
end;

procedure TDLV210xsupPlanTest.PlanIsDeterministic;
begin
  var A:= RenderExtractSuperclassPlan(PlanExtractSuperclass(FStore, Req('uXs.TGold', 'TGoldBase', ['FCount', 'Calc', 'Count'])));
  var B:= RenderExtractSuperclassPlan(PlanExtractSuperclass(FStore, Req('uXs.TGold', 'TGoldBase', ['Calc', 'Count', 'FCount'])));
  Assert.AreEqual(A, B, 'member order in the request does not change the plan');
end;

procedure TDLV210xsupPlanTest.RefuseReadsStayingMember;
begin
  ExpectRefused('uXs.TReader', ['Peek'], xsrReadsStayingMember, ['Peek', 'FStay']);
  ExpectRefused('uXs.TReader', ['Stay'], xsrReadsStayingMember, ['Stay', 'FStay']);
  ExpectPlanned('uXs.TReader', ['Peek', 'FStay', 'Stay']);
  ExpectPlanned('uXs.TReader', ['Lone']);
end;

procedure TDLV210xsupPlanTest.RefusePrivateUsedByStaying;
begin
  ExpectRefused('uXs.TPriv', ['FSecret'], xsrPrivateUsedByStaying, ['FSecret', 'Show']);
  ExpectRefused('uXs.TPriv', ['FLocked'], xsrPrivateUsedByStaying, ['FLocked', 'Show']);
  ExpectPlanned('uXs.TPriv', ['FSecret', 'FLocked', 'Show']);
  ExpectPlanned('uXs.TPriv', ['Spare']);
end;

procedure TDLV210xsupPlanTest.RefuseFormStreaming;
begin
  ExpectRefused('uXsFrm.TXsForm', ['Button1Click'], xsrFormStreaming, ['Button1Click']);
  ExpectRefused('uXsFrm.TXsForm', ['Button1'], xsrFormStreaming, ['Button1']);
  ExpectPlanned('uXsFrm.TXsForm', ['Helper']);
end;

procedure TDLV210xsupPlanTest.RefuseInterfaceSplit;
begin
  ExpectRefused('uXs.TImpl', ['Draw'], xsrInterfaceSplit, ['IShape', 'Erase']);
  ExpectPlanned('uXs.TImpl', ['Draw', 'Erase']);
  ExpectPlanned('uXs.TImpl', ['Other']);
end;

procedure TDLV210xsupPlanTest.RefuseGenericClass;
begin
  ExpectPlanned('uXs.TGen', ['Run']);
  var R:= Req('uXs.TGen', 'TXsBase', ['Run']);
  R.BaseUnit:= 'uXsGenBase';
  Assert.AreEqual('generic-class', ExtractSuperclassRefusalCode(PlanExtractSuperclass(FStore, R).Refusal), 'with a base unit');
  ExpectPlanned('uXs.TTwin', ['Same']);
end;

procedure TDLV210xsupPlanTest.RefuseNestedClass;
begin
  ExpectPlanned('uXs.TOuter.TInner', ['Deep']);
  var R:= Req('uXs.TOuter.TInner', 'TXsBase', ['Deep']);
  R.BaseUnit:= 'uXsInnerBase';
  Assert.AreEqual('nested-class', ExtractSuperclassRefusalCode(PlanExtractSuperclass(FStore, R).Refusal), 'with a base unit');
end;

procedure TDLV210xsupPlanTest.RefuseNamesOwnScope;
begin
  ExpectRefused('uXs.TSelfRef', ['Clone'], xsrNamesOwnScope, ['Clone', 'TSelfRef']);
  ExpectPlanned('uXs.TSelfRef', ['Plain']);
end;

procedure TDLV210xsupPlanTest.RefuseSharedLine;
begin
  ExpectRefused('uXs.TShared', ['FA'], xsrUnparsedShape, ['FB']);
  ExpectPlanned('uXs.TShared', ['FA', 'FB']);
end;

procedure TDLV210xsupPlanTest.RefuseNameTaken;
begin
  var P:= PlanExtractSuperclass(FStore, Req('uXs.TGold', 'TReader', ['Calc', 'FCount']));
  Assert.AreEqual('name-taken', ExtractSuperclassRefusalCode(P.Refusal), RenderExtractSuperclassPlan(P));
  Assert.Contains(P.Reason, 'uXs.TReader');
end;

procedure TDLV210xsupPlanTest.RefuseBadRequestsAndTargets;
begin
  ExpectRefused('uXs.TGold', [], xsrBadRequest, []);
  ExpectRefused('uXs.TGold', ['Nope'], xsrBadRequest, ['Nope']);
  var P:= PlanExtractSuperclass(FStore, Req('uXs.TGold', '1Base', ['Keep']));
  Assert.AreEqual('bad-request', ExtractSuperclassRefusalCode(P.Refusal), 'base name 1Base');
  ExpectRefused('uXs.TNope', ['Keep'], xsrNoTarget, []);
  ExpectRefused('TTwin', ['Same'], xsrAmbiguousTarget, ['uXs.TTwin', 'uXsTwin.TTwin']);
  ExpectPlanned('uXsTwin.TTwin', ['Same']);
end;

procedure TDLV210xsupPlanTest.RefuseStaleFile;
begin
  var R:= Req('uXs.TGold', 'TGoldBase', ['FCount', 'Calc', 'Count']);
  var P:= PlanExtractSuperclass(FStale, R);
  Assert.AreEqual('stale-file', ExtractSuperclassRefusalCode(P.Refusal), RenderExtractSuperclassPlan(P));
  P:= PlanExtractSuperclass(FStore, R);
  Assert.AreEqual('none', ExtractSuperclassRefusalCode(P.Refusal), P.Reason);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210xsupPlanTest);

end.
