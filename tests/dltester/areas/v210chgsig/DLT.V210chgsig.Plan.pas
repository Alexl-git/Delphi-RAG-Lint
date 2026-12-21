unit DLT.V210chgsig.Plan;

/// <summary>change-signature engine, first slice (plan only): golden plans for add / remove / reorder, one fixture per
/// refusal reason, and a positive control per refusal (the same shape without the blocker is planned).</summary>
/// <remarks>The fixture project is written once per run (SetupFixture) into the scratch folder and indexed with
/// `--library-db none`; every test reads that index through PlanChangeSignature in-process and applies the edits in
/// memory with TTextEditApplier.ApplyToText. Nothing is written to the fixture files. Category v210chgsig.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common,
  DRagLint.Core.Interfaces,
  DRagLint.Refactor.ChangeSignature;

type
  /// <summary>change-signature planner: goldens, refusals, controls.</summary>
  [TestFixture]
  [Category('v210chgsig')]
  TDLV210chgsigPlanTest = class
  strict private
    FFx: TT4e7Fx;
    FStore: ISymbolStore;
    function Plan(const pReq: TChangeSignatureRequest): TChangeSignaturePlan;
    function Applied(const pPlan: TChangeSignaturePlan; const pUnit: string): string;
    procedure ExpectRefused(const pReq: TChangeSignatureRequest; pWhy: TChangeSignatureRefusal);
    procedure ExpectPlanned(const pReq: TChangeSignatureRequest);
  public
    /// <summary>Writes and indexes the fixture project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Releases the store and deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Golden: add `pFactor: Integer` (value 1) to Scale; both headers and both call sites, one of them
    /// spanning two lines.</summary>
    [Test] procedure AddWritesValueAtEveryCallSite;
    /// <summary>Add to a routine without a parameter list: both headers gain one, the bare call gains parentheses.</summary>
    [Test] procedure AddToParameterlessRoutine;
    /// <summary>Golden: remove the unread C from Mix(A, B: Integer; C: Integer).</summary>
    [Test] procedure RemoveUnreadParameter;
    /// <summary>Golden: reorder Pair(const S: string; N: Integer) to N, S; a string argument holding a comma moves whole.</summary>
    [Test] procedure ReorderParameters;
    /// <summary>Two plans of the same request render byte-equal.</summary>
    [Test] procedure PlanIsDeterministic;
    /// <summary>Remove of a parameter the body reads refuses (control: RemoveUnreadParameter).</summary>
    [Test] procedure RefuseParamRead;
    /// <summary>A routine taken as a method pointer refuses; its twin that is only called is planned.</summary>
    [Test] procedure RefuseMethodPointer;
    /// <summary>A handler a .dfm binds refuses; its twin no .dfm names is planned.</summary>
    [Test] procedure RefuseDfmHandler;
    /// <summary>A remove that makes two overloads equal refuses; the same remove where the sibling differs is planned.</summary>
    [Test] procedure RefuseOverloadCollision;
    /// <summary>Since R06 a virtual method with no override is a family of one and is planned (declaration,
    /// implementation, the call); its non-virtual twin is planned the same way.</summary>
    [Test] procedure VirtualAloneIsFamilyOfOne;
    /// <summary>Since R06 an interface method and its implementation are one family: naming either plans the same
    /// edits (both declarations and the implementation); a method of the same class the interface does not name is
    /// planned alone.</summary>
    [Test] procedure InterfaceMethodIsOneFamily;
    /// <summary>An unresolved reference carrying the routine's name refuses; the twin without one is planned.</summary>
    [Test] procedure RefuseAmbiguousCaller;
    /// <summary>A caller outside Roots refuses; the twin called inside Roots is planned, and so is the same routine
    /// without Roots.</summary>
    [Test] procedure RefuseCallerOutsideIndex;
    /// <summary>No such routine, an overload set without /N, and a reorder that is not a permutation refuse.</summary>
    [Test] procedure RefuseBadTargetsAndRequests;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Storage.SQLite,
  DRagLint.Refactor.TextEdit;

const
  CRLF = #13#10;
  LIB = 'uCsLib.pas';
  USE = 'uCsUse.pas';

  SRC_DPR =
    'program cs;' + CRLF + CRLF + 'uses' + CRLF +
    '  uCsLib in ''core\uCsLib.pas'',' + CRLF +
    '  uCsUse in ''core\uCsUse.pas'',' + CRLF +
    '  uCsExt in ''ext\uCsExt.pas'';' + CRLF + CRLF + 'begin' + CRLF + 'end.' + CRLF;

  SRC_LIB_HEAD =
    'unit uCsLib;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'type' + CRLF +
    '  TNotify = procedure(Sender: TObject) of object;' + CRLF + CRLF +
    '  IRunner = interface' + CRLF +
    '    procedure Go(N: Integer);' + CRLF +
    '  end;' + CRLF + CRLF +
    '  TCalc = class' + CRLF +
    '  public' + CRLF +
    '    function Scale(A: Integer): Integer;' + CRLF +                 // line 14
    '    procedure Ping;' + CRLF +
    '    function Mix(A, B: Integer; C: Integer): Integer;' + CRLF +
    '    function Pair(const S: string; N: Integer): string;' + CRLF +
    '    procedure Fire(Sender: TObject);' + CRLF +
    '    procedure FireCtl(Sender: TObject);' + CRLF +
    '    procedure Step(N: Integer); virtual;' + CRLF +
    '    procedure StepCtl(N: Integer);' + CRLF +
    '    procedure Amb(N: Integer);' + CRLF +
    '    procedure AmbCtl(N: Integer);' + CRLF +
    '    procedure Ov(A: Integer); overload;' + CRLF +
    '    procedure Ov(A: Integer; B: string); overload;' + CRLF +
    '    procedure Ov2(A: string); overload;' + CRLF +
    '    procedure Ov2(A: Integer; B: string); overload;' + CRLF +
    '    procedure Far(N: Integer);' + CRLF +
    '    procedure Near(N: Integer);' + CRLF +
    '    procedure FrmCreate(Sender: TObject);' + CRLF +
    '    procedure FrmCreateCtl(Sender: TObject);' + CRLF +
    '  end;' + CRLF + CRLF +
    '  TRunner = class(TObject, IRunner)' + CRLF +
    '  public' + CRLF +
    '    procedure Go(N: Integer);' + CRLF +
    '    procedure GoCtl(N: Integer);' + CRLF +
    '  end;' + CRLF + CRLF +
    'implementation' + CRLF + CRLF +
    '{$R *.dfm}' + CRLF + CRLF +
    'function TCalc.Scale(A: Integer): Integer;' + CRLF +              // line 44
    'begin' + CRLF + '  Result := A * 2;' + CRLF + 'end;' + CRLF + CRLF +
    'procedure TCalc.Ping;' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +
    'function TCalc.Mix(A, B: Integer; C: Integer): Integer;' + CRLF +
    'begin' + CRLF + '  Result := A + B;' + CRLF + 'end;' + CRLF + CRLF +
    'function TCalc.Pair(const S: string; N: Integer): string;' + CRLF +
    'begin' + CRLF + '  Result := S;' + CRLF + 'end;' + CRLF + CRLF;

  { the empty-bodied methods, in declaration order }
  EMPTY_METHODS: array[0..15] of string = ('procedure TCalc.Fire(Sender: TObject);',
    'procedure TCalc.FireCtl(Sender: TObject);', 'procedure TCalc.Step(N: Integer);',
    'procedure TCalc.StepCtl(N: Integer);', 'procedure TCalc.Amb(N: Integer);', 'procedure TCalc.AmbCtl(N: Integer);',
    'procedure TCalc.Ov(A: Integer);', 'procedure TCalc.Ov(A: Integer; B: string);', 'procedure TCalc.Ov2(A: string);',
    'procedure TCalc.Ov2(A: Integer; B: string);', 'procedure TCalc.Far(N: Integer);',
    'procedure TCalc.Near(N: Integer);', 'procedure TCalc.FrmCreate(Sender: TObject);',
    'procedure TCalc.FrmCreateCtl(Sender: TObject);', 'procedure TRunner.Go(N: Integer);',
    'procedure TRunner.GoCtl(N: Integer);');

  SRC_DFM = 'object Calc: TCalc' + CRLF + '  Left = 0' + CRLF + '  OnCreate = FrmCreate' + CRLF + 'end' + CRLF;

  SRC_USE =
    'unit uCsUse;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'uses' + CRLF + '  uCsLib;' + CRLF + CRLF +
    'procedure UseAll(C: TCalc);' + CRLF + CRLF + 'implementation' + CRLF + CRLF +
    'procedure UseAll(C: TCalc);' + CRLF + 'var' + CRLF + '  N: TNotify;' + CRLF + 'begin' + CRLF +
    '  C.Scale(1);' + CRLF +                                              // line 16
    '  C.Scale(' + CRLF + '    3);' + CRLF +
    '  C.Ping;' + CRLF +
    '  C.Mix(1, 2, 3);' + CRLF +
    '  C.Pair(''a'', 1);' + CRLF +
    '  C.Pair(''b, c'', 2);' + CRLF +
    '  N := C.Fire;' + CRLF +
    '  C.FireCtl(nil);' + CRLF +
    '  C.Step(1);' + CRLF +
    '  C.StepCtl(1);' + CRLF +
    '  C.Amb(1);' + CRLF +
    '  C.AmbCtl(1);' + CRLF +
    '  Unknown.Amb(2);' + CRLF +
    '  C.Ov(1);' + CRLF +
    '  C.Ov(1, ''x'');' + CRLF +
    '  C.Ov2(''x'');' + CRLF +
    '  C.Ov2(1, ''x'');' + CRLF +
    '  C.Near(1);' + CRLF +
    '  C.FrmCreate(nil);' + CRLF +
    '  C.FrmCreateCtl(nil);' + CRLF +
    'end;' + CRLF + CRLF + 'end.' + CRLF;

  SRC_EXT =
    'unit uCsExt;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'uses' + CRLF + '  uCsLib;' + CRLF + CRLF +
    'procedure UseFar(C: TCalc);' + CRLF + CRLF + 'implementation' + CRLF + CRLF +
    'procedure UseFar(C: TCalc);' + CRLF + 'begin' + CRLF + '  C.Far(1);' + CRLF + 'end;' + CRLF + CRLF + 'end.' + CRLF;

  GOLDEN_ADD =
    'change-signature uCsLib.TCalc.Scale add' + CRLF +
    'before: (A: Integer)' + CRLF +
    'after: (A: Integer; pFactor: Integer)' + CRLF +
    'call sites: 2' + CRLF +
    'edit uCsLib.pas:14:19-31 "(A: Integer)" -> "(A: Integer; pFactor: Integer)"' + CRLF +
    'edit uCsLib.pas:44:21-33 "(A: Integer)" -> "(A: Integer; pFactor: Integer)"' + CRLF +
    'edit uCsUse.pas:16:5-13 "Scale(1)" -> "Scale(1, 1)"' + CRLF +
    'edit uCsUse.pas:17-18 "  C.Scale(" -> "  C.Scale(3, 1);"';

procedure TDLV210chgsigPlanTest.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v210chgsig');
  var LibText:= SRC_LIB_HEAD;
  for var M: string in EMPTY_METHODS do
    LibText:= LibText + M + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF;
  LibText:= LibText + 'end.' + CRLF;
  FFx.Put('cs\cs.dpr', SRC_DPR);
  FFx.Put('cs\core\' + LIB, LibText);
  FFx.Put('cs\core\uCsLib.dfm', SRC_DFM);
  FFx.Put('cs\core\' + USE, SRC_USE);
  FFx.Put('cs\ext\uCsExt.pas', SRC_EXT);
  var Ix:= FFx.IndexProj(FFx.P('cs\cs.dpr'), FFx.P('cs.sqlite'), ['--library-db', 'none']);
  Assert.AreEqual(0, Ix.Code, 'index of the fixture project: ' + Ix.Out);
  FStore:= TSQLiteSymbolStore.Create(FFx.P('cs.sqlite'), True);
end;

procedure TDLV210chgsigPlanTest.TearDownFixture;
begin
  FStore:= nil;
  FreeAndNil(FFx);
end;

function TDLV210chgsigPlanTest.Plan(const pReq: TChangeSignatureRequest): TChangeSignaturePlan;
begin
  Result:= PlanChangeSignature(FStore, pReq);
end;

{ An add of pFactor: Integer (value 1) to pTarget. }
function AddReq(const pTarget: string): TChangeSignatureRequest;
begin
  Result:= Default(TChangeSignatureRequest);
  Result.Target:= pTarget;
  Result.Op:= csoAdd;
  Result.AddDecl:= 'pFactor: Integer';
  Result.AddDefault:= '1';
end;

{ The text of one fixture unit after the plan's edits, applied in memory. }
function TDLV210chgsigPlanTest.Applied(const pPlan: TChangeSignaturePlan; const pUnit: string): string;
begin
  var Path:= FFx.P('cs\core\' + pUnit);
  Result:= TTextEditApplier.ApplyToText(Path, TFile.ReadAllText(Path, TEncoding.ASCII), pPlan.Edits);
end;

procedure TDLV210chgsigPlanTest.ExpectRefused(const pReq: TChangeSignatureRequest; pWhy: TChangeSignatureRefusal);
begin
  var P:= Plan(pReq);
  Assert.AreEqual(ChangeSignatureRefusalCode(pWhy), ChangeSignatureRefusalCode(P.Refusal),
    pReq.Target + ': ' + RenderChangeSignaturePlan(P));
  Assert.AreEqual<Integer>(0, Length(P.Edits), pReq.Target + ': a refused plan carries no edit');
  Assert.IsTrue(P.Reason <> '', pReq.Target + ': a refusal names its reason');
end;

procedure TDLV210chgsigPlanTest.ExpectPlanned(const pReq: TChangeSignatureRequest);
begin
  var P:= Plan(pReq);
  Assert.AreEqual('none', ChangeSignatureRefusalCode(P.Refusal), pReq.Target + ': ' + RenderChangeSignaturePlan(P));
  Assert.IsTrue(Length(P.Edits) > 0, pReq.Target + ': a planned change edits at least its headers');
end;

procedure TDLV210chgsigPlanTest.AddWritesValueAtEveryCallSite;
begin
  var P:= Plan(AddReq('uCsLib.TCalc.Scale'));
  Assert.AreEqual(GOLDEN_ADD, RenderChangeSignaturePlan(P));
  var L:= Applied(P, LIB);
  Assert.Contains(L, '    function Scale(A: Integer; pFactor: Integer): Integer;' + CRLF);
  Assert.Contains(L, CRLF + 'function TCalc.Scale(A: Integer; pFactor: Integer): Integer;' + CRLF);
  var U:= Applied(P, USE);
  Assert.Contains(U, CRLF + '  C.Scale(1, 1);' + CRLF + '  C.Scale(3, 1);' + CRLF + '  C.Ping;' + CRLF);
  for var E: TTextEdit in P.Edits do
  begin
    Assert.IsTrue(E.ExpectText <> '', 'every edit is guarded');
    Assert.AreEqual<string>('change-signature:uCsLib.TCalc.Scale', E.AtomGroup, 'one atomic group');
  end;
end;

procedure TDLV210chgsigPlanTest.AddToParameterlessRoutine;
begin
  var R:= AddReq('uCsLib.TCalc.Ping');
  R.AddDecl:= 'const pTag: string';
  R.AddDefault:= '''t''';
  var P:= Plan(R);
  Assert.AreEqual('none', ChangeSignatureRefusalCode(P.Refusal), RenderChangeSignaturePlan(P));
  Assert.AreEqual('()', P.Before);
  Assert.AreEqual('(const pTag: string)', P.After);
  var L:= Applied(P, LIB);
  Assert.Contains(L, '    procedure Ping(const pTag: string);' + CRLF);
  Assert.Contains(L, CRLF + 'procedure TCalc.Ping(const pTag: string);' + CRLF);
  Assert.Contains(Applied(P, USE), CRLF + '  C.Ping(''t'');' + CRLF);
end;

procedure TDLV210chgsigPlanTest.RemoveUnreadParameter;
begin
  var R:= Default(TChangeSignatureRequest);
  R.Target:= 'uCsLib.TCalc.Mix';
  R.Op:= csoRemove;
  R.RemoveName:= 'C';
  var P:= Plan(R);
  Assert.AreEqual('none', ChangeSignatureRefusalCode(P.Refusal), RenderChangeSignaturePlan(P));
  Assert.AreEqual('(A, B: Integer; C: Integer)', P.Before);
  Assert.AreEqual('(A, B: Integer)', P.After);
  var L:= Applied(P, LIB);
  Assert.Contains(L, '    function Mix(A, B: Integer): Integer;' + CRLF);
  Assert.Contains(L, CRLF + 'function TCalc.Mix(A, B: Integer): Integer;' + CRLF);
  Assert.Contains(Applied(P, USE), CRLF + '  C.Mix(1, 2);' + CRLF);
  Assert.AreEqual<Integer>(1, Length(P.CallSites), 'one certain caller');
end;

procedure TDLV210chgsigPlanTest.ReorderParameters;
begin
  var R:= Default(TChangeSignatureRequest);
  R.Target:= 'uCsLib.TCalc.Pair';
  R.Op:= csoReorder;
  R.NewOrder:= ['N', 'S'];
  var P:= Plan(R);
  Assert.AreEqual('none', ChangeSignatureRefusalCode(P.Refusal), RenderChangeSignaturePlan(P));
  Assert.AreEqual('(N: Integer; const S: string)', P.After);
  var L:= Applied(P, LIB);
  Assert.Contains(L, '    function Pair(N: Integer; const S: string): string;' + CRLF);
  Assert.Contains(L, CRLF + 'function TCalc.Pair(N: Integer; const S: string): string;' + CRLF);
  var U:= Applied(P, USE);
  Assert.Contains(U, CRLF + '  C.Pair(1, ''a'');' + CRLF + '  C.Pair(2, ''b, c'');' + CRLF);
end;

procedure TDLV210chgsigPlanTest.PlanIsDeterministic;
begin
  var R:= Default(TChangeSignatureRequest);
  R.Target:= 'uCsLib.TCalc.Pair';
  R.Op:= csoReorder;
  R.NewOrder:= ['N', 'S'];
  var A:= RenderChangeSignaturePlan(Plan(R));
  var B:= RenderChangeSignaturePlan(Plan(R));
  Assert.AreEqual(A, B);
  Assert.AreEqual(GOLDEN_ADD, RenderChangeSignaturePlan(Plan(AddReq('uCsLib.TCalc.Scale'))));
end;

procedure TDLV210chgsigPlanTest.RefuseParamRead;
begin
  var R:= Default(TChangeSignatureRequest);
  R.Target:= 'uCsLib.TCalc.Mix';
  R.Op:= csoRemove;
  R.RemoveName:= 'B';
  ExpectRefused(R, csrParamRead);
  R.RemoveName:= 'C';
  ExpectPlanned(R);
end;

procedure TDLV210chgsigPlanTest.RefuseMethodPointer;
begin
  ExpectRefused(AddReq('uCsLib.TCalc.Fire'), csrMethodPointer);
  ExpectPlanned(AddReq('uCsLib.TCalc.FireCtl'));
end;

procedure TDLV210chgsigPlanTest.RefuseDfmHandler;
begin
  ExpectRefused(AddReq('uCsLib.TCalc.FrmCreate'), csrDfmHandler);
  ExpectPlanned(AddReq('uCsLib.TCalc.FrmCreateCtl'));
end;

procedure TDLV210chgsigPlanTest.RefuseOverloadCollision;
begin
  var R:= Default(TChangeSignatureRequest);
  R.Target:= 'uCsLib.TCalc.Ov/2';
  R.Op:= csoRemove;
  R.RemoveName:= 'B';
  ExpectRefused(R, csrOverloadCollision);
  R.Target:= 'uCsLib.TCalc.Ov2/2';
  ExpectPlanned(R);
end;

procedure TDLV210chgsigPlanTest.VirtualAloneIsFamilyOfOne;
begin
  var P:= Plan(AddReq('uCsLib.TCalc.Step'));
  Assert.AreEqual('none', ChangeSignatureRefusalCode(P.Refusal), RenderChangeSignaturePlan(P));
  Assert.AreEqual<Integer>(3, Length(P.Edits), 'declaration, implementation, C.Step(1): ' + RenderChangeSignaturePlan(P));
  Assert.AreEqual<Integer>(3, Length(Plan(AddReq('uCsLib.TCalc.StepCtl')).Edits), 'the non-virtual twin');
end;

procedure TDLV210chgsigPlanTest.InterfaceMethodIsOneFamily;
begin
  var ByClass:= Plan(AddReq('uCsLib.TRunner.Go'));
  Assert.AreEqual('none', ChangeSignatureRefusalCode(ByClass.Refusal), RenderChangeSignaturePlan(ByClass));
  Assert.AreEqual<Integer>(3, Length(ByClass.Edits), 'IRunner.Go, TRunner.Go and its implementation: ' +
    RenderChangeSignaturePlan(ByClass));
  var ByIntf:= Plan(AddReq('uCsLib.IRunner.Go'));
  Assert.AreEqual('none', ChangeSignatureRefusalCode(ByIntf.Refusal), RenderChangeSignaturePlan(ByIntf));
  Assert.AreEqual<Integer>(3, Length(ByIntf.Edits), RenderChangeSignaturePlan(ByIntf));
  for var I:= 0 to High(ByClass.Edits) do
    Assert.AreEqual(ByClass.Edits[I].Line, ByIntf.Edits[I].Line, 'the same family, named from either end');
  Assert.AreEqual<Integer>(2, Length(Plan(AddReq('uCsLib.TRunner.GoCtl')).Edits), 'GoCtl: its own two headers only');
end;

procedure TDLV210chgsigPlanTest.RefuseAmbiguousCaller;
begin
  ExpectRefused(AddReq('uCsLib.TCalc.Amb'), csrAmbiguousCaller);
  ExpectPlanned(AddReq('uCsLib.TCalc.AmbCtl'));
end;

procedure TDLV210chgsigPlanTest.RefuseCallerOutsideIndex;
begin
  var R:= AddReq('uCsLib.TCalc.Far');
  R.Roots:= [FFx.P('cs\core')];
  ExpectRefused(R, csrCallerOutsideIndex);
  var Near:= AddReq('uCsLib.TCalc.Near');
  Near.Roots:= R.Roots;
  ExpectPlanned(Near);
  ExpectPlanned(AddReq('uCsLib.TCalc.Far'));
end;

procedure TDLV210chgsigPlanTest.RefuseBadTargetsAndRequests;
begin
  ExpectRefused(AddReq('uCsLib.TCalc.Nope'), csrNoTarget);
  ExpectRefused(AddReq('uCsLib.TCalc.Ov'), csrAmbiguousTarget);
  var R:= Default(TChangeSignatureRequest);
  R.Target:= 'uCsLib.TCalc.Pair';
  R.Op:= csoReorder;
  R.NewOrder:= ['N'];
  ExpectRefused(R, csrBadRequest);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210chgsigPlanTest);

end.
