unit DLT.V210f26.ExtractInterface;

/// <summary>extract-interface options (2.1, lane F26): `--class TA,TB` extracts the members the classes have in common
/// (same name, same declaration) and adds the interface to every class; `--own-unit &lt;Name&gt;` puts the interface in a
/// NEW unit, the source units gain it in their uses and the project files register it. Golden plans, one test per named
/// refusal with a positive control, the exit-2 surface, and three --apply runs through the compile gate (same unit,
/// own unit, own unit rolled back).</summary>
/// <remarks>The fixture project (fixtures\ei2) is copied and indexed with `--library-db none` once for the plan tests
/// (they write nothing: checked); each apply test copies its own. The apply tests build with msbuild / dcc64 under one
/// TT4eDcc slot and pass with a SKIP text when rsvars.bat is missing. Category v210f26.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e8.Common,
  DLT.T4e8.RefactLab;

type
  /// <summary>extract-interface: several classes and --own-unit.</summary>
  [TestFixture]
  [Category('v210f26')]
  TDLV210f26ExtractInterfaceTest = class
  strict private
    FFx: TT4e8Fx;
    FLab: TT4e8Refact;
    FPlan: TT4e8Proj;
    FTreeBefore: string;
    function Base(const pP: TT4e8Proj): TArray<string>;
  public
    /// <summary>Copies and indexes the fixture project for the plan tests.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Checks the plans wrote nothing, removes the gate scratch the run caused and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Golden: TCircle,TSquare -> IShape in the same unit: Area, Name, Origin, Kind and the property Size with its
    /// accessors go in, in the first class's order and text; Scale (Double vs Integer) is signature-mismatch, Radius
    /// not-common, Make class-member; both heritages gain IShape. Control: TCircle alone takes Radius and Scale.</summary>
    [Test] procedure GoldenTwoClassesSameUnit;
    /// <summary>Two plans of the same request carry the same GUID and text.</summary>
    [Test] procedure PlanIsDeterministic;
    /// <summary>--members Scale on TCircle,TSquare: every member asked for was left out (signature-mismatch), refused
    /// no-common-members. Control: --members Area is planned with Area alone.</summary>
    [Test] procedure RefuseSignatureMismatchOnly;
    /// <summary>TCircle,TLonely share nothing: no-common-members. Control: TCircle,TSquare is planned.</summary>
    [Test] procedure RefuseNoCommonMembers;
    /// <summary>TCircle,TTriangle live in two units: classes-in-different-units without --own-unit. Control: with
    /// --own-unit the same pair is planned, both source units gain the uses entry and the heritage.</summary>
    [Test] procedure RefuseDifferentUnitsUnlessOwnUnit;
    /// <summary>TCircle,TBox: the generic class refuses generic-class, the reason naming TBox. Control: the plan of
    /// TCircle,TSquare is not refused.</summary>
    [Test] procedure RefuseGenericClassNamed;
    /// <summary>Golden: TCircle,TSquare -> IShape --own-unit Ei2ShapeIntf: the new unit's text, its uses (Ei2Geo, found
    /// through the index), Kind left out names-source-type (TShapeKind is declared in the source unit), the source unit
    /// gains the uses entry, the .dpr an `in` entry before the last one, the .dproj a DCCReference.</summary>
    [Test] procedure GoldenOwnUnit;
    /// <summary>One class --own-unit: the default name ICircle, the used members, Kind names-source-type. Control: the
    /// same class without --own-unit takes Kind.</summary>
    [Test] procedure OwnUnitOneClass;
    /// <summary>--own-unit Ei2Geo names a unit that exists: own-unit-exists. Control: another name is planned.</summary>
    [Test] procedure RefuseOwnUnitExists;
    /// <summary>A package project (.dpk main source): own-unit-package. Control: the same project without --own-unit is
    /// planned.</summary>
    [Test] procedure RefuseOwnUnitPackage;
    /// <summary>Exit 2: a class named twice, several classes without --name, an --own-unit name that is not an
    /// identifier, --own-unit or several classes with --retype-consumer. Control: the valid request exits 0.</summary>
    [Test] procedure ExitTwoSurface;
    /// <summary>--apply of TCircle,TSquare -> IShape: applied, the planned text and both heritages are the only change,
    /// the program prints what it printed, a NEW program calls both classes through IShape.</summary>
    [Test] procedure ApplyTwoClassesSameUnit;
    /// <summary>--apply --own-unit: the new file holds the planned text byte for byte, the .dpr / .dproj register it, the
    /// program prints what it printed, a NEW program uses IShape from the new unit.</summary>
    [Test] procedure ApplyOwnUnit;
    /// <summary>--apply --own-unit with a failing after build (DRAGLINT_GATE_TEST_BREAK=1): exit 1, rolled back, the new
    /// file is gone and the tree is byte- and time-identical.</summary>
    [Test] procedure ApplyOwnUnitRollsBack;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.DateUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Temp,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T4e.Dcc;

const
  CRLF = #13#10;
  FIXTURE = 'tests\dltester\areas\v210f26\fixtures\ei2';
  EXIT_USAGE = 2;
  EXIT_REFUSED = 1;
  GATE_ENV = 'DRAGLINT_GATE_TEST_BREAK';
  SKIP_TEXT = 'SKIP the apply half: no rsvars.bat';

  GOLDEN_SAME =
    '  /// <summary>The members TCircle, TSquare have in common (drag-lint extract-interface).</summary>' + CRLF +
    '  IShape = interface' + CRLF +
    '    [''{GUID}'']' + CRLF +
    '    function Area: Double;' + CRLF +
    '    function Name: string;' + CRLF +
    '    function Origin: TPoint2;' + CRLF +
    '    function Kind: TShapeKind;' + CRLF +
    '    function GetSize: Integer;' + CRLF +
    '    procedure SetSize(pValue: Integer);' + CRLF +
    '    property Size: Integer read GetSize write SetSize;' + CRLF +
    '  end;' + CRLF +
    CRLF;

  GOLDEN_UNIT =
    'unit Ei2ShapeIntf;' + CRLF +
    CRLF +
    'interface' + CRLF +
    CRLF +
    'uses' + CRLF +
    '  Ei2Geo;' + CRLF +
    CRLF +
    'type' + CRLF +
    '  /// <summary>The members TCircle, TSquare have in common (drag-lint extract-interface).</summary>' + CRLF +
    '  IShape = interface' + CRLF +
    '    [''{GUID}'']' + CRLF +
    '    function Area: Double;' + CRLF +
    '    function Name: string;' + CRLF +
    '    function Origin: TPoint2;' + CRLF +
    '    function GetSize: Integer;' + CRLF +
    '    procedure SetSize(pValue: Integer);' + CRLF +
    '    property Size: Integer read GetSize write SetSize;' + CRLF +
    '  end;' + CRLF +
    CRLF +
    'implementation' + CRLF +
    CRLF +
    'end.' + CRLF;

  PROOF_SAME =
    'program Ei2Proof;' + CRLF + '{$APPTYPE CONSOLE}' + CRLF + 'uses Ei2Shapes;' + CRLF +
    'var S: IShape;' + CRLF + 'begin' + CRLF +
    '  S:= TSquare.Create;' + CRLF + '  S.Size:= 3;' + CRLF + '  Write(S.Name, '' '', Round(S.Area), '' '');' + CRLF +
    '  S:= TCircle.Create;' + CRLF + '  S.Size:= 2;' + CRLF + '  Write(S.Name, '' '', Round(S.Area), '' '', S.Origin.X);' + CRLF +
    'end.' + CRLF;

  PROOF_UNIT =
    'program Ei2Proof;' + CRLF + '{$APPTYPE CONSOLE}' + CRLF + 'uses Ei2Shapes, Ei2ShapeIntf;' + CRLF +
    'var S: IShape;' + CRLF + 'begin' + CRLF +
    '  S:= TSquare.Create;' + CRLF + '  S.Size:= 3;' + CRLF + '  Write(S.Name, '' '', Round(S.Area), '' '');' + CRLF +
    '  S:= TCircle.Create;' + CRLF + '  S.Size:= 2;' + CRLF + '  Write(S.Name, '' '', Round(S.Area), '' '', S.Origin.X);' + CRLF +
    'end.' + CRLF;

  PROOF_OUT = 'square 9 circle 12 2';

{ The plan text with its GUID replaced: the GUID is a hash, the golden holds the shape. }
function NoGuid(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '\[''\{[0-9A-Fa-f-]{36}\}''\]', '[''{GUID}'']');
end;

{ The names of a plan's members, comma-joined, in order. }
function MemberNames(pJ: TJSONValue): string;
begin
  Result:= '';
  var A: TJSONArray:= TT4e8Refact.Arr(pJ, 'members');
  if A = nil then Exit;
  for var E: TJSONValue in A do
    Result:= Result + (if Result = '' then '' else ',') + E.GetValue<string>('name', '');
end;

{ The left-out kind of one member of a plan; '' when it is not left out. }
function LeftKind(pJ: TJSONValue; const pName: string): string;
begin
  Result:= '';
  var A: TJSONArray:= TT4e8Refact.Arr(pJ, 'left_out');
  if A = nil then Exit;
  for var E: TJSONValue in A do
    if SameText(E.GetValue<string>('name', ''), pName) then Exit(E.GetValue<string>('left_kind', ''));
end;

{ The edits' `after` texts of the plan's file entry whose path ends in pTail, joined by line breaks. }
function FileAfter(pJ: TJSONValue; const pTail: string): string;
begin
  Result:= '';
  var A: TJSONArray:= TT4e8Refact.Arr(pJ, 'files');
  if A = nil then Exit;
  for var F: TJSONValue in A do
    if F.GetValue<string>('path', '').EndsWith(pTail, True) then
    begin
      Result:= '[' + F.GetValue<string>('change', '') + ']';
      var Es: TJSONArray:= F.GetValue<TJSONArray>('edits', nil);
      if Es <> nil then
        for var E: TJSONValue in Es do
          Result:= Result + CRLF + E.GetValue<string>('after', '');
    end;
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function ProgOut(const pExe: string): string;
begin
  Result:= '';
  if TFile.Exists(pExe) then Result:= TDLProcess.Run(pExe, [], TPath.GetDirectoryName(pExe)).StdOut.Trim;
end;

function TDLV210f26ExtractInterfaceTest.Base(const pP: TT4e8Proj): TArray<string>;
begin
  Result:= ['extract-interface', '--db', pP.Db, '--project', pP.Proj, '--library-db', 'none', '--format', 'json'];
end;

procedure TDLV210f26ExtractInterfaceTest.SetupFixture;
begin
  FFx:= TT4e8Fx.Create('v210f26');
  FLab:= TT4e8Refact.Create(FFx, FIXTURE, 'Ei2.dproj');
  FPlan:= FLab.NewProject('plan');
  FTreeBefore:= TT4e8Refact.TreeHash(FPlan.Dir);
end;

procedure TDLV210f26ExtractInterfaceTest.TearDownFixture;
begin
  var Changed: Boolean:= TT4e8Refact.TreeHash(FPlan.Dir) <> FTreeBefore;
  for var D: string in TDirectory.GetDirectories(TPath.Combine(TDLTemp.Run.Root, 'tmp'), 'draglint_cyclefix_*') do
    if TFile.Exists(TPath.Combine(D, 'mirror\Ei2.dproj')) then
      try
        TDirectory.Delete(D, True);
      except  // dl:ok try-except-swallowed -- a locked gate log must not fail the area; the folder is the engine's kept scratch
        on EInOutError do Continue;
      end;
  FreeAndNil(FLab);
  FreeAndNil(FFx);
  Assert.IsFalse(Changed, 'a plan run changed the fixture tree');
end;

procedure TDLV210f26ExtractInterfaceTest.GoldenTwoClassesSameUnit;
begin
  var R: TC4Res:= FLab.RunJson(Base(FPlan) + ['--class', 'TCircle,TSquare', '--name', 'IShape', '--plan']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual('', TT4e8Refact.Str(R.J, 'refusal.kind'), TT4e8Refact.Str(R.J, 'refusal.reason'));
  Assert.AreEqual('Area,Name,Origin,Kind,Size', MemberNames(R.J), 'members');
  Assert.AreEqual('signature-mismatch', LeftKind(R.J, 'Scale'), 'Scale');
  Assert.AreEqual('not-common', LeftKind(R.J, 'Radius'), 'Radius');
  Assert.AreEqual('class-member', LeftKind(R.J, 'Make'), 'Make');
  Assert.AreEqual(GOLDEN_SAME, NoGuid(TT4e8Refact.Str(R.J, 'text')), 'interface text');
  Assert.AreEqual(2, TT4e8Refact.ArrLen(R.J, 'classes'), 'classes');
  var H: TJSONArray:= TT4e8Refact.Arr(R.J, 'heritage');
  Assert.IsNotNull(H, 'heritage list');
  Assert.AreEqual(2, H.Count, 'heritage entries');
  Assert.AreEqual('TCircle = class(TInterfacedObject, IShape)', H.Items[0].GetValue<string>('after', ''), 'TCircle heritage');
  Assert.AreEqual('TSquare = class(TInterfacedObject, IShape)', H.Items[1].GetValue<string>('after', ''), 'TSquare heritage');
  { control: one class is a "used members" plan, so Radius and Scale go in }
  var One: TC4Res:= FLab.RunJson(Base(FPlan) + ['--class', 'TCircle', '--plan']);
  Assert.AreEqual(0, One.Code, One.Out);
  Assert.IsTrue(Rx(MemberNames(One.J), '\bRadius\b') and Rx(MemberNames(One.J), '\bScale\b'), MemberNames(One.J));
  Assert.AreNotEqual(GOLDEN_SAME, NoGuid(TT4e8Refact.Str(One.J, 'text')), 'the golden compare is blind');
end;

procedure TDLV210f26ExtractInterfaceTest.PlanIsDeterministic;
begin
  var A: TC4Res:= FLab.RunJson(Base(FPlan) + ['--class', 'TCircle,TSquare', '--name', 'IShape', '--plan']);
  var B: TC4Res:= FLab.RunJson(Base(FPlan) + ['--class', 'TCircle,TSquare', '--name', 'IShape', '--plan']);
  Assert.AreEqual(0, A.Code, A.Out);
  Assert.AreNotEqual('', TT4e8Refact.Str(A.J, 'guid'), 'no guid');
  Assert.AreEqual(TT4e8Refact.Str(A.J, 'guid'), TT4e8Refact.Str(B.J, 'guid'), 'guid');
  Assert.AreEqual(TT4e8Refact.Str(A.J, 'text'), TT4e8Refact.Str(B.J, 'text'), 'text');
end;

procedure TDLV210f26ExtractInterfaceTest.RefuseSignatureMismatchOnly;
begin
  var R: TC4Res:= FLab.RunJson(Base(FPlan) + ['--class', 'TCircle,TSquare', '--name', 'IShape', '--members', 'Scale', '--plan']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual('no-common-members', TT4e8Refact.Str(R.J, 'refusal.kind'), R.Out);
  Assert.AreEqual('signature-mismatch', LeftKind(R.J, 'Scale'), 'Scale');
  var C: TC4Res:= FLab.RunJson(Base(FPlan) + ['--class', 'TCircle,TSquare', '--name', 'IShape', '--members', 'Area', '--plan']);
  Assert.AreEqual('', TT4e8Refact.Str(C.J, 'refusal.kind'), C.Out);
  Assert.AreEqual('Area', MemberNames(C.J), 'control members');
end;

procedure TDLV210f26ExtractInterfaceTest.RefuseNoCommonMembers;
begin
  var R: TC4Res:= FLab.RunJson(Base(FPlan) + ['--class', 'TCircle,TLonely', '--name', 'IX', '--plan']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual('no-common-members', TT4e8Refact.Str(R.J, 'refusal.kind'), R.Out);
  var C: TC4Res:= FLab.RunJson(Base(FPlan) + ['--class', 'TCircle,TSquare', '--name', 'IX', '--plan']);
  Assert.AreEqual('', TT4e8Refact.Str(C.J, 'refusal.kind'), C.Out);
end;

procedure TDLV210f26ExtractInterfaceTest.RefuseDifferentUnitsUnlessOwnUnit;
begin
  var R: TC4Res:= FLab.RunJson(Base(FPlan) + ['--class', 'TCircle,TTriangle', '--name', 'IFigure', '--plan']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual('classes-in-different-units', TT4e8Refact.Str(R.J, 'refusal.kind'), R.Out);
  var C: TC4Res:= FLab.RunJson(Base(FPlan) + ['--class', 'TCircle,TTriangle', '--name', 'IFigure', '--own-unit', 'Ei2FigIntf', '--plan']);
  Assert.AreEqual(0, C.Code, C.Out);
  Assert.AreEqual('', TT4e8Refact.Str(C.J, 'refusal.kind'), TT4e8Refact.Str(C.J, 'refusal.reason'));
  Assert.AreEqual('Area,Name', MemberNames(C.J), 'common members');
  Assert.IsTrue(Rx(FileAfter(C.J, '\Ei2Shapes.pas'), 'TCircle = class\(TInterfacedObject, IFigure\)') and
    Rx(FileAfter(C.J, '\Ei2Shapes.pas'), '(?m)^\s*Ei2FigIntf,'), FileAfter(C.J, '\Ei2Shapes.pas'));
  Assert.IsTrue(Rx(FileAfter(C.J, '\Ei2Other.pas'), 'TTriangle = class\(TInterfacedObject, IFigure\)') and
    Rx(FileAfter(C.J, '\Ei2Other.pas'), '\bEi2FigIntf;'), FileAfter(C.J, '\Ei2Other.pas'));
  Assert.AreEqual('[new]', FileAfter(C.J, '\Ei2FigIntf.pas'), 'the new unit');
end;

procedure TDLV210f26ExtractInterfaceTest.RefuseGenericClassNamed;
begin
  var R: TC4Res:= FLab.RunJson(Base(FPlan) + ['--class', 'TCircle,TBox', '--name', 'IX', '--plan']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual('generic-class', TT4e8Refact.Str(R.J, 'refusal.kind'), R.Out);
  Assert.IsTrue(Rx(TT4e8Refact.Str(R.J, 'refusal.reason'), '\bTBox\b'), TT4e8Refact.Str(R.J, 'refusal.reason'));
  var C: TC4Res:= FLab.RunJson(Base(FPlan) + ['--class', 'TCircle,TSquare', '--name', 'IX', '--plan']);
  Assert.AreEqual('', TT4e8Refact.Str(C.J, 'refusal.kind'), C.Out);
end;

procedure TDLV210f26ExtractInterfaceTest.GoldenOwnUnit;
begin
  var R: TC4Res:= FLab.RunJson(Base(FPlan) + ['--class', 'TCircle,TSquare', '--name', 'IShape', '--own-unit', 'Ei2ShapeIntf', '--plan']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual('', TT4e8Refact.Str(R.J, 'refusal.kind'), TT4e8Refact.Str(R.J, 'refusal.reason'));
  Assert.AreEqual('Area,Name,Origin,Size', MemberNames(R.J), 'members');
  Assert.AreEqual('names-source-type', LeftKind(R.J, 'Kind'), 'Kind');
  Assert.AreEqual(GOLDEN_UNIT, NoGuid(TT4e8Refact.Str(R.J, 'own_unit.text')), 'the new unit');
  Assert.IsTrue(TT4e8Refact.Str(R.J, 'own_unit.path').EndsWith('\Ei2ShapeIntf.pas', True), TT4e8Refact.Str(R.J, 'own_unit.path'));
  { edits in ascending line order: the uses entry (a line inserted after `uses`), then each heritage }
  Assert.AreEqual('[edit]' + CRLF + '  Ei2ShapeIntf,' + CRLF + '  TCircle = class(TInterfacedObject, IShape)' + CRLF +
    '  TSquare = class(TInterfacedObject, IShape)', FileAfter(R.J, '\Ei2Shapes.pas'), 'the source unit');
  Assert.AreEqual('[edit]' + CRLF + '  Ei2ShapeIntf in ''Ei2ShapeIntf.pas'',', FileAfter(R.J, '\Ei2.dpr'), 'the .dpr');
  Assert.IsTrue(Rx(FileAfter(R.J, '\Ei2.dproj'), '<DCCReference Include="Ei2ShapeIntf.pas"/>'), FileAfter(R.J, '\Ei2.dproj'));
  Assert.AreEqual('[new]', FileAfter(R.J, '\Ei2ShapeIntf.pas'), 'the new unit entry');
  { control: in the same unit TShapeKind is in scope, so Kind goes in }
  var C: TC4Res:= FLab.RunJson(Base(FPlan) + ['--class', 'TCircle,TSquare', '--name', 'IShape', '--plan']);
  Assert.AreEqual('', LeftKind(C.J, 'Kind'), 'Kind in the same unit');
end;

procedure TDLV210f26ExtractInterfaceTest.OwnUnitOneClass;
begin
  var R: TC4Res:= FLab.RunJson(Base(FPlan) + ['--class', 'TCircle', '--own-unit', 'Ei2CircleIntf', '--plan']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual('', TT4e8Refact.Str(R.J, 'refusal.kind'), TT4e8Refact.Str(R.J, 'refusal.reason'));
  Assert.AreEqual('ICircle', TT4e8Refact.Str(R.J, 'interface'), 'name');
  Assert.AreEqual('Area,Name,Origin,Scale,Radius,Size', MemberNames(R.J), 'members');
  Assert.AreEqual('names-source-type', LeftKind(R.J, 'Kind'), 'Kind');
  Assert.AreEqual('class-member', LeftKind(R.J, 'Make'), 'Make');
  Assert.IsTrue(Rx(TT4e8Refact.Str(R.J, 'own_unit.text'), '^unit Ei2CircleIntf;'), TT4e8Refact.Str(R.J, 'own_unit.text'));
  var C: TC4Res:= FLab.RunJson(Base(FPlan) + ['--class', 'TCircle', '--plan']);
  Assert.AreEqual('', LeftKind(C.J, 'Kind'), 'Kind without --own-unit');
  Assert.AreEqual('', TT4e8Refact.Str(C.J, 'own_unit.text'), 'no own unit without the flag');
end;

procedure TDLV210f26ExtractInterfaceTest.RefuseOwnUnitExists;
begin
  var R: TC4Res:= FLab.RunJson(Base(FPlan) + ['--class', 'TCircle,TSquare', '--name', 'IShape', '--own-unit', 'Ei2Geo', '--plan']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual('own-unit-exists', TT4e8Refact.Str(R.J, 'refusal.kind'), R.Out);
  var C: TC4Res:= FLab.RunJson(Base(FPlan) + ['--class', 'TCircle,TSquare', '--name', 'IShape', '--own-unit', 'Ei2Fresh', '--plan']);
  Assert.AreEqual('', TT4e8Refact.Str(C.J, 'refusal.kind'), C.Out);
end;

procedure TDLV210f26ExtractInterfaceTest.RefuseOwnUnitPackage;
begin
  var P: TT4e8Proj:= FLab.NewProject('package');
  TFile.WriteAllText(TPath.Combine(P.Dir, 'Ei2Pkg.dpk'), 'package Ei2Pkg;' + CRLF + 'contains' + CRLF + '  Ei2Shapes in ''Ei2Shapes.pas'';' + CRLF +
    'end.' + CRLF, TEncoding.ASCII);
  var Pkg: string:= TPath.Combine(P.Dir, 'Ei2Pkg.dproj');
  TFile.WriteAllText(Pkg, TFile.ReadAllText(P.Proj, TEncoding.ASCII).Replace('Ei2.dpr', 'Ei2Pkg.dpk'), TEncoding.ASCII);
  var Args: TArray<string>:= ['extract-interface', '--db', P.Db, '--project', Pkg, '--library-db', 'none', '--format', 'json',
    '--class', 'TCircle,TSquare', '--name', 'IShape'];
  var R: TC4Res:= FLab.RunJson(Args + ['--own-unit', 'Ei2PkgIntf', '--plan']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual('own-unit-package', TT4e8Refact.Str(R.J, 'refusal.kind'), R.Out);
  var C: TC4Res:= FLab.RunJson(Args + ['--plan']);
  Assert.AreEqual('', TT4e8Refact.Str(C.J, 'refusal.kind'), C.Out);
end;

procedure TDLV210f26ExtractInterfaceTest.ExitTwoSurface;
begin
  var B: TArray<string>:= Base(FPlan);
  Assert.AreEqual(EXIT_USAGE, FLab.RunJson(B + ['--class', 'TCircle,TCircle', '--name', 'IX', '--plan']).Code, 'a class named twice');
  Assert.AreEqual(EXIT_USAGE, FLab.RunJson(B + ['--class', 'TCircle,TSquare', '--plan']).Code, 'several classes without --name');
  Assert.AreEqual(EXIT_USAGE, FLab.RunJson(B + ['--class', 'TCircle', '--own-unit', 'Bad Name', '--plan']).Code, 'a bad unit name');
  Assert.AreEqual(EXIT_USAGE, FLab.RunJson(B + ['--class', 'TCircle', '--own-unit', 'Ei2X', '--retype-consumer', 'RunAll.p', '--plan']).Code,
    '--own-unit with --retype-consumer');
  Assert.AreEqual(EXIT_USAGE, FLab.RunJson(B + ['--class', 'TCircle,TSquare', '--name', 'IX', '--retype-consumer', 'RunAll.p', '--plan']).Code,
    'several classes with --retype-consumer');
  Assert.AreEqual(0, FLab.RunJson(B + ['--class', 'TCircle,TSquare', '--name', 'IX', '--own-unit', 'Ei2Ok', '--plan']).Code, 'control');
end;

procedure TDLV210f26ExtractInterfaceTest.ApplyTwoClassesSameUnit;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass(SKIP_TEXT);
    Exit;
  end;
  var P: TT4e8Proj:= FLab.NewProject('apply_same');
  var UnitPath: string:= TPath.Combine(P.Dir, 'Ei2Shapes.pas');
  var Orig: string:= TFile.ReadAllText(UnitPath, TEncoding.ASCII);
  Assert.IsTrue(FLab.Build(P.Proj, 'same0'), 'the untouched program builds');
  var Exe: string:= TPath.Combine(P.Dir, 'Win64\Debug\Ei2.exe');
  var Out1: string:= ProgOut(Exe);
  var Req: TArray<string>:= Base(P) + ['--class', 'TCircle,TSquare', '--name', 'IShape'];
  var Planned: TC4Res:= FLab.RunJson(Req + ['--plan']);
  var PText: string:= TT4e8Refact.Str(Planned.J, 'text');
  var Ap: TC4Res:= FLab.RunJson(Req + ['--apply'], True);
  Assert.IsTrue((Ap.Code = 0) and TT4e8Refact.IsTrue(Ap.J, 'applied'), 'exit ' + Ap.Code.ToString + '; ' + TT4e8Refact.Str(Ap.J, 'gate.refusal') + ' ' +
    TT4e8Refact.Str(Ap.J, 'gate.detail'));
  var T: string:= TFile.ReadAllText(UnitPath, TEncoding.ASCII);
  Assert.IsTrue((PText <> '') and T.Contains(PText), 'the planned text is in the unit');
  Assert.AreEqual(Orig, T.Replace(PText, '').Replace(', IShape)', ')'), 'the change is the plan text and the two heritages');
  Assert.AreEqual(0, TT4e8Refact.BareLf(UnitPath), 'bare LF');
  var Out2: string:= ProgOut(Exe);
  Assert.IsTrue((Out1 <> '') and (Out1 = Out2), '[' + Out1 + '] vs [' + Out2 + ']');
  TFile.WriteAllText(TPath.Combine(P.Dir, 'Ei2Proof.dpr'), PROOF_SAME, TEncoding.ASCII);
  var Pr: TDLProcResult:= TT4e8.GatedBat(FFx.Work, 'proof_same.bat', ['cd /d "' + P.Dir + '"', 'dcc64 -B -Q Ei2Proof.dpr']);
  Assert.IsTrue(Pr.StdOut.Contains('BUILD_EXITCODE=0'), TT4e8.Tail(Pr.StdOut, 4));
  Assert.AreEqual(PROOF_OUT, ProgOut(TPath.Combine(P.Dir, 'Ei2Proof.exe')), 'calls through IShape');
end;

procedure TDLV210f26ExtractInterfaceTest.ApplyOwnUnit;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass(SKIP_TEXT);
    Exit;
  end;
  var P: TT4e8Proj:= FLab.NewProject('apply_unit');
  Assert.IsTrue(FLab.Build(P.Proj, 'unit0'), 'the untouched program builds');
  var Exe: string:= TPath.Combine(P.Dir, 'Win64\Debug\Ei2.exe');
  var Out1: string:= ProgOut(Exe);
  var Req: TArray<string>:= Base(P) + ['--class', 'TCircle,TSquare', '--name', 'IShape', '--own-unit', 'Ei2ShapeIntf'];
  var Planned: TC4Res:= FLab.RunJson(Req + ['--plan']);
  var UText: string:= TT4e8Refact.Str(Planned.J, 'own_unit.text');
  var Ap: TC4Res:= FLab.RunJson(Req + ['--apply'], True);
  Assert.IsTrue((Ap.Code = 0) and TT4e8Refact.IsTrue(Ap.J, 'applied'), 'exit ' + Ap.Code.ToString + '; ' + TT4e8Refact.Str(Ap.J, 'gate.refusal') + ' ' +
    TT4e8Refact.Str(Ap.J, 'gate.detail'));
  var NewPath: string:= TPath.Combine(P.Dir, 'Ei2ShapeIntf.pas');
  Assert.IsTrue(TFile.Exists(NewPath), 'the new unit exists');
  Assert.AreEqual(UText, TFile.ReadAllText(NewPath, TEncoding.ASCII), 'the new unit holds the planned text');
  Assert.AreEqual(0, TT4e8Refact.BareLf(NewPath), 'bare LF in the new unit');
  Assert.IsTrue(Rx(TFile.ReadAllText(TPath.Combine(P.Dir, 'Ei2.dpr'), TEncoding.ASCII), 'Ei2ShapeIntf in ''Ei2ShapeIntf\.pas'',\s*Ei2Run in'), 'the .dpr');
  Assert.IsTrue(Rx(TFile.ReadAllText(P.Proj, TEncoding.ASCII), '<DCCReference Include="Ei2ShapeIntf\.pas"/>'), 'the .dproj');
  Assert.IsTrue(Rx(TFile.ReadAllText(TPath.Combine(P.Dir, 'Ei2Shapes.pas'), TEncoding.ASCII), 'uses\s+Ei2ShapeIntf,\s+Ei2Geo;'), 'the source uses');
  var Out2: string:= ProgOut(Exe);
  Assert.IsTrue((Out1 <> '') and (Out1 = Out2), '[' + Out1 + '] vs [' + Out2 + ']');
  TFile.WriteAllText(TPath.Combine(P.Dir, 'Ei2Proof.dpr'), PROOF_UNIT, TEncoding.ASCII);
  var Pr: TDLProcResult:= TT4e8.GatedBat(FFx.Work, 'proof_unit.bat', ['cd /d "' + P.Dir + '"', 'dcc64 -B -Q Ei2Proof.dpr']);
  Assert.IsTrue(Pr.StdOut.Contains('BUILD_EXITCODE=0'), TT4e8.Tail(Pr.StdOut, 4));
  Assert.AreEqual(PROOF_OUT, ProgOut(TPath.Combine(P.Dir, 'Ei2Proof.exe')), 'calls through IShape from the new unit');
end;

procedure TDLV210f26ExtractInterfaceTest.ApplyOwnUnitRollsBack;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass(SKIP_TEXT);
    Exit;
  end;
  var P: TT4e8Proj:= FLab.NewProject('rollback_unit');
  var Before: string:= TT4e8Refact.TreeHash(P.Dir);
  SetEnvironmentVariable(GATE_ENV, '1');
  var Rb: TC4Res;
  try
    Rb:= FLab.RunJson(Base(P) + ['--class', 'TCircle,TSquare', '--name', 'IShape', '--own-unit', 'Ei2ShapeIntf', '--apply'], True);
  finally
    SetEnvironmentVariable(GATE_ENV, nil);
  end;
  Assert.AreEqual(EXIT_REFUSED, Rb.Code, Rb.Out);
  Assert.AreEqual('compile-error', TT4e8Refact.Str(Rb.J, 'gate.refusal'), TT4e8Refact.Str(Rb.J, 'gate.detail'));
  Assert.IsTrue(TT4e8Refact.IsTrue(Rb.J, 'gate.rolled_back'), 'rolled back');
  Assert.IsFalse(TFile.Exists(TPath.Combine(P.Dir, 'Ei2ShapeIntf.pas')), 'the new unit is gone');
  Assert.AreEqual(Before, TT4e8Refact.TreeHash(P.Dir), 'the tree is identical');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210f26ExtractInterfaceTest);

end.
