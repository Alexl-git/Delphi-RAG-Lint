unit DLT.T2a1.AncestorsAliasTargetName;

/// <summary>`query ancestors --of` answers for the alias TARGET as well as the alias NAME (the cxButtons shape
/// `TAliasHop = TAliasRoot; TAliasChild = class(TAliasHop)`), a strong alias is no ancestor, and the ancestor rows gain a
/// resolved_name FIELD, not a second ROW.</summary>
/// <remarks>Twin of tests\autotest\run_ancestors_alias_target_name.ps1 (13 checks -> 13 tests, same expectations; the
/// old runner's sqlite3.dll reads are the `sql` verb here). Category t2a1.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.JSON;

type
  /// <summary>run_ancestors_alias_target_name.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a1')]
  TDLT2a1AncestorsAliasTargetNameTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexExit: Integer;
    function Descends(const pName, pOf: string): string;
    function AncestorRows(const pName: string): TJSONArray;
    function Names(pRows: TJSONArray): TArray<string>;
  public
    /// <summary>Writes the fixture and indexes it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>precondition: TAliasHop is indexed as kind type.</summary>
    [Test] procedure PreconditionAliasIsType;
    /// <summary>precondition: the alias row owns a type_ancestors edge to TAliasRoot.</summary>
    [Test] procedure PreconditionAliasEdge;
    /// <summary>CASE A TAliasChild --of TAliasRoot is true.</summary>
    [Test] procedure CaseAChildOfRoot;
    /// <summary>CASE A2 TAliasLeaf --of TAliasRoot is true.</summary>
    [Test] procedure CaseA2LeafOfRoot;
    /// <summary>CASE B TAliasChild --of TAliasHop stays true.</summary>
    [Test] procedure CaseBChildOfHop;
    /// <summary>CASE B the ancestor list still contains TAliasHop.</summary>
    [Test] procedure CaseBListContainsHop;
    /// <summary>P positive control TAliasChild --of TAliasBase is true.</summary>
    [Test] procedure PControlChildOfBase;
    /// <summary>N1 a strong alias is no ancestor.</summary>
    [Test] procedure N1StrongAliasNotAncestor;
    /// <summary>N2 an unknown ancestor is false.</summary>
    [Test] procedure N2UnknownAncestorFalse;
    /// <summary>S1 no ancestor name is listed twice.</summary>
    [Test] procedure S1NoDuplicateNames;
    /// <summary>S2 the TAliasHop row carries resolved_name TAliasRoot.</summary>
    [Test] procedure S2HopRowResolvedName;
    /// <summary>S2 a plain resolved class row carries an empty resolved_name.</summary>
    [Test] procedure S2PlainRowEmptyResolvedName;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a1,
  DLT.FX;

const
  FIXTURE = '''
unit AliasHop;
interface
type
  TAliasBase = class(TPersistent)
  end;
  TAliasRoot = class(TAliasBase)
  private
    FRootMark: Integer;
  published
    property RootMark: Integer read FRootMark write FRootMark;
  end;
  // The cxButtons shape: `TcxBaseButton = TCustomButton;` then
  // `TcxCustomButton = class(TcxBaseButton, ...)`. A plain alias in heritage
  // position.
  TAliasHop = TAliasRoot;
  TAliasChild = class(TAliasHop)
  private
    FChildMark: Integer;
  published
    property ChildMark: Integer read FChildMark write FChildMark;
  end;
  TAliasLeaf = class(TAliasChild)
  end;
  // POSITIVE CONTROL: a direct class child, no alias anywhere.
  TDirectChild = class(TAliasRoot)
  end;
  // A STRONG alias is a distinct type; it carries no heritage row and is not a
  // class. Present only so N1 can pin that it never becomes an ancestor.
  TStrongHop = type TAliasRoot;
implementation
end.
''';

function TDLT2a1AncestorsAliasTargetNameTest.Descends(const pName, pOf: string): string;
begin
  var Raw: string:= TDLEngine.Run(['query', 'ancestors', '--name', pName, '--of', pOf, '--json', '--db', FDb], FWork).StdOut;
  var V: TJSONValue:= TT2a1.ParseJson(Raw);
  try
    Result:= (if V = nil then '<no json>' else TT2a1.Str(V, 'is_descendant'));
  finally
    V.Free;
  end;
end;

function TDLT2a1AncestorsAliasTargetNameTest.AncestorRows(const pName: string): TJSONArray;
begin
  var Raw: string:= TDLEngine.Run(['query', 'ancestors', '--name', pName, '--json', '--db', FDb], FWork).StdOut;
  var V: TJSONValue:= TT2a1.ParseJson(Raw);
  Result:= nil;
  if V is TJSONObject then
  begin
    var A: TJSONValue:= TJSONObject(V).GetValue('ancestors');
    if A is TJSONArray then
      Result:= TJSONArray(A.Clone);
  end;
  V.Free;
end;

function TDLT2a1AncestorsAliasTargetNameTest.Names(pRows: TJSONArray): TArray<string>;
begin
  Result:= nil;
  if pRows <> nil then
    for var E: TJSONValue in pRows do
      Result:= Result + [TT2a1.Str(E, 'name')];
end;

procedure TDLT2a1AncestorsAliasTargetNameTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a1ancalias');
  var Src: string:= TPath.Combine(FWork, 'fixture');
  TDirectory.CreateDirectory(Src);
  TT2a1.Put(TPath.Combine(Src, 'AliasHop.pas'), FIXTURE);
  FDb:= TPath.Combine(FWork, 'alias.sqlite');
  FIndexExit:= TDLEngine.Run(['index', Src, '--db', FDb], FWork).ExitCode;
end;

procedure TDLT2a1AncestorsAliasTargetNameTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a1AncestorsAliasTargetNameTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exits 0');
end;

procedure TDLT2a1AncestorsAliasTargetNameTest.PreconditionAliasIsType;
begin
  var R:= TFX.Sql(FDb, FWork, 'SELECT kind FROM symbols WHERE name=''TAliasHop''');
  Assert.IsTrue((R.RowCount = 1) and (R.Cell(0, 'kind') = 'type'), 'precondition: TAliasHop is indexed as kind=type; rows=' + IntToStr(R.RowCount));
end;

procedure TDLT2a1AncestorsAliasTargetNameTest.PreconditionAliasEdge;
begin
  var R:= TFX.Sql(FDb, FWork, 'SELECT ta.ancestor_name FROM type_ancestors ta JOIN symbols s ON s.id=ta.symbol_id WHERE s.name=''TAliasHop''');
  Assert.IsTrue((R.RowCount = 1) and (R.Cell(0, 'ancestor_name') = 'TAliasRoot'), 'precondition: the alias row owns a type_ancestors edge to TAliasRoot; rows=' + IntToStr(R.RowCount));
end;

procedure TDLT2a1AncestorsAliasTargetNameTest.CaseAChildOfRoot;
begin
  Assert.AreEqual('true', Descends('TAliasChild', 'TAliasRoot'), 'CASE A: TAliasChild --of TAliasRoot is True (False means the late-resolved row still carries only the ALIAS name)');
end;

procedure TDLT2a1AncestorsAliasTargetNameTest.CaseA2LeafOfRoot;
begin
  Assert.AreEqual('true', Descends('TAliasLeaf', 'TAliasRoot'), 'CASE A2: TAliasLeaf --of TAliasRoot is True (one level deeper)');
end;

procedure TDLT2a1AncestorsAliasTargetNameTest.CaseBChildOfHop;
begin
  Assert.AreEqual('true', Descends('TAliasChild', 'TAliasHop'), 'CASE B: TAliasChild --of TAliasHop STAYS True (False means the fix OVERWROTE Name)');
end;

procedure TDLT2a1AncestorsAliasTargetNameTest.CaseBListContainsHop;
begin
  var Rows: TJSONArray:= AncestorRows('TAliasChild');
  try
    var N: TArray<string>:= Names(Rows);
    Assert.IsTrue(TFX.Show(N).Contains('''TAliasHop'''), 'CASE B: the ancestor list still CONTAINS the name TAliasHop; got ' + TFX.Show(N));
  finally
    Rows.Free;
  end;
end;

procedure TDLT2a1AncestorsAliasTargetNameTest.PControlChildOfBase;
begin
  Assert.AreEqual('true', Descends('TAliasChild', 'TAliasBase'), 'P: TAliasChild --of TAliasBase is True');
end;

procedure TDLT2a1AncestorsAliasTargetNameTest.N1StrongAliasNotAncestor;
begin
  Assert.AreEqual('false', Descends('TAliasChild', 'TStrongHop'), 'N1: TAliasChild --of TStrongHop is False (a strong alias is a distinct type)');
end;

procedure TDLT2a1AncestorsAliasTargetNameTest.N2UnknownAncestorFalse;
begin
  Assert.AreEqual('false', Descends('TAliasChild', 'TNoSuchAncestor'), 'N2: TAliasChild --of TNoSuchAncestor is False');
end;

procedure TDLT2a1AncestorsAliasTargetNameTest.S1NoDuplicateNames;
begin
  var Rows: TJSONArray:= AncestorRows('TAliasChild');
  try
    var N: TArray<string>:= Names(Rows);
    var Dup: string:= '';
    for var I: Integer:= 0 to High(N) do
      for var J: Integer:= I + 1 to High(N) do
        if N[I] = N[J] then
          Dup:= Dup + N[I] + ' ';
    Assert.AreEqual('', Dup, 'S1: no ancestor name is listed twice (a second row for the alias TARGET would double every inherited method)');
  finally
    Rows.Free;
  end;
end;

procedure TDLT2a1AncestorsAliasTargetNameTest.S2HopRowResolvedName;
begin
  var Rows: TJSONArray:= AncestorRows('TAliasChild');
  try
    var Got: string:= '<no row>';
    if Rows <> nil then
      for var E: TJSONValue in Rows do
        if TT2a1.Str(E, 'name') = 'TAliasHop' then
          Got:= TT2a1.Str(E, 'resolved_name');
    Assert.AreEqual('TAliasRoot', Got, 'S2: the TAliasHop row carries resolved_name=TAliasRoot');
  finally
    Rows.Free;
  end;
end;

procedure TDLT2a1AncestorsAliasTargetNameTest.S2PlainRowEmptyResolvedName;
begin
  var Rows: TJSONArray:= AncestorRows('TAliasChild');
  try
    var Got: string:= '<no row>';
    if Rows <> nil then
      for var E: TJSONValue in Rows do
        if TT2a1.Str(E, 'name') = 'TAliasBase' then
          Got:= TT2a1.Str(E, 'resolved_name');
    Assert.AreEqual('', Got, 'S2: a plain resolved class row carries an EMPTY resolved_name');
  finally
    Rows.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a1AncestorsAliasTargetNameTest);

end.
