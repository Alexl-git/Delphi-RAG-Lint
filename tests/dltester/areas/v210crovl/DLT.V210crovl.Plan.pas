unit DLT.V210crovl.Plan;

/// <summary>create-overload engine (plan only): golden plans for shape (a) (fewer parameters, the body passes the
/// given values) and shape (b) (other parameter types, the body converts with a call the user types), one fixture per
/// refusal code, and a positive control per refusal (the same shape without the blocker is planned).</summary>
/// <remarks>The fixture project is written once per run (SetupFixture) into the scratch folder and indexed with
/// `--library-db none`; every test reads that index through PlanCreateOverload in-process and applies the edits in
/// memory with TTextEditApplier.ApplyToText. Nothing is written to the fixture files, except by StaleFileRefuses,
/// which uses a project of its own. The RED-first anchor is RefuseAmbiguousCall: the naive plan of Scale(A) beside
/// Scale(A; B = 1) compiles to E2251 at the call Scale(5). Category v210crovl.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common,
  DRagLint.Core.Interfaces,
  DRagLint.Refactor.CreateOverload;

type
  /// <summary>create-overload planner: goldens, refusals, controls.</summary>
  [TestFixture]
  [Category('v210crovl')]
  TDLV210crovlPlanTest = class
  strict private
    FFx: TT4e7Fx;
    FStore: ISymbolStore;
    function Plan(const pReq: TCreateOverloadRequest): TCreateOverloadPlan;
    function Applied(const pPlan: TCreateOverloadPlan; const pUnit: string): string;
    procedure ExpectRefused(const pReq: TCreateOverloadRequest; pWhy: TCreateOverloadRefusal);
    procedure ExpectPlanned(const pReq: TCreateOverloadRequest);
  public
    /// <summary>Writes and indexes the fixture project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Releases the store and deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Golden, shape (a): Grow(A: Integer) beside Grow(A, B: Integer), body Grow(A, 1); the declaration
    /// gains `overload;` and the new declaration, the new implementation follows the old one.</summary>
    [Test] procedure ShapeAFewerParameters;
    /// <summary>Shape (b): Put(const S: string) beside Put(N: Integer), body Put(IntOf(S)); the existing calls Put(X)
    /// (X: Integer) and Put(3) provably stay on Put(N).</summary>
    [Test] procedure ShapeBConvertingCall;
    /// <summary>A unit-level routine: `overload;` on the interface declaration only, the new routine declared in the
    /// interface and implemented after the old one; an implementation-only routine gains `overload;` on its one
    /// header and the new routine carries it too.</summary>
    [Test] procedure UnitLevelRoutines;
    /// <summary>A routine already marked overload keeps its header; the new declaration follows it.</summary>
    [Test] procedure AlreadyOverloaded;
    /// <summary>Two plans of the same request render byte-equal.</summary>
    [Test] procedure PlanIsDeterministic;
    /// <summary>RED-first anchor: Scale(A: Integer) beside Scale(A: Integer; B: Integer = 1) makes the call Scale(5)
    /// ambiguous (E2251); ScaleCtl, called only with two arguments, is planned.</summary>
    [Test] procedure RefuseAmbiguousCall;
    /// <summary>A call that would silently move to the new overload (PutAmb(X), X: Integer, beside a new
    /// PutAmb(N: Integer)) refuses; an unresolved reference of the name refuses; the body call that could resolve to
    /// the new overload itself refuses. Controls: Put, Mix with a non-overlapping arity.</summary>
    [Test] procedure RefuseRebindUnresolvedAndSelfCall;
    /// <summary>A new parameter list equal to an existing member of the set refuses; a different one is planned.</summary>
    [Test] procedure RefuseOverloadCollision;
    /// <summary>A published method and a method of an unlabelled section under a class ancestor refuse; the same
    /// unlabelled method in a class without an ancestor is planned.</summary>
    [Test] procedure RefusePublishedMethod;
    /// <summary>A message method refuses; its twin without `message` is planned.</summary>
    [Test] procedure RefuseMessageMethod;
    /// <summary>An interface method and its implementation refuse; a method of the same class the interface does not
    /// name is planned.</summary>
    [Test] procedure RefuseInterfaceMethod;
    /// <summary>A virtual method with an override (either end of the family) refuses; a plain method is planned.</summary>
    [Test] procedure RefuseOverrideFamily;
    /// <summary>An external routine refuses; the plain routine beside it is planned.</summary>
    [Test] procedure RefuseExternal;
    /// <summary>A conversion the index cannot prove (an unknown function, an operator, a parameter of another type)
    /// refuses; IntOf(S) is planned.</summary>
    [Test] procedure RefuseUnprovenConversion;
    /// <summary>A header outside Roots refuses; the same plan inside Roots is planned.</summary>
    [Test] procedure RefuseOutsideRoots;
    /// <summary>No such routine, an overload set without /N, a wrong argument count, an unreadable parameter list and
    /// a var parameter given a value refuse.</summary>
    [Test] procedure RefuseBadTargetsAndRequests;
    /// <summary>A file changed since it was indexed refuses; the same plan before the change is planned.</summary>
    [Test] procedure StaleFileRefuses;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Storage.SQLite,
  DRagLint.Refactor.TextEdit;

const
  CRLF = #13#10;
  LIB = 'uCoLib.pas';
  USE = 'uCoUse.pas';

  SRC_DPR =
    'program co;' + CRLF + CRLF + 'uses' + CRLF +
    '  uCoLib in ''co\uCoLib.pas'',' + CRLF +
    '  uCoUse in ''co\uCoUse.pas'';' + CRLF + CRLF + 'begin' + CRLF + 'end.' + CRLF;

  SRC_LIB_HEAD =
    'unit uCoLib;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'type' + CRLF +
    '  TMsgRec = record' + CRLF + '    Msg: Cardinal;' + CRLF + '  end;' + CRLF + CRLF +
    '  IGo = interface' + CRLF + '    procedure Go(N: Integer);' + CRLF + '  end;' + CRLF + CRLF +
    '  TBase = class' + CRLF + '  public' + CRLF + '    procedure Step(N: Integer); virtual;' + CRLF + '  end;' + CRLF + CRLF +
    '  TKid = class(TBase)' + CRLF + '  public' + CRLF + '    procedure Step(N: Integer); override;' + CRLF + '  end;' + CRLF + CRLF +
    '  TCalc = class' + CRLF +
    '  public' + CRLF +
    '    function Grow(A: Integer; B: Integer): Integer;' + CRLF +                 // line 26
    '    function Scale(A: Integer; B: Integer = 1): Integer;' + CRLF +
    '    function ScaleCtl(A: Integer; B: Integer = 1): Integer;' + CRLF +
    '    procedure Put(N: Integer);' + CRLF +                                      // line 29
    '    procedure PutAmb(N: Double);' + CRLF +
    '    procedure PutU(N: Integer);' + CRLF +
    '    procedure Mix(A: Integer; B: Double);' + CRLF +
    '    procedure Ov(A: Integer); overload;' + CRLF +                             // line 33
    '    procedure Ov(A: string; B: Integer); overload;' + CRLF +
    '    procedure Msg(var M: TMsgRec); message 1024;' + CRLF +
    '    procedure MsgCtl(var M: TMsgRec);' + CRLF +
    '  published' + CRLF +
    '    procedure Pub(N: Integer);' + CRLF +
    '  end;' + CRLF + CRLF +
    '  TFrm = class(TBase)' + CRLF + '    procedure Click(N: Integer);' + CRLF + '  end;' + CRLF + CRLF +
    '  TPlain = class' + CRLF + '    procedure Click(N: Integer);' + CRLF + '  end;' + CRLF + CRLF +
    '  TRunner = class(TObject, IGo)' + CRLF + '  public' + CRLF + '    procedure Go(N: Integer);' + CRLF +
    '    procedure GoCtl(N: Integer);' + CRLF + '  end;' + CRLF + CRLF +
    'function IntOf(const S: string): Integer;' + CRLF +                          // line 55
    'function ToDbl(N: Integer): Double;' + CRLF +
    'procedure Plain(N: Integer);' + CRLF +                                       // line 57
    'procedure ExtProc(N: Integer); external ''ext.dll'';' + CRLF +
    'procedure CallLocal;' + CRLF + CRLF +
    'implementation' + CRLF + CRLF +
    'function IntOf(const S: string): Integer;' + CRLF + 'begin' + CRLF + '  Result := Length(S);' + CRLF + 'end;' + CRLF + CRLF +
    'function ToDbl(N: Integer): Double;' + CRLF + 'begin' + CRLF + '  Result := N;' + CRLF + 'end;' + CRLF + CRLF +
    'procedure Local(N: Integer);' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +   // line 73
    'procedure CallLocal;' + CRLF + 'begin' + CRLF + '  Local(1);' + CRLF + 'end;' + CRLF + CRLF +
    'procedure Plain(N: Integer);' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +   // line 82
    'function TCalc.Grow(A: Integer; B: Integer): Integer;' + CRLF +              // line 86
    'begin' + CRLF + '  Result := A + B;' + CRLF + 'end;' + CRLF + CRLF;          // end; = line 89

  { the empty-bodied methods, in order; each takes four lines from line 91 }
  EMPTY_METHODS: array[0..16] of string = ('function TCalc.Scale(A: Integer; B: Integer): Integer;',
    'function TCalc.ScaleCtl(A: Integer; B: Integer): Integer;', 'procedure TCalc.Put(N: Integer);',
    'procedure TCalc.PutAmb(N: Double);', 'procedure TCalc.PutU(N: Integer);',
    'procedure TCalc.Mix(A: Integer; B: Double);', 'procedure TCalc.Ov(A: Integer);',
    'procedure TCalc.Ov(A: string; B: Integer);', 'procedure TCalc.Msg(var M: TMsgRec);',
    'procedure TCalc.MsgCtl(var M: TMsgRec);', 'procedure TCalc.Pub(N: Integer);', 'procedure TFrm.Click(N: Integer);',
    'procedure TPlain.Click(N: Integer);', 'procedure TRunner.Go(N: Integer);', 'procedure TRunner.GoCtl(N: Integer);',
    'procedure TBase.Step(N: Integer);', 'procedure TKid.Step(N: Integer);');

  SRC_USE =
    'unit uCoUse;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'uses' + CRLF + '  uCoLib;' + CRLF + CRLF +
    'procedure UseAll(C: TCalc; K: TKid; R: TRunner; F: TFrm; P: TPlain; X: Integer);' + CRLF + CRLF +
    'implementation' + CRLF + CRLF +
    'procedure UseAll(C: TCalc; K: TKid; R: TRunner; F: TFrm; P: TPlain; X: Integer);' + CRLF + 'begin' + CRLF +
    '  C.Grow(1, 2);' + CRLF +
    '  C.Scale(5);' + CRLF +
    '  C.Scale(5, 2);' + CRLF +
    '  C.ScaleCtl(5, 2);' + CRLF +
    '  C.Put(X);' + CRLF +
    '  C.Put(3);' + CRLF +
    '  C.PutAmb(X);' + CRLF +
    '  C.PutU(1);' + CRLF +
    '  Unknown.PutU(2);' + CRLF +
    '  C.Ov(1);' + CRLF +
    '  C.Pub(1);' + CRLF +
    '  K.Step(1);' + CRLF +
    '  R.Go(1);' + CRLF +
    '  R.GoCtl(1);' + CRLF +
    '  F.Click(1);' + CRLF +
    '  P.Click(1);' + CRLF +
    '  Plain(1);' + CRLF +
    'end;' + CRLF + CRLF + 'end.' + CRLF;

  GOLDEN_GROW =
    'create-overload uCoLib.TCalc.Grow' + CRLF +
    'existing: (A: Integer; B: Integer)' + CRLF +
    'new: (A: Integer)' + CRLF +
    'body: Grow(A, 1)' + CRLF +
    'call sites: 1' + CRLF +
    'edit uCoLib.pas:26-26 "    function Grow(A: Integer; B: Integer): Integer;" -> ' +
      '"    function Grow(A: Integer; B: Integer): Integer; overload;\n    function Grow(A: Integer): Integer; overload;"' + CRLF +
    'edit uCoLib.pas:89-89 "end;" -> "end;\n\nfunction TCalc.Grow(A: Integer): Integer;\nbegin\n  Result := Grow(A, 1);\nend;"';

  SRC_ST_DPR = 'program st;' + CRLF + CRLF + 'uses' + CRLF + '  uSt in ''uSt.pas'';' + CRLF + CRLF + 'begin' + CRLF +
    'end.' + CRLF;
  SRC_ST = 'unit uSt;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'procedure Solo(N: Integer);' + CRLF + CRLF +
    'implementation' + CRLF + CRLF + 'procedure Solo(N: Integer);' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +
    'end.' + CRLF;

procedure TDLV210crovlPlanTest.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v210crovl');
  var LibText:= SRC_LIB_HEAD;
  for var M: string in EMPTY_METHODS do
    LibText:= LibText + M + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF;
  LibText:= LibText + 'end.' + CRLF;
  FFx.Put('cp\co.dpr', SRC_DPR);
  FFx.Put('cp\co\' + LIB, LibText);
  FFx.Put('cp\co\' + USE, SRC_USE);
  var Ix:= FFx.IndexProj(FFx.P('cp\co.dpr'), FFx.P('co.sqlite'), ['--library-db', 'none']);
  Assert.AreEqual(0, Ix.Code, 'index of the fixture project: ' + Ix.Out);
  FStore:= TSQLiteSymbolStore.Create(FFx.P('co.sqlite'), True);
end;

procedure TDLV210crovlPlanTest.TearDownFixture;
begin
  FStore:= nil;
  FreeAndNil(FFx);
end;

function TDLV210crovlPlanTest.Plan(const pReq: TCreateOverloadRequest): TCreateOverloadPlan;
begin
  Result:= PlanCreateOverload(FStore, pReq);
end;

{ A create-overload request. }
function Req(const pTarget, pNewParams: string; const pArgs: array of string): TCreateOverloadRequest;
begin
  Result:= Default(TCreateOverloadRequest);
  Result.Target:= pTarget;
  Result.NewParams:= pNewParams;
  SetLength(Result.Args, Length(pArgs));
  for var I:= 0 to High(pArgs) do
    Result.Args[I]:= pArgs[I];
end;

{ The usual shape (b) request: a string overload that converts with IntOf. }
function StrReq(const pTarget: string): TCreateOverloadRequest;
begin
  Result:= Req(pTarget, 'const S: string', ['IntOf(S)']);
end;

{ The text of one fixture unit after the plan's edits, applied in memory. }
function TDLV210crovlPlanTest.Applied(const pPlan: TCreateOverloadPlan; const pUnit: string): string;
begin
  var Path:= FFx.P('cp\co\' + pUnit);
  Result:= TTextEditApplier.ApplyToText(Path, TFile.ReadAllText(Path, TEncoding.ASCII), pPlan.Edits);
end;

procedure TDLV210crovlPlanTest.ExpectRefused(const pReq: TCreateOverloadRequest; pWhy: TCreateOverloadRefusal);
begin
  var P:= Plan(pReq);
  Assert.AreEqual(CreateOverloadRefusalCode(pWhy), CreateOverloadRefusalCode(P.Refusal),
    pReq.Target + ': ' + RenderCreateOverloadPlan(P));
  Assert.AreEqual<Integer>(0, Length(P.Edits), pReq.Target + ': a refused plan carries no edit');
  Assert.IsTrue(P.Reason <> '', pReq.Target + ': a refusal names its reason');
end;

procedure TDLV210crovlPlanTest.ExpectPlanned(const pReq: TCreateOverloadRequest);
begin
  var P:= Plan(pReq);
  Assert.AreEqual('none', CreateOverloadRefusalCode(P.Refusal), pReq.Target + ': ' + RenderCreateOverloadPlan(P));
  Assert.IsTrue(Length(P.Edits) > 0, pReq.Target + ': a planned overload edits at least its declaration');
end;

procedure TDLV210crovlPlanTest.ShapeAFewerParameters;
begin
  var P:= Plan(Req('uCoLib.TCalc.Grow', 'A: Integer', ['', '1']));
  Assert.AreEqual(GOLDEN_GROW, RenderCreateOverloadPlan(P));
  var L:= Applied(P, LIB);
  Assert.Contains(L, '    function Grow(A: Integer; B: Integer): Integer; overload;' + CRLF +
    '    function Grow(A: Integer): Integer; overload;' + CRLF + '    function Scale(');
  Assert.Contains(L, '  Result := A + B;' + CRLF + 'end;' + CRLF + CRLF + 'function TCalc.Grow(A: Integer): Integer;' + CRLF +
    'begin' + CRLF + '  Result := Grow(A, 1);' + CRLF + 'end;' + CRLF + CRLF + 'function TCalc.Scale(');
  Assert.Contains(L, CRLF + 'function TCalc.Grow(A: Integer; B: Integer): Integer;' + CRLF,
    'the implementation header needs no overload directive');
  for var E: TTextEdit in P.Edits do
  begin
    Assert.IsTrue(E.ExpectText <> '', 'every edit is guarded');
    Assert.AreEqual<string>('create-overload:uCoLib.TCalc.Grow', E.AtomGroup, 'one atomic group');
  end;
end;

procedure TDLV210crovlPlanTest.ShapeBConvertingCall;
begin
  var P:= Plan(StrReq('uCoLib.TCalc.Put'));
  Assert.AreEqual('none', CreateOverloadRefusalCode(P.Refusal), RenderCreateOverloadPlan(P));
  Assert.AreEqual('(N: Integer)', P.Existing);
  Assert.AreEqual('(const S: string)', P.NewList);
  Assert.AreEqual('Put(IntOf(S))', P.BodyCall);
  Assert.AreEqual<Integer>(2, Length(P.CallSites), 'Put(X) and Put(3) were checked');
  var L:= Applied(P, LIB);
  Assert.Contains(L, '    procedure Put(N: Integer); overload;' + CRLF + '    procedure Put(const S: string); overload;' + CRLF);
  Assert.Contains(L, CRLF + 'procedure TCalc.Put(N: Integer);' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +
    'procedure TCalc.Put(const S: string);' + CRLF + 'begin' + CRLF + '  Put(IntOf(S));' + CRLF + 'end;' + CRLF);
end;

procedure TDLV210crovlPlanTest.UnitLevelRoutines;
begin
  var P:= Plan(StrReq('uCoLib.Plain'));
  Assert.AreEqual('none', CreateOverloadRefusalCode(P.Refusal), RenderCreateOverloadPlan(P));
  var L:= Applied(P, LIB);
  Assert.Contains(L, CRLF + 'procedure Plain(N: Integer); overload;' + CRLF + 'procedure Plain(const S: string); overload;' +
    CRLF + 'procedure ExtProc(');
  Assert.Contains(L, CRLF + 'procedure Plain(N: Integer);' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +
    'procedure Plain(const S: string);' + CRLF + 'begin' + CRLF + '  Plain(IntOf(S));' + CRLF + 'end;' + CRLF);
  P:= Plan(StrReq('uCoLib.Local'));
  Assert.AreEqual('none', CreateOverloadRefusalCode(P.Refusal), RenderCreateOverloadPlan(P));
  L:= Applied(P, LIB);
  Assert.Contains(L, CRLF + 'procedure Local(N: Integer); overload;' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +
    'procedure Local(const S: string); overload;' + CRLF + 'begin' + CRLF + '  Local(IntOf(S));' + CRLF + 'end;' + CRLF);
end;

procedure TDLV210crovlPlanTest.AlreadyOverloaded;
begin
  var P:= Plan(StrReq('uCoLib.TCalc.Ov/1'));
  Assert.AreEqual('none', CreateOverloadRefusalCode(P.Refusal), RenderCreateOverloadPlan(P));
  var L:= Applied(P, LIB);
  Assert.Contains(L, '    procedure Ov(A: Integer); overload;' + CRLF + '    procedure Ov(const S: string); overload;' + CRLF +
    '    procedure Ov(A: string; B: Integer); overload;' + CRLF);
  Assert.DoesNotContain(L, 'overload; overload;');
end;

procedure TDLV210crovlPlanTest.PlanIsDeterministic;
begin
  var R:= Req('uCoLib.TCalc.Grow', 'A: Integer', ['', '1']);
  Assert.AreEqual(RenderCreateOverloadPlan(Plan(R)), RenderCreateOverloadPlan(Plan(R)));
end;

procedure TDLV210crovlPlanTest.RefuseAmbiguousCall;
begin
  ExpectRefused(Req('uCoLib.TCalc.Scale', 'A: Integer', ['', '1']), corAmbiguousCall);
  var P:= Plan(Req('uCoLib.TCalc.Scale', 'A: Integer', ['', '1']));
  Assert.Contains(P.Reason, 'uCoUse.pas:15', 'the reason names the call Scale(5)');
  ExpectPlanned(Req('uCoLib.TCalc.ScaleCtl', 'A: Integer', ['', '1']));
end;

procedure TDLV210crovlPlanTest.RefuseRebindUnresolvedAndSelfCall;
begin
  ExpectRefused(Req('uCoLib.TCalc.PutAmb', 'N: Integer', ['ToDbl(N)']), corAmbiguousCall);
  Assert.Contains(Plan(Req('uCoLib.TCalc.PutAmb', 'N: Integer', ['ToDbl(N)'])).Reason, 'cannot prove it stays');
  ExpectRefused(StrReq('uCoLib.TCalc.PutU'), corAmbiguousCall);
  Assert.Contains(Plan(StrReq('uCoLib.TCalc.PutU')).Reason, 'unresolved reference PutU at uCoUse.pas:22');
  ExpectRefused(Req('uCoLib.TCalc.Mix', 'A: Integer; C: Integer', ['', '1']), corAmbiguousCall);
  Assert.Contains(Plan(Req('uCoLib.TCalc.Mix', 'A: Integer; C: Integer', ['', '1'])).Reason,
    'could resolve to the new overload itself');
  ExpectPlanned(StrReq('uCoLib.TCalc.Put'));
  ExpectPlanned(Req('uCoLib.TCalc.Mix', 'A: Integer', ['', '1.5']));
end;

procedure TDLV210crovlPlanTest.RefuseOverloadCollision;
begin
  ExpectRefused(Req('uCoLib.TCalc.Ov/1', 'B: Integer', ['B']), corOverloadCollision);
  ExpectRefused(Req('uCoLib.TCalc.Ov/1', 'const A: string; B: Integer', ['B']), corOverloadCollision);
  ExpectPlanned(StrReq('uCoLib.TCalc.Ov/1'));
end;

procedure TDLV210crovlPlanTest.RefusePublishedMethod;
begin
  ExpectRefused(StrReq('uCoLib.TCalc.Pub'), corPublishedMethod);
  ExpectRefused(StrReq('uCoLib.TFrm.Click'), corPublishedMethod);
  ExpectPlanned(StrReq('uCoLib.TPlain.Click'));
end;

procedure TDLV210crovlPlanTest.RefuseMessageMethod;
begin
  ExpectRefused(Req('uCoLib.TCalc.Msg', 'var M: TMsgRec; N: Integer', ['M']), corMessageMethod);
  ExpectPlanned(Req('uCoLib.TCalc.MsgCtl', 'var M: TMsgRec; N: Integer', ['M']));
end;

procedure TDLV210crovlPlanTest.RefuseInterfaceMethod;
begin
  ExpectRefused(StrReq('uCoLib.TRunner.Go'), corInterfaceMethod);
  ExpectRefused(StrReq('uCoLib.IGo.Go'), corInterfaceMethod);
  ExpectPlanned(StrReq('uCoLib.TRunner.GoCtl'));
end;

procedure TDLV210crovlPlanTest.RefuseOverrideFamily;
begin
  ExpectRefused(StrReq('uCoLib.TKid.Step'), corOverrideFamily);
  ExpectRefused(StrReq('uCoLib.TBase.Step'), corOverrideFamily);
  ExpectPlanned(StrReq('uCoLib.TCalc.Put'));
end;

procedure TDLV210crovlPlanTest.RefuseExternal;
begin
  ExpectRefused(StrReq('uCoLib.ExtProc'), corExternal);
  ExpectPlanned(StrReq('uCoLib.Plain'));
end;

procedure TDLV210crovlPlanTest.RefuseUnprovenConversion;
begin
  ExpectRefused(Req('uCoLib.TCalc.Put', 'const S: string', ['Mystery(S)']), corUnprovenConversion);
  ExpectRefused(Req('uCoLib.TCalc.Put', 'const S: string', ['IntOf(S) + 1']), corUnprovenConversion);
  ExpectRefused(Req('uCoLib.TCalc.Put', 'const S: string', ['S']), corUnprovenConversion);
  ExpectRefused(Req('uCoLib.TCalc.Put', 'D: Double', ['ToDbl(1)']), corUnprovenConversion);
  Assert.Contains(Plan(Req('uCoLib.TCalc.Put', 'D: Double', ['ToDbl(1)'])).Reason, 'ToDbl returns Double');
  ExpectPlanned(StrReq('uCoLib.TCalc.Put'));
end;

procedure TDLV210crovlPlanTest.RefuseOutsideRoots;
begin
  var R:= StrReq('uCoLib.Plain');
  R.Roots:= [FFx.P('elsewhere')];
  ExpectRefused(R, corOutsideRoots);
  R.Roots:= [FFx.P('cp')];
  ExpectPlanned(R);
end;

procedure TDLV210crovlPlanTest.RefuseBadTargetsAndRequests;
begin
  ExpectRefused(StrReq('uCoLib.TCalc.Nothing'), corNoTarget);
  ExpectRefused(StrReq('uCoLib.TCalc.Ov'), corAmbiguousTarget);
  ExpectRefused(Req('uCoLib.TCalc.Grow', 'A: Integer', ['']), corBadRequest);
  ExpectRefused(Req('uCoLib.TCalc.Put', 'S string', ['IntOf(S)']), corBadRequest);
  ExpectRefused(Req('uCoLib.TCalc.MsgCtl', 'const M: TMsgRec; N: Integer', ['M']), corBadRequest);
  ExpectRefused(Req('uCoLib.TCalc.Grow', 'Z: Integer', ['', '1']), corBadRequest);
end;

procedure TDLV210crovlPlanTest.StaleFileRefuses;
begin
  FFx.Put('st\st.dpr', SRC_ST_DPR);
  FFx.Put('st\uSt.pas', SRC_ST);
  var Ix:= FFx.IndexProj(FFx.P('st\st.dpr'), FFx.P('st.sqlite'), ['--library-db', 'none']);
  Assert.AreEqual(0, Ix.Code, 'index of the stale-file project: ' + Ix.Out);
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(FFx.P('st.sqlite'), True);
  var R:= Req('uSt.Solo', 'const S: string', ['Integer(Length(S))']);
  var P:= PlanCreateOverload(Store, R);
  Assert.AreEqual('none', CreateOverloadRefusalCode(P.Refusal), 'before the change: ' + RenderCreateOverloadPlan(P));
  FFx.Put('st\uSt.pas', SRC_ST + '{ changed }' + CRLF);
  P:= PlanCreateOverload(Store, R);
  Assert.AreEqual(CreateOverloadRefusalCode(corStaleFile), CreateOverloadRefusalCode(P.Refusal), RenderCreateOverloadPlan(P));
  Store:= nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210crovlPlanTest);

end.
