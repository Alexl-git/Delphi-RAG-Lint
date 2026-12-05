unit DLT.D2b1.DescendantsAliasHop;

/// <summary>`query descendants --of TAliasRoot` hops THROUGH a plain type alias in heritage position
/// (TAliasHop = TAliasRoot; TAliasChild = class(TAliasHop)) so TAliasChild and TAliasLeaf are listed,
/// while the alias itself and a strong alias (type TAliasRoot) are not; `query ancestors` agrees.</summary>
/// <remarks>Twin of tests\autotest\run_descendants_alias_hop.ps1 (14 checks -> 14 tests, same
/// expectations; the fixture text is areas\d2b1\fixtures\AliasHop.pas.txt). Category d2b1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_descendants_alias_hop.ps1 twin.</summary>
  [TestFixture]
  [Category('d2b1')]
  TDLD2bAliasHopTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexCode: Integer;
    FHopKind: string;
    FHopEdge: string;
    FChildEdge: string;
    FStrongEdges: string;
    FCode: Integer;
    FNames: TArray<string>;
    FIsDescBase: string;
    FIsDescRoot: string;
    function SqlOne(const pQuery, pColumn: string): string;
    function JsonFrom(const pText: string): string;
    function Listed(const pName: string): Boolean;
    function NamesText: string;
  public
    /// <summary>Indexes the fixture and runs the verbs once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>precondition: TAliasHop is indexed as kind type.</summary>
    [Test] procedure PreAliasKindType;
    /// <summary>precondition: the alias row owns a type_ancestors edge to TAliasRoot.</summary>
    [Test] procedure PreAliasOwnsEdge;
    /// <summary>precondition: TAliasChild's edge names the ALIAS.</summary>
    [Test] procedure PreChildEdgeNamesAlias;
    /// <summary>precondition: the strong alias owns NO heritage row.</summary>
    [Test] procedure PreStrongAliasNoEdge;
    /// <summary>descendants exits 0 (found).</summary>
    [Test] procedure DescendantsExitZero;
    /// <summary>P (positive control): TDirectChild is listed.</summary>
    [Test] procedure ControlDirectChildListed;
    /// <summary>CASE A: TAliasChild is listed (the hop through the alias).</summary>
    [Test] procedure CaseAChildListed;
    /// <summary>CASE A: TAliasLeaf is listed (everything below the hop).</summary>
    [Test] procedure CaseALeafListed;
    /// <summary>N1: TAliasHop is NOT listed (an alias is not a class).</summary>
    [Test] procedure AliasNotListed;
    /// <summary>N2: TStrongHop is NOT listed.</summary>
    [Test] procedure StrongAliasNotListed;
    /// <summary>A2: TAliasChild --of TAliasBase is True.</summary>
    [Test] procedure AncestorsBaseTrue;
    /// <summary>A2: ...and descendants lists TAliasChild.</summary>
    [Test] procedure AncestorsAndDescendantsAgreeOnChild;
    /// <summary>A3: TAliasChild --of TAliasRoot is True: the two verbs agree at the same root.</summary>
    [Test] procedure AncestorsRootTrue;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.D2b1.Common,
  DLT.Engine,
  DLT.FX,
  DLT.Json,
  DLT.WorkDir;

function TDLD2bAliasHopTest.SqlOne(const pQuery, pColumn: string): string;
begin
  var R: TDLSqlResult:= TFX.Sql(FDb, FWork, pQuery);
  Result:= if R.RowCount > 0 then R.Cell(0, pColumn) else '';
end;

function TDLD2bAliasHopTest.JsonFrom(const pText: string): string;
begin
  Result:= '';
  var B: Integer:= pText.IndexOf('{');
  if B >= 0 then
    Result:= pText.Substring(B);
end;

function TDLD2bAliasHopTest.Listed(const pName: string): Boolean;
begin
  Result:= False;
  for var N: string in FNames do
    if N = pName then
      Exit(True);
end;

function TDLD2bAliasHopTest.NamesText: string;
begin
  Result:= '[' + string.Join(', ', FNames) + ']';
end;

procedure TDLD2bAliasHopTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD2b.Stage('aliashop', ['AliasHop.pas.txt'], Src);
  FDb:= FWork + '\alias.sqlite';
  FIndexCode:= TFX.Index(Src, FDb, FWork).ExitCode;
  FHopKind:= SqlOne('SELECT kind FROM symbols WHERE name=''TAliasHop''', 'kind');
  FHopEdge:= SqlOne('SELECT ta.ancestor_name AS an FROM type_ancestors ta JOIN symbols s ON s.id=ta.symbol_id WHERE s.name=''TAliasHop''', 'an');
  FChildEdge:= SqlOne('SELECT ta.ancestor_name AS an FROM type_ancestors ta JOIN symbols s ON s.id=ta.symbol_id WHERE s.name=''TAliasChild''', 'an');
  FStrongEdges:= SqlOne('SELECT COUNT(*) AS n FROM type_ancestors ta JOIN symbols s ON s.id=ta.symbol_id WHERE s.name=''TStrongHop''', 'n');
  var R: TDLRunResult:= TDLEngine.Run(['query', 'descendants', '--of', 'TAliasRoot', '--json', '--db', FDb], FWork);
  FCode:= R.ExitCode;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(JsonFrom(R.StdOut));
  try
    if Root is TJSONObject then
    begin
      var Arr: TJSONArray:= TJSONObject(Root).GetValue('descendants') as TJSONArray;
      if Arr <> nil then
        for var V: TJSONValue in Arr do
          FNames:= FNames + [V.Value];
    end;
  finally
    Root.Free;
  end;
  FIsDescBase:= '';
  FIsDescRoot:= '';
  for var Pass: Integer:= 0 to 1 do
  begin
    var Of_: string:= if Pass = 0 then 'TAliasBase' else 'TAliasRoot';
    var A: TDLRunResult:= TDLEngine.Run(['query', 'ancestors', '--name', 'TAliasChild', '--of', Of_, '--json', '--db', FDb], FWork);
    var J: TJSONValue:= TJSONObject.ParseJSONValue(JsonFrom(A.StdOut));
    try
      var Flag: string:= '';
      if J is TJSONObject then
      begin
        var V: TJSONValue:= TJSONObject(J).GetValue('is_descendant');
        if V <> nil then
          Flag:= if V is TJSONTrue then 'True' else 'False';
      end;
      if Pass = 0 then
        FIsDescBase:= Flag
      else
        FIsDescRoot:= Flag;
    finally
      J.Free;
    end;
  end;
end;

procedure TDLD2bAliasHopTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2bAliasHopTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexCode, 'index exit code');
end;

procedure TDLD2bAliasHopTest.PreAliasKindType;
begin
  Assert.AreEqual('type', FHopKind, 'kind of TAliasHop');
end;

procedure TDLD2bAliasHopTest.PreAliasOwnsEdge;
begin
  Assert.AreEqual('TAliasRoot', FHopEdge, 'ancestor edge of the alias row');
end;

procedure TDLD2bAliasHopTest.PreChildEdgeNamesAlias;
begin
  Assert.AreEqual('TAliasHop', FChildEdge, 'ancestor edge of TAliasChild');
end;

procedure TDLD2bAliasHopTest.PreStrongAliasNoEdge;
begin
  Assert.AreEqual('0', FStrongEdges, 'heritage rows of TStrongHop');
end;

procedure TDLD2bAliasHopTest.DescendantsExitZero;
begin
  Assert.AreEqual(0, FCode, 'descendants exit code');
end;

procedure TDLD2bAliasHopTest.ControlDirectChildListed;
begin
  Assert.IsTrue(Listed('TDirectChild'), 'got: ' + NamesText);
end;

procedure TDLD2bAliasHopTest.CaseAChildListed;
begin
  Assert.IsTrue(Listed('TAliasChild'), 'got: ' + NamesText);
end;

procedure TDLD2bAliasHopTest.CaseALeafListed;
begin
  Assert.IsTrue(Listed('TAliasLeaf'), 'got: ' + NamesText);
end;

procedure TDLD2bAliasHopTest.AliasNotListed;
begin
  Assert.IsFalse(Listed('TAliasHop'), 'got: ' + NamesText);
end;

procedure TDLD2bAliasHopTest.StrongAliasNotListed;
begin
  Assert.IsFalse(Listed('TStrongHop'), 'got: ' + NamesText);
end;

procedure TDLD2bAliasHopTest.AncestorsBaseTrue;
begin
  Assert.AreEqual('True', FIsDescBase, 'is_descendant of TAliasChild --of TAliasBase');
end;

procedure TDLD2bAliasHopTest.AncestorsAndDescendantsAgreeOnChild;
begin
  Assert.IsTrue((FIsDescBase = 'True') and Listed('TAliasChild'), 'is_descendant=' + FIsDescBase + ' listed=' + BoolToStr(Listed('TAliasChild'), True));
end;

procedure TDLD2bAliasHopTest.AncestorsRootTrue;
begin
  Assert.AreEqual('True', FIsDescRoot, 'is_descendant of TAliasChild --of TAliasRoot');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2bAliasHopTest);

end.
