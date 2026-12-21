unit DLT.CR.NestedOuterLocalBind;

/// <summary>A nested routine reads the enclosing routine's parameters and locals (R1..R6 bind), but never a
/// variable declared AFTER it or in a sibling routine (N1..N3 stay unbound).</summary>
/// <remarks>Twin of tests\callresolve\run_nested_outer_local_bind.ps1. The old runner has 3 Check lines
/// executing 11 times (V, 7 binding cases, 3 negatives); this twin makes 11 tests, one per executed check
/// (11 checks -> 11 tests). The embedded fixture was extracted verbatim to
/// tests\callresolve\fixtures\nested-outer. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_nested_outer_local_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrNestedOuterLocalBindTest = class
  strict private
    FWork: string;
    FSrc: string;
    FDb: string;
    FDbBuilt: Boolean;
    function CallAt(const pMarker, pName: string): TArray<string>;
  public
    /// <summary>Indexes the fixture project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>The call at the marker binds the target (exactly one ref).</summary>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pName">Call name at that line.</param>
    /// <param name="pTarget">Expected edge target.</param>
    [Test]
    [TestCase('C1', 'C1,Bar,uUse.TFoo.Bar')]
    [TestCase('R1', 'R1,Bar,uUse.TFoo.Bar')]
    [TestCase('R2', 'R2,Bar,uUse.TFoo.Bar')]
    [TestCase('R3', 'R3,Bar,uUse.TFoo.Bar')]
    [TestCase('R4', 'R4,Ping,uUse.TOther.Ping')]
    [TestCase('R5', 'R5,Bar,uUse.TFoo.Bar')]
    [TestCase('R6', 'R6,Ping,uUse.TOther.Ping')]
    procedure Binds(const pMarker, pName, pTarget: string);
    /// <summary>The call stays unbound (exactly one ref, no edge).</summary>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pName">Call name at that line.</param>
    [Test]
    [TestCase('N1 an outer inline var is declared after the nested routine', 'N1,Bar')]
    [TestCase('N2 a sibling routine local is not in scope', 'N2,Bar')]
    [TestCase('N3 an outer var section after the nested routine is not in scope', 'N3,Bar')]
    procedure StaysUnbound(const pMarker, pName: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

function TDLCrNestedOuterLocalBindTest.CallAt(const pMarker, pName: string): TArray<string>;
begin
  var Ls: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FSrc, 'uUse.pas'));
  var Ln: Integer:= -1;
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], '// ' + TRegEx.Escape(pMarker) + '$') then
    begin
      Ln:= I + 1;
      Break;
    end;
  Assert.IsTrue(Ln > 0, 'no marker ' + pMarker);
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT r.id, (SELECT t.qualified_name FROM call_edges ce JOIN symbols t ON t.id = ce.target_symbol_id WHERE ce.ref_id = r.id) AS tq ' +
    'FROM refs r WHERE r.kind = ''call'' AND r.name_text = ''' + pName + ''' AND r.start_line = ' + IntToStr(Ln));
  Result:= nil;
  for var I: Integer:= 0 to R.RowCount - 1 do
    Result:= Result + [R.Cell(I, 'tq')];
end;

procedure TDLCrNestedOuterLocalBindTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('nestedouter');
  FSrc:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(FSrc);
  for var F: string in TDirectory.GetFiles(TCR.Fixture('nested-outer')) do
    TDLWorkDir.CopyInto(F, FSrc);
  FDb:= TPath.Combine(FWork, 'App.sqlite');
  TDLEngine.Run(['index', '--project', TPath.Combine(FSrc, 'App.dpr'), '--db', FDb], FWork);
  FDbBuilt:= TFile.Exists(FDb);
end;

procedure TDLCrNestedOuterLocalBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrNestedOuterLocalBindTest.IndexBuilt;
begin
  Assert.IsTrue(FDbBuilt, FDb);
end;

procedure TDLCrNestedOuterLocalBindTest.Binds(const pMarker, pName, pTarget: string);
begin
  var R: TArray<string>:= CallAt(pMarker, pName);
  Assert.IsTrue((Length(R) = 1) and (R[0] = pTarget), pMarker + ' ' + pName + ' binds ' + pTarget + ': got ' + TCR.Show(R));
end;

procedure TDLCrNestedOuterLocalBindTest.StaysUnbound(const pMarker, pName: string);
begin
  var R: TArray<string>:= CallAt(pMarker, pName);
  Assert.IsTrue((Length(R) = 1) and (R[0] = ''), pMarker + ' ' + pName + ' stays unbound: got ' + TCR.Show(R));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrNestedOuterLocalBindTest);

end.
