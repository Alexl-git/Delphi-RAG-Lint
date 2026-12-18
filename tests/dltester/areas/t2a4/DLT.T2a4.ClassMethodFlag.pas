unit DLT.T2a4.ClassMethodFlag;

/// <summary>The index tells a CLASS constructor / destructor (and every other `class` routine) from an instance
/// one: symbols.kind and is_class_method via `query --json`, `outline` (json and text) and `hover`.</summary>
/// <remarks>Twin of tests\autotest\run_class_method_flag.ps1 (22 checks -> 22 tests (the fixture-indexed check is its own test FixtureIndexed), same expectations; the
/// per-routine loops of cases B become [TestCase] rows). Category t2a4.</remarks>

interface

uses
  System.Generics.Collections,
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>run_class_method_flag.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a4')]
  TDLT2a4ClassMethodFlagTest = class
  strict private
    FWork: string;
    FDb: string;
    FUnit: string;
    FDocs: TObjectList<TJSONValue>;
    function RowOf(const pName: string): TJSONObject;
    function Flag(const pRow: TJSONObject): string;
    function Outline: string;
    function OutlineRow(const pQName: string): TJSONObject;
    function Hover(const pQName: string): TJSONObject;
  public
    /// <summary>Writes the fixture unit and indexes it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder and the parsed documents.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A0: the fixture unit was indexed (the .sqlite exists).</summary>
    [Test] procedure FixtureIndexed;
    /// <summary>A1: class constructor Create is kind=constructor.</summary>
    [Test] procedure ClassCtorKind;
    /// <summary>A2: class constructor Create is_class_method=True.</summary>
    [Test] procedure ClassCtorFlag;
    /// <summary>A3: class destructor Destroy is kind=destructor.</summary>
    [Test] procedure ClassDtorKind;
    /// <summary>A4: class destructor Destroy is_class_method=True.</summary>
    [Test] procedure ClassDtorFlag;
    /// <summary>B: a class function / procedure / operator stays kind=method.</summary>
    /// <param name="pName">Routine name.</param>
    [Test]
    [TestCase('Make', 'Make')]
    [TestCase('Touch', 'Touch')]
    [TestCase('Add', 'Add')]
    procedure ClassRoutineKindIsMethod(const pName: string);
    /// <summary>B: a class function / procedure / operator carries is_class_method=True.</summary>
    /// <param name="pName">Routine name.</param>
    [Test]
    [TestCase('Make', 'Make')]
    [TestCase('Touch', 'Touch')]
    [TestCase('Add', 'Add')]
    procedure ClassRoutineFlagTrue(const pName: string);
    /// <summary>C: POSITIVE CONTROL: instance constructor CreateInst is kind=constructor.</summary>
    [Test] procedure InstanceCtorKind;
    /// <summary>C: POSITIVE CONTROL: instance constructor CreateInst reads is_class_method=False.</summary>
    [Test] procedure InstanceCtorFlagFalse;
    /// <summary>C: POSITIVE CONTROL: instance destructor DestroyInst is kind=destructor.</summary>
    [Test] procedure InstanceDtorKind;
    /// <summary>C: POSITIVE CONTROL: instance destructor DestroyInst reads is_class_method=False.</summary>
    [Test] procedure InstanceDtorFlagFalse;
    /// <summary>C: POSITIVE CONTROL: procedure Plain reads is_class_method=False.</summary>
    [Test] procedure PlainFlagFalse;
    /// <summary>D: outline json: the class ctor is_class_method=True.</summary>
    [Test] procedure OutlineJsonClassCtor;
    /// <summary>D: outline json: the instance ctor is_class_method=False.</summary>
    [Test] procedure OutlineJsonInstanceCtor;
    /// <summary>D: outline text: the class ctor row is tagged [class].</summary>
    [Test] procedure OutlineTextClassTagged;
    /// <summary>D: outline text: the instance ctor row is NOT tagged [class].</summary>
    [Test] procedure OutlineTextInstanceNotTagged;
    /// <summary>E: hover names a class constructor "class constructor".</summary>
    [Test] procedure HoverClassCtor;
    /// <summary>E: hover names the instance constructor "constructor".</summary>
    [Test] procedure HoverInstanceCtor;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a4.Common;

function TDLT2a4ClassMethodFlagTest.RowOf(const pName: string): TJSONObject;
begin
  var Root: TJSONValue:= TT2a.Parse(TDLEngine.Run(['query', '--name', pName, '--db', FDb, '--json'], FWork).StdOut);
  FDocs.Add(Root);
  Result:= TT2a.Find(Root, 'name', pName);
end;

function TDLT2a4ClassMethodFlagTest.Flag(const pRow: TJSONObject): string;
begin
  Result:= if pRow = nil then '<not found>' else TT2a.Str(pRow, 'is_class_method');
end;

function TDLT2a4ClassMethodFlagTest.Outline: string;
begin
  Result:= TDLEngine.Run(['outline', '--file', FUnit, '--db', FDb], FWork).StdOut;
end;

function TDLT2a4ClassMethodFlagTest.OutlineRow(const pQName: string): TJSONObject;
begin
  var Root: TJSONValue:= TT2a.Parse(TDLEngine.Run(['outline', '--file', FUnit, '--db', FDb, '--format', 'json'], FWork).StdOut);
  FDocs.Add(Root);
  Result:= TT2a.Find(Root, 'qname', pQName);
end;

function TDLT2a4ClassMethodFlagTest.Hover(const pQName: string): TJSONObject;
begin
  var Root: TJSONValue:= TT2a.Parse(TDLEngine.Run(['hover', '--qname', pQName, '--db', FDb, '--format', 'json'], FWork).StdOut);
  FDocs.Add(Root);
  Result:= TT2a.FirstObject(Root);
end;

procedure TDLT2a4ClassMethodFlagTest.SetupFixture;
begin
  FDocs:= TObjectList<TJSONValue>.Create(True);
  FWork:= TDLWorkDir.New('clsmeth');
  FUnit:= TPath.Combine(FWork, 'ClsCtor.pas');
  TT2a.Put(FUnit, ['unit ClsCtor;', '', 'interface', '', 'type', '  TReg = class', '  public',
    '    class constructor Create;', '    class destructor Destroy;', '    constructor CreateInst;',
    '    destructor DestroyInst;', '    class function Make: TReg; static;', '    class procedure Touch;',
    '    procedure Plain;', '  end;', '', '  TVec = record', '    X: Integer;',
    '    class operator Add(const A, B: TVec): TVec;', '  end;', '', 'implementation', '',
    'class constructor TReg.Create;', 'begin', 'end;', '', 'class destructor TReg.Destroy;', 'begin', 'end;', '',
    'constructor TReg.CreateInst;', 'begin', 'end;', '', 'destructor TReg.DestroyInst;', 'begin', 'end;', '',
    'class function TReg.Make: TReg;', 'begin', '  Result := nil;', 'end;', '', 'class procedure TReg.Touch;',
    'begin', 'end;', '', 'procedure TReg.Plain;', 'begin', 'end;', '',
    'class operator TVec.Add(const A, B: TVec): TVec;', 'begin', '  Result.X := A.X + B.X;', 'end;', '', 'end.']);
  FDb:= TPath.Combine(FWork, 'clsctor.sqlite');
  TDLEngine.Run(['index', FUnit, '--db', FDb], FWork);
end;

procedure TDLT2a4ClassMethodFlagTest.FixtureIndexed;
begin
  Assert.IsTrue(TFile.Exists(FDb), 'fixture indexed');
end;

procedure TDLT2a4ClassMethodFlagTest.TearDownFixture;
begin
  FDocs.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a4ClassMethodFlagTest.ClassCtorKind;
begin
  Assert.AreEqual('constructor', TT2a.Str(RowOf('Create'), 'kind'), 'got kind');
end;

procedure TDLT2a4ClassMethodFlagTest.ClassCtorFlag;
begin
  Assert.AreEqual('true', Flag(RowOf('Create')), 'got is_class_method');
end;

procedure TDLT2a4ClassMethodFlagTest.ClassDtorKind;
begin
  Assert.AreEqual('destructor', TT2a.Str(RowOf('Destroy'), 'kind'), 'got kind');
end;

procedure TDLT2a4ClassMethodFlagTest.ClassDtorFlag;
begin
  Assert.AreEqual('true', Flag(RowOf('Destroy')), 'got is_class_method');
end;

procedure TDLT2a4ClassMethodFlagTest.ClassRoutineKindIsMethod;
begin
  Assert.AreEqual('method', TT2a.Str(RowOf(pName), 'kind'), 'got kind of ' + pName);
end;

procedure TDLT2a4ClassMethodFlagTest.ClassRoutineFlagTrue;
begin
  Assert.AreEqual('true', Flag(RowOf(pName)), 'got is_class_method of ' + pName);
end;

procedure TDLT2a4ClassMethodFlagTest.InstanceCtorKind;
begin
  Assert.AreEqual('constructor', TT2a.Str(RowOf('CreateInst'), 'kind'), 'got kind');
end;

procedure TDLT2a4ClassMethodFlagTest.InstanceCtorFlagFalse;
begin
  Assert.AreEqual('false', Flag(RowOf('CreateInst')), 'got is_class_method');
end;

procedure TDLT2a4ClassMethodFlagTest.InstanceDtorKind;
begin
  Assert.AreEqual('destructor', TT2a.Str(RowOf('DestroyInst'), 'kind'), 'got kind');
end;

procedure TDLT2a4ClassMethodFlagTest.InstanceDtorFlagFalse;
begin
  Assert.AreEqual('false', Flag(RowOf('DestroyInst')), 'got is_class_method');
end;

procedure TDLT2a4ClassMethodFlagTest.PlainFlagFalse;
begin
  Assert.AreEqual('false', Flag(RowOf('Plain')), 'got is_class_method');
end;

procedure TDLT2a4ClassMethodFlagTest.OutlineJsonClassCtor;
begin
  Assert.AreEqual('true', Flag(OutlineRow('ClsCtor.TReg.Create')), 'got is_class_method');
end;

procedure TDLT2a4ClassMethodFlagTest.OutlineJsonInstanceCtor;
begin
  Assert.AreEqual('false', Flag(OutlineRow('ClsCtor.TReg.CreateInst')), 'got is_class_method');
end;

procedure TDLT2a4ClassMethodFlagTest.OutlineTextClassTagged;
begin
  var Row: string:= '';
  for var L: string in Outline.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, '\sClsCtor\.TReg\.Create\s') then
    begin
      Row:= L;
      Break;
    end;
  Assert.IsTrue(TRegEx.IsMatch(Row, '\[class\]'), 'row: ' + Row);
end;

procedure TDLT2a4ClassMethodFlagTest.OutlineTextInstanceNotTagged;
begin
  var Row: string:= '';
  for var L: string in Outline.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, '\sClsCtor\.TReg\.CreateInst\s') then
    begin
      Row:= L;
      Break;
    end;
  Assert.IsTrue((Row <> '') and not TRegEx.IsMatch(Row, '\[class\]'), 'row: ' + Row);
end;

procedure TDLT2a4ClassMethodFlagTest.HoverClassCtor;
begin
  Assert.AreEqual('class constructor', TT2a.Str(Hover('ClsCtor.TReg.Create'), 'kind'), 'got kind');
end;

procedure TDLT2a4ClassMethodFlagTest.HoverInstanceCtor;
begin
  Assert.AreEqual('constructor', TT2a.Str(Hover('ClsCtor.TReg.CreateInst'), 'kind'), 'got kind');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a4ClassMethodFlagTest);

end.
