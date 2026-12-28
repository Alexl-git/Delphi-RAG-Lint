unit DLT.V210chgsigfam.Plan;

/// <summary>change-signature over a dispatch family (R06): an interface method, every implementor, every override and
/// every `inherited` call change as ONE plan or not at all; plus the uses-closure narrowing of the unresolved-reference
/// refusal.</summary>
/// <remarks>The fixture project `fam` (an interface with two implementors and one override, plus one blocker per
/// refusal) is written once per run and indexed with `--library-db none`; `fam2` is the same project with one
/// implementor's unit missing (the .dpr still lists it). Two tiny library indexes stand in for a platform library:
/// `lib` declares LibRtl and Classes, `libfull` also NotALib. Every test plans in-process and applies the edits in
/// memory; nothing is written to the fixture files. Category v210chgsigfam.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common,
  DRagLint.Core.Interfaces,
  DRagLint.Refactor.ChangeSignature;

type
  /// <summary>change-signature families: atomic plans, refusals with positive controls, closure narrowing.</summary>
  [TestFixture]
  [Category('v210chgsigfam')]
  TDLV210chgsigfamPlanTest = class
  strict private
    FFx: TT4e7Fx;
    FStore: ISymbolStore;
    FStore2: ISymbolStore;
    FLib: ISymbolStore;
    FLibFull: ISymbolStore;
    function Applied(const pPlan: TChangeSignaturePlan; const pRel: string): string;
    procedure ExpectRefused(const pReq: TChangeSignatureRequest; pWhy: TChangeSignatureRefusal;
      const pStore: ISymbolStore = nil);
    procedure ExpectPlanned(const pReq: TChangeSignatureRequest; const pStore: ISymbolStore = nil);
  public
    /// <summary>Writes and indexes fam, fam2, lib and libfull once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Releases the stores and deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Add to IShape.Area: the interface, both implementors, the override, the explicit `inherited Area(..)`
    /// and every call (through the interface, the class and the subclass) are one atomic plan over four files.</summary>
    [Test] procedure InterfaceFamilyAddIsOneAtomicPlan;
    /// <summary>Naming any member of the family (an implementor, the override) plans the same edits.</summary>
    [Test] procedure AnyMemberPlansTheSameFamily;
    /// <summary>Reorder maps by POSITION: an implementor whose parameters carry other names is reordered the same way.</summary>
    [Test] procedure ReorderAppliesByPosition;
    /// <summary>Remove of a parameter one member's body reads refuses (whichever member is named); remove of an
    /// unread one plans every member, and a bare `inherited;` in an override needs no edit.</summary>
    [Test] procedure RemoveChecksEveryBody;
    /// <summary>A message method refuses; the virtual family next to it is planned.</summary>
    [Test] procedure RefuseMessageMethod;
    /// <summary>An override whose base is not in the index refuses; an override whose base is, is planned.</summary>
    [Test] procedure RefuseOverrideOfBaseOutsideIndex;
    /// <summary>A method that answers an interface member through a resolution clause refuses from either end.</summary>
    [Test] procedure RefuseResolutionClause;
    /// <summary>An implementor that answers through an ancestor outside the index refuses; the same shape with its own
    /// method is planned.</summary>
    [Test] procedure RefuseUnansweredImplementor;
    /// <summary>An implementor removed from the index (its unit still in the .dpr) turns the family plan into a refusal;
    /// a routine with no family in the same index is still planned.</summary>
    [Test] procedure RefuseRemovedImplementor;
    /// <summary>A family member outside Roots refuses; a family wholly inside Roots is planned.</summary>
    [Test] procedure RefuseMemberOutsideRoots;
    /// <summary>With a library store, a family is planned while the index holds a unit that is found nowhere, and the plan names that unit (2.12);
    /// with a library that knows every unit nothing is left to name.</summary>
    [Test] procedure FamilyWithLibraryNamesUnknownUnit;
    /// <summary>An unresolved reference of the routine's name in a file whose uses closure cannot reach the routine's
    /// unit no longer refuses (library given); one whose closure reaches it still does. A closure with a unit that is found nowhere is planned and
    /// the unit is named (2.12).</summary>
    [Test] procedure UnresolvedNarrowedByUsesClosure;
    /// <summary>An added parameter whose name a member already uses refuses as a bad request: another member's
    /// parameter of that name, a local the body declares, a field the body reads (the parameter would hide it); a fresh
    /// name is planned.</summary>
    [Test] procedure RefuseAddedNameInUse;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Storage.SQLite,
  DRagLint.Refactor.TextEdit;

const
  CRLF = #13#10;
  { IShape.Area add: 7 headers (1 interface + 3 classes x decl/impl) + 6 call sites }
  AREA_FAMILY_EDITS = 13;
  FIXTURE_PROJECTS: array[0..3] of string = ('fam\fam.dpr', 'fam2\fam.dpr', 'lib\lib.dpr', 'libfull\lib.dpr');
  FIXTURE_DBS: array[0..3] of string = ('fam.sqlite', 'fam2.sqlite', 'lib.sqlite', 'libfull.sqlite');

  SRC_DPR =
    'program fam;' + CRLF + CRLF + 'uses' + CRLF +
    '  uFamShape in ''core\uFamShape.pas'',' + CRLF +
    '  uFamCircle in ''core\uFamCircle.pas'',' + CRLF +
    '  uFamSquare in ''b\uFamSquare.pas'',' + CRLF +
    '  uFamMain in ''core\uFamMain.pas'',' + CRLF +
    '  uFamLone in ''core\uFamLone.pas'',' + CRLF +
    '  uFamLone2 in ''core\uFamLone2.pas'';' + CRLF + CRLF + 'begin' + CRLF + 'end.' + CRLF;

  SRC_SHAPE =
    'unit uFamShape;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'type' + CRLF +
    '  IShape = interface' + CRLF +
    '    [''{6B0A3F4C-1D2E-4F5A-9B8C-7D6E5F4A3B2C}'']' + CRLF +
    '    function Area(Scale: Integer): Integer;' + CRLF +
    '    procedure Fit(A: Integer; const B: string);' + CRLF +
    '  end;' + CRLF + CRLF +
    '  IPaint = interface' + CRLF +
    '    [''{6B0A3F4C-1D2E-4F5A-9B8C-7D6E5F4A3B2D}'']' + CRLF +
    '    procedure Paint(N: Integer);' + CRLF +
    '  end;' + CRLF + CRLF +
    '  IGrow = interface' + CRLF +
    '    [''{6B0A3F4C-1D2E-4F5A-9B8C-7D6E5F4A3B2E}'']' + CRLF +
    '    procedure Grow(N: Integer);' + CRLF +
    '  end;' + CRLF + CRLF +
    '  IGrowOk = interface' + CRLF +
    '    [''{6B0A3F4C-1D2E-4F5A-9B8C-7D6E5F4A3B2F}'']' + CRLF +
    '    procedure GrowOk(N: Integer);' + CRLF +
    '  end;' + CRLF + CRLF +
    'implementation' + CRLF + CRLF + 'end.' + CRLF;

  SRC_CIRCLE =
    'unit uFamCircle;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'uses' + CRLF + '  Classes, uFamShape;' + CRLF + CRLF +
    'type' + CRLF +
    '  TCircle = class(TInterfacedObject, IShape)' + CRLF +
    '  private' + CRLF +
    '    FTag: Integer;' + CRLF +
    '  public' + CRLF +
    '    function Area(Scale: Integer): Integer; virtual;' + CRLF +
    '    procedure Fit(A: Integer; const B: string);' + CRLF +
    '    procedure Tick(N: Integer); virtual;' + CRLF +
    '    procedure Note(var M: Integer); message 100;' + CRLF +
    '    procedure Plain(N: Integer);' + CRLF +
    '    procedure Spin(N: Integer);' + CRLF +
    '    procedure Spin2(N: Integer);' + CRLF +
    '    procedure Spin3(N: Integer);' + CRLF +
    '    procedure Calc(N: Integer);' + CRLF +
    '  end;' + CRLF + CRLF +
    '  TBigCircle = class(TCircle)' + CRLF +
    '  public' + CRLF +
    '    function Area(Scale: Integer): Integer; override;' + CRLF +
    '    procedure Tick(N: Integer); override;' + CRLF +
    '  end;' + CRLF + CRLF +
    '  TFamThread = class(TThread)' + CRLF +
    '  protected' + CRLF +
    '    procedure Execute; override;' + CRLF +
    '  end;' + CRLF + CRLF +
    '  TClause = class(TInterfacedObject, IPaint)' + CRLF +
    '  public' + CRLF +
    '    procedure IPaint.Paint = DoPaint;' + CRLF +
    '    procedure DoPaint(N: Integer);' + CRLF +
    '  end;' + CRLF + CRLF +
    '  TGrowComp = class(TPersistent, IGrow)' + CRLF +
    '  end;' + CRLF + CRLF +
    '  TGrowOkComp = class(TPersistent, IGrowOk)' + CRLF +
    '  public' + CRLF +
    '    procedure GrowOk(N: Integer);' + CRLF +
    '  end;' + CRLF + CRLF +
    'implementation' + CRLF + CRLF +
    'function TCircle.Area(Scale: Integer): Integer;' + CRLF +
    'begin' + CRLF + '  Result := Scale * 3;' + CRLF + 'end;' + CRLF + CRLF +
    'procedure TCircle.Fit(A: Integer; const B: string);' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +
    'procedure TCircle.Tick(N: Integer);' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +
    'procedure TCircle.Note(var M: Integer);' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +
    'procedure TCircle.Plain(N: Integer);' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +
    'procedure TCircle.Spin(N: Integer);' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +
    'procedure TCircle.Spin2(N: Integer);' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +
    'procedure TCircle.Spin3(N: Integer);' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +
    'procedure TCircle.Calc(N: Integer);' + CRLF + 'var' + CRLF + '  Tmp: Integer;' + CRLF + 'begin' + CRLF +
    '  Tmp := N + FTag;' + CRLF + 'end;' + CRLF + CRLF +
    'function TBigCircle.Area(Scale: Integer): Integer;' + CRLF +
    'begin' + CRLF + '  Result := inherited Area(Scale) * 2;' + CRLF + 'end;' + CRLF + CRLF +
    'procedure TBigCircle.Tick(N: Integer);' + CRLF + 'begin' + CRLF + '  inherited;' + CRLF + 'end;' + CRLF + CRLF +
    'procedure TFamThread.Execute;' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +
    'procedure TClause.DoPaint(N: Integer);' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +
    'procedure TGrowOkComp.GrowOk(N: Integer);' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +
    'end.' + CRLF;

  SRC_SQUARE =
    'unit uFamSquare;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'uses' + CRLF + '  uFamShape;' + CRLF + CRLF +
    'type' + CRLF +
    '  TSquare = class(TInterfacedObject, IShape)' + CRLF +
    '  public' + CRLF +
    '    function Area(Side: Integer): Integer;' + CRLF +
    '    procedure Fit(X: Integer; const Y: string);' + CRLF +
    '    function Twice: Integer;' + CRLF +
    '  end;' + CRLF + CRLF +
    'implementation' + CRLF + CRLF +
    'function TSquare.Area(Side: Integer): Integer;' + CRLF +
    'begin' + CRLF + '  Result := Side * Side;' + CRLF + 'end;' + CRLF + CRLF +
    'procedure TSquare.Fit(X: Integer; const Y: string);' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +
    'function TSquare.Twice: Integer;' + CRLF +
    'begin' + CRLF + '  Result := Area(2) + Area(3);' + CRLF + '  Fit(1, ''q'');' + CRLF + 'end;' + CRLF + CRLF +
    'end.' + CRLF;

  SRC_MAIN =
    'unit uFamMain;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'uses' + CRLF + '  uFamShape, uFamCircle;' + CRLF + CRLF +
    'procedure Run(const S: IShape; C: TCircle; B: TBigCircle);' + CRLF + CRLF +
    'implementation' + CRLF + CRLF +
    'procedure Run(const S: IShape; C: TCircle; B: TBigCircle);' + CRLF +
    'begin' + CRLF +
    '  S.Area(1);' + CRLF +
    '  C.Area(2);' + CRLF +
    '  B.Area(3);' + CRLF +
    '  S.Fit(4, ''a'');' + CRLF +
    '  C.Fit(5, ''b'');' + CRLF +
    '  C.Tick(6);' + CRLF +
    '  B.Tick(7);' + CRLF +
    '  C.Plain(1);' + CRLF +
    '  C.Spin(1);' + CRLF +
    '  C.Spin2(1);' + CRLF +
    '  C.Spin3(1);' + CRLF +
    '  Unknown.Spin3(2);' + CRLF +
    'end;' + CRLF + CRLF + 'end.' + CRLF;

  SRC_LONE =
    'unit uFamLone;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'uses' + CRLF + '  LibRtl;' + CRLF + CRLF +
    'procedure Lone;' + CRLF + CRLF + 'implementation' + CRLF + CRLF +
    'procedure Lone;' + CRLF + 'begin' + CRLF + '  Unknown.Spin(2);' + CRLF + 'end;' + CRLF + CRLF + 'end.' + CRLF;

  SRC_LONE2 =
    'unit uFamLone2;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'uses' + CRLF + '  NotALib;' + CRLF + CRLF +
    'procedure Lone2;' + CRLF + CRLF + 'implementation' + CRLF + CRLF +
    'procedure Lone2;' + CRLF + 'begin' + CRLF + '  Unknown.Spin2(2);' + CRLF + 'end;' + CRLF + CRLF + 'end.' + CRLF;

{ An empty unit, for the stand-in library indexes. }
function EmptyUnit(const pName: string): string;
begin
  Result:= 'unit ' + pName + ';' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'implementation' + CRLF + CRLF + 'end.' + CRLF;
end;

{ A program listing the given units, each in its own file beside it. }
function LibDpr(const pUnits: array of string): string;
begin
  Result:= 'program lib;' + CRLF + CRLF + 'uses' + CRLF;
  for var I:= 0 to High(pUnits) do
    Result:= Result + '  ' + pUnits[I] + ' in ''' + pUnits[I] + '.pas''' + (if I = High(pUnits) then ';' else ',') + CRLF;
  Result:= Result + CRLF + 'begin' + CRLF + 'end.' + CRLF;
end;

procedure TDLV210chgsigfamPlanTest.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v210chgsigfam');
  for var Root in ['fam', 'fam2'] do
  begin
    FFx.Put(Root + '\fam.dpr', SRC_DPR);
    FFx.Put(Root + '\core\uFamShape.pas', SRC_SHAPE);
    FFx.Put(Root + '\core\uFamCircle.pas', SRC_CIRCLE);
    FFx.Put(Root + '\core\uFamMain.pas', SRC_MAIN);
    FFx.Put(Root + '\core\uFamLone.pas', SRC_LONE);
    FFx.Put(Root + '\core\uFamLone2.pas', SRC_LONE2);
  end;
  FFx.Put('fam\b\uFamSquare.pas', SRC_SQUARE);  // fam2 lacks it: the removed implementor
  for var U in ['LibRtl', 'Classes'] do
    FFx.Put('lib\' + U + '.pas', EmptyUnit(U));
  for var U in ['LibRtl', 'Classes', 'NotALib'] do
    FFx.Put('libfull\' + U + '.pas', EmptyUnit(U));
  FFx.Put('lib\lib.dpr', LibDpr(['LibRtl', 'Classes']));
  FFx.Put('libfull\lib.dpr', LibDpr(['LibRtl', 'Classes', 'NotALib']));
  for var I:= 0 to High(FIXTURE_PROJECTS) do
  begin
    var Ix:= FFx.IndexProj(FFx.P(FIXTURE_PROJECTS[I]), FFx.P(FIXTURE_DBS[I]), ['--library-db', 'none']);
    Assert.AreEqual(0, Ix.Code, 'index of ' + FIXTURE_PROJECTS[I] + ': ' + Ix.Out);
  end;
  FStore:= TSQLiteSymbolStore.Create(FFx.P('fam.sqlite'), True);
  FStore2:= TSQLiteSymbolStore.Create(FFx.P('fam2.sqlite'), True);
  FLib:= TSQLiteSymbolStore.Create(FFx.P('lib.sqlite'), True);
  FLibFull:= TSQLiteSymbolStore.Create(FFx.P('libfull.sqlite'), True);
end;

procedure TDLV210chgsigfamPlanTest.TearDownFixture;
begin
  FStore:= nil;
  FStore2:= nil;
  FLib:= nil;
  FLibFull:= nil;
  FreeAndNil(FFx);
end;

function Req(const pTarget: string; pOp: TChangeSignatureOp): TChangeSignatureRequest;
begin
  Result:= Default(TChangeSignatureRequest);
  Result.Target:= pTarget;
  Result.Op:= pOp;
end;

{ An add of pFactor: Integer (value 1) to pTarget. }
function AddReq(const pTarget: string): TChangeSignatureRequest;
begin
  Result:= Req(pTarget, csoAdd);
  Result.AddDecl:= 'pFactor: Integer';
  Result.AddDefault:= '1';
end;

function TDLV210chgsigfamPlanTest.Applied(const pPlan: TChangeSignaturePlan; const pRel: string): string;
begin
  var Path:= FFx.P('fam\' + pRel);
  Result:= TTextEditApplier.ApplyToText(Path, TFile.ReadAllText(Path, TEncoding.ASCII), pPlan.Edits);
end;

procedure TDLV210chgsigfamPlanTest.ExpectRefused(const pReq: TChangeSignatureRequest; pWhy: TChangeSignatureRefusal;
  const pStore: ISymbolStore);
begin
  var P:= PlanChangeSignature(if pStore = nil then FStore else pStore, pReq);
  Assert.AreEqual(ChangeSignatureRefusalCode(pWhy), ChangeSignatureRefusalCode(P.Refusal),
    pReq.Target + ': ' + RenderChangeSignaturePlan(P));
  Assert.AreEqual<Integer>(0, Length(P.Edits), pReq.Target + ': a refused plan carries no edit');
  Assert.IsTrue(P.Reason <> '', pReq.Target + ': a refusal names its reason');
end;

procedure TDLV210chgsigfamPlanTest.ExpectPlanned(const pReq: TChangeSignatureRequest; const pStore: ISymbolStore);
begin
  var P:= PlanChangeSignature(if pStore = nil then FStore else pStore, pReq);
  Assert.AreEqual('none', ChangeSignatureRefusalCode(P.Refusal), pReq.Target + ': ' + RenderChangeSignaturePlan(P));
  Assert.IsTrue(Length(P.Edits) > 0, pReq.Target + ': a planned change edits at least its headers');
end;

{ The edit lines of a rendered plan (the header, before and after lines dropped). }
function EditLines(const pPlan: TChangeSignaturePlan): string;
begin
  Result:= '';
  for var L in RenderChangeSignaturePlan(pPlan).Split([CRLF]) do
    if L.StartsWith('edit ') then Result:= Result + L + CRLF;
end;

procedure TDLV210chgsigfamPlanTest.InterfaceFamilyAddIsOneAtomicPlan;
begin
  var P:= PlanChangeSignature(FStore, AddReq('uFamShape.IShape.Area'));
  Assert.AreEqual('none', ChangeSignatureRefusalCode(P.Refusal), RenderChangeSignaturePlan(P));
  Assert.AreEqual('(Scale: Integer)', P.Before);
  Assert.AreEqual('(Scale: Integer; pFactor: Integer)', P.After);
  Assert.Contains(Applied(P, 'core\uFamShape.pas'), '    function Area(Scale: Integer; pFactor: Integer): Integer;' + CRLF);
  var C:= Applied(P, 'core\uFamCircle.pas');
  Assert.Contains(C, '    function Area(Scale: Integer; pFactor: Integer): Integer; virtual;' + CRLF);
  Assert.Contains(C, '    function Area(Scale: Integer; pFactor: Integer): Integer; override;' + CRLF);
  Assert.Contains(C, CRLF + 'function TCircle.Area(Scale: Integer; pFactor: Integer): Integer;' + CRLF);
  Assert.Contains(C, CRLF + 'function TBigCircle.Area(Scale: Integer; pFactor: Integer): Integer;' + CRLF);
  Assert.Contains(C, '  Result := inherited Area(Scale, 1) * 2;' + CRLF);
  var S:= Applied(P, 'b\uFamSquare.pas');
  Assert.Contains(S, '    function Area(Side: Integer; pFactor: Integer): Integer;' + CRLF);
  Assert.Contains(S, CRLF + 'function TSquare.Area(Side: Integer; pFactor: Integer): Integer;' + CRLF);
  Assert.Contains(S, '  Result := Area(2, 1) + Area(3, 1);' + CRLF);
  Assert.Contains(Applied(P, 'core\uFamMain.pas'), '  S.Area(1, 1);' + CRLF + '  C.Area(2, 1);' + CRLF + '  B.Area(3, 1);' + CRLF);
  Assert.AreEqual<Integer>(AREA_FAMILY_EDITS, Length(P.Edits), EditLines(P));
  Assert.AreEqual<Integer>(6, Length(P.CallSites), 'S/C/B in uFamMain, two in Twice, inherited Area in TBigCircle');
  for var E: TTextEdit in P.Edits do
  begin
    Assert.IsTrue(E.ExpectText <> '', 'every edit is guarded');
    Assert.AreEqual<string>('change-signature:uFamShape.IShape.Area', E.AtomGroup, 'one atomic group');
  end;
end;

procedure TDLV210chgsigfamPlanTest.AnyMemberPlansTheSameFamily;
begin
  var Want:= EditLines(PlanChangeSignature(FStore, AddReq('uFamShape.IShape.Area')));
  for var T in ['uFamSquare.TSquare.Area', 'uFamCircle.TBigCircle.Area', 'uFamCircle.TCircle.Area'] do
  begin
    var P:= PlanChangeSignature(FStore, AddReq(T));
    Assert.AreEqual('none', ChangeSignatureRefusalCode(P.Refusal), T + ': ' + RenderChangeSignaturePlan(P));
    Assert.AreEqual(Want, EditLines(P), T);
  end;
end;

procedure TDLV210chgsigfamPlanTest.ReorderAppliesByPosition;
begin
  var R:= Req('uFamShape.IShape.Fit', csoReorder);
  R.NewOrder:= ['B', 'A'];
  var P:= PlanChangeSignature(FStore, R);
  Assert.AreEqual('none', ChangeSignatureRefusalCode(P.Refusal), RenderChangeSignaturePlan(P));
  Assert.Contains(Applied(P, 'core\uFamShape.pas'), '    procedure Fit(const B: string; A: Integer);' + CRLF);
  Assert.Contains(Applied(P, 'core\uFamCircle.pas'), CRLF + 'procedure TCircle.Fit(const B: string; A: Integer);' + CRLF);
  var S:= Applied(P, 'b\uFamSquare.pas');
  Assert.Contains(S, '    procedure Fit(const Y: string; X: Integer);' + CRLF);
  Assert.Contains(S, CRLF + 'procedure TSquare.Fit(const Y: string; X: Integer);' + CRLF);
  Assert.Contains(S, '  Fit(''q'', 1);' + CRLF);
  Assert.Contains(Applied(P, 'core\uFamMain.pas'), '  S.Fit(''a'', 4);' + CRLF + '  C.Fit(''b'', 5);' + CRLF);
end;

procedure TDLV210chgsigfamPlanTest.RemoveChecksEveryBody;
begin
  var R:= Req('uFamShape.IShape.Area', csoRemove);
  R.RemoveName:= 'Scale';
  ExpectRefused(R, csrParamRead);
  R:= Req('uFamSquare.TSquare.Area', csoRemove);
  R.RemoveName:= 'Side';
  ExpectRefused(R, csrParamRead);
  R:= Req('uFamCircle.TBigCircle.Tick', csoRemove);
  R.RemoveName:= 'N';
  var P:= PlanChangeSignature(FStore, R);
  Assert.AreEqual('none', ChangeSignatureRefusalCode(P.Refusal), RenderChangeSignaturePlan(P));
  var C:= Applied(P, 'core\uFamCircle.pas');
  Assert.Contains(C, '    procedure Tick; virtual;' + CRLF);
  Assert.Contains(C, '    procedure Tick; override;' + CRLF);
  Assert.Contains(C, CRLF + 'procedure TCircle.Tick;' + CRLF);
  Assert.Contains(C, CRLF + 'procedure TBigCircle.Tick;' + CRLF + 'begin' + CRLF + '  inherited;' + CRLF);
  Assert.Contains(Applied(P, 'core\uFamMain.pas'), '  C.Tick;' + CRLF + '  B.Tick;' + CRLF);
  Assert.AreEqual<Integer>(3, Length(P.CallSites), 'C.Tick, B.Tick and the bare inherited');
end;

procedure TDLV210chgsigfamPlanTest.RefuseMessageMethod;
begin
  ExpectRefused(AddReq('uFamCircle.TCircle.Note'), csrOverrideFamily);
  ExpectPlanned(AddReq('uFamCircle.TCircle.Tick'));
end;

procedure TDLV210chgsigfamPlanTest.RefuseOverrideOfBaseOutsideIndex;
begin
  ExpectRefused(AddReq('uFamCircle.TFamThread.Execute'), csrFamilyOutsideIndex);
  ExpectPlanned(AddReq('uFamCircle.TBigCircle.Tick'));
end;

procedure TDLV210chgsigfamPlanTest.RefuseResolutionClause;
begin
  ExpectRefused(AddReq('uFamCircle.TClause.DoPaint'), csrFamilyMismatch);   // DoPaint answers IPaint.Paint via a clause
  ExpectRefused(AddReq('uFamShape.IPaint.Paint'), csrFamilyMismatch);       // ... seen from the interface end
  ExpectPlanned(AddReq('uFamShape.IGrowOk.GrowOk'));
end;

procedure TDLV210chgsigfamPlanTest.RefuseUnansweredImplementor;
begin
  ExpectRefused(AddReq('uFamShape.IGrow.Grow'), csrFamilyOutsideIndex);
  var P:= PlanChangeSignature(FStore, AddReq('uFamShape.IGrowOk.GrowOk'));
  Assert.AreEqual('none', ChangeSignatureRefusalCode(P.Refusal), RenderChangeSignaturePlan(P));
  Assert.Contains(Applied(P, 'core\uFamCircle.pas'), CRLF + 'procedure TGrowOkComp.GrowOk(N: Integer; pFactor: Integer);' + CRLF);
end;

procedure TDLV210chgsigfamPlanTest.RefuseRemovedImplementor;
begin
  ExpectPlanned(AddReq('uFamShape.IShape.Area'));
  ExpectRefused(AddReq('uFamShape.IShape.Area'), csrFamilyOutsideIndex, FStore2);
  ExpectRefused(AddReq('uFamCircle.TCircle.Area'), csrFamilyOutsideIndex, FStore2);
  ExpectPlanned(AddReq('uFamCircle.TCircle.Plain'), FStore2);
end;

procedure TDLV210chgsigfamPlanTest.RefuseMemberOutsideRoots;
begin
  var R:= AddReq('uFamShape.IShape.Area');
  R.Roots:= [FFx.P('fam\core')];
  ExpectRefused(R, csrFamilyOutsideIndex);
  R.Target:= 'uFamCircle.TBigCircle.Tick';
  ExpectPlanned(R);
end;

procedure TDLV210chgsigfamPlanTest.FamilyWithLibraryNamesUnknownUnit;
begin
  var R:= AddReq('uFamCircle.TBigCircle.Tick');
  R.LibraryStore:= FLib;
  ExpectPlanned(R);
  Assert.Contains(string.Join('|', PlanChangeSignature(FStore, R).NotSeen), 'NotALib (uFamLone2.pas:6)');
  R.LibraryStore:= FLibFull;
  ExpectPlanned(R);
  Assert.AreEqual('', string.Join('|', PlanChangeSignature(FStore, R).NotSeen));
end;

procedure TDLV210chgsigfamPlanTest.UnresolvedNarrowedByUsesClosure;
begin
  ExpectRefused(AddReq('uFamCircle.TCircle.Spin'), csrAmbiguousCaller);      // no library: R04's rule
  var R:= AddReq('uFamCircle.TCircle.Spin');
  R.LibraryStore:= FLib;
  ExpectPlanned(R);                                                            // uFamLone sees LibRtl only
  R.Target:= 'uFamCircle.TCircle.Spin2';
  ExpectPlanned(R);                                                            // uFamLone2 uses an unknown unit
  Assert.Contains(string.Join('|', PlanChangeSignature(FStore, R).NotSeen), 'NotALib (uFamLone2.pas:6)');
  R.Target:= 'uFamCircle.TCircle.Spin3';
  ExpectRefused(R, csrAmbiguousCaller);                                        // uFamMain uses uFamCircle
  R.LibraryStore:= FLibFull;
  R.Target:= 'uFamCircle.TCircle.Spin2';
  ExpectPlanned(R);                                                            // NotALib is a library unit now
end;

{ Add with a given parameter declaration. }
function AddNamed(const pTarget, pDecl: string): TChangeSignatureRequest;
begin
  Result:= AddReq(pTarget);
  Result.AddDecl:= pDecl;
end;

procedure TDLV210chgsigfamPlanTest.RefuseAddedNameInUse;
begin
  ExpectRefused(AddNamed('uFamShape.IShape.Area', 'Side: Integer'), csrBadRequest);   // TSquare.Area(Side)
  ExpectRefused(AddNamed('uFamCircle.TCircle.Calc', 'Tmp: Integer'), csrBadRequest);  // var Tmp
  ExpectRefused(AddNamed('uFamCircle.TCircle.Calc', 'FTag: Integer'), csrBadRequest); // reads the field FTag
  ExpectPlanned(AddNamed('uFamCircle.TCircle.Calc', 'pExtra: Integer'));
  ExpectPlanned(AddNamed('uFamShape.IShape.Area', 'pExtra: Integer'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210chgsigfamPlanTest);

end.
