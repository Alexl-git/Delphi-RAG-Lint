unit DLT.CR.UnitVarReceiverBind;

/// <summary>A call through a unit-level var receiver (`GDef.EnsureLoaded`, an implementation-level var, an
/// inherited protected field, `uLib.Go`) binds with one call edge; a local that shadows the var, a var
/// exported by two used units, and a unit-level var that shadows its own unit name bind nothing.</summary>
/// <remarks>Twin of tests\callresolve\run_unit_var_receiver_bind.ps1. The old runner has 3 Check lines
/// executing 9 times (V, 5 binding cases, 3 negatives); this twin makes 9 tests, one per executed check
/// (9 checks -> 9 tests). The embedded fixtures were extracted verbatim to
/// tests\callresolve\fixtures\unitvar-recv. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_unit_var_receiver_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrUnitVarReceiverBindTest = class
  strict private
    FWork: string;
    FSrc: string;
    FDb: string;
    FDbBuilt: Boolean;
    function CallAt(const pFile, pMarker, pName: string): TArray<TArray<string>>;
  public
    /// <summary>Indexes the fixture project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>The call binds the target with exactly one ref.</summary>
    /// <param name="pFile">Unit file holding the marker.</param>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pName">Call name.</param>
    /// <param name="pTarget">Expected edge target.</param>
    [Test]
    [TestCase('R1', 'uUse.pas,R1,EnsureLoaded,uDef.TDef.EnsureLoaded')]
    [TestCase('R2', 'uUse.pas,R2,GetTable,uDef.TDef.GetTable')]
    [TestCase('R3', 'uUse.pas,R3,Ping,uUse.TPinger.Ping')]
    [TestCase('R4', 'uUse.pas,R4,Run,uBase.THelper.Run')]
    [TestCase('C3', 'uPlainUnit.pas,C3,Go,uLib.Go')]
    procedure Binds(const pFile, pMarker, pName, pTarget: string);
    /// <summary>The call stays unbound (one ref, no symbol, no edge).</summary>
    /// <param name="pFile">Unit file holding the marker.</param>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pName">Call name.</param>
    [Test]
    [TestCase('N1 a LOCAL GDef of an unindexed type shadows the unit var', 'uUse.pas,N1,EnsureLoaded')]
    [TestCase('N2 two used units export GAmb: absence beats a guess', 'uUse.pas,N2,Ping')]
    [TestCase('N3 a unit-level var uLib shadows unit uLib', 'uShadowUnit.pas,N3,Go')]
    procedure StaysUnbound(const pFile, pMarker, pName: string);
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

function TDLCrUnitVarReceiverBindTest.CallAt(const pFile, pMarker, pName: string): TArray<TArray<string>>;
begin
  var Ls: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FSrc, pFile));
  var Ln: Integer:= -1;
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], '// ' + TRegEx.Escape(pMarker) + '$') then
    begin
      Ln:= I + 1;
      Break;
    end;
  Assert.IsTrue(Ln > 0, 'no marker ' + pMarker);
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT r.id, s.qualified_name AS sq, (SELECT t.qualified_name FROM call_edges ce JOIN symbols t ON t.id = ce.target_symbol_id ' +
    'WHERE ce.ref_id = r.id) AS tq FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.kind = ''call'' AND r.name_text = ''' + pName + ''' AND r.start_line = ' + IntToStr(Ln) +
    ' AND f.path LIKE ''%\' + pFile + '''');
  Result:= nil;
  for var I: Integer:= 0 to R.RowCount - 1 do
    Result:= Result + [[R.Cell(I, 'sq'), R.Cell(I, 'tq')]];
end;

procedure TDLCrUnitVarReceiverBindTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('unitvarrecv');
  FSrc:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(FSrc);
  for var F: string in TDirectory.GetFiles(TCR.Fixture('unitvar-recv')) do
    TDLWorkDir.CopyInto(F, FSrc);
  FDb:= TPath.Combine(FWork, 'App.sqlite');
  TDLEngine.Run(['index', '--project', TPath.Combine(FSrc, 'App.dpr'), '--db', FDb], FWork);
  FDbBuilt:= TFile.Exists(FDb);
end;

procedure TDLCrUnitVarReceiverBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrUnitVarReceiverBindTest.IndexBuilt;
begin
  Assert.IsTrue(FDbBuilt, FDb);
end;

procedure TDLCrUnitVarReceiverBindTest.Binds(const pFile, pMarker, pName, pTarget: string);
begin
  var R: TArray<TArray<string>>:= CallAt(pFile, pMarker, pName);
  Assert.IsTrue(Length(R) = 1, pMarker + ' rows');
  Assert.IsTrue(R[0][1] = pTarget, pMarker + ' ' + pName + ' binds ' + pTarget + ': sq=' + R[0][0] + ' tq=' + R[0][1]);
end;

procedure TDLCrUnitVarReceiverBindTest.StaysUnbound(const pFile, pMarker, pName: string);
begin
  var R: TArray<TArray<string>>:= CallAt(pFile, pMarker, pName);
  Assert.IsTrue(Length(R) = 1, pMarker + ' rows');
  Assert.IsTrue((R[0][1] = '') and (R[0][0] = ''), pMarker + ' ' + pName + ' stays unbound: sq=' + R[0][0] + ' tq=' + R[0][1]);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrUnitVarReceiverBindTest);

end.
