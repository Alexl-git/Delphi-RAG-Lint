unit DLT.CR.TypeReadBind;

/// <summary>A class name used as a value or call receiver (`TTrStore.Create`, `TTrStore.Kind`,
/// `C := TTrStore`) is a READ ref bound to the type; the `usages` verb counts the reads, the
/// Create call keeps its call edge and no call edge targets the type itself.</summary>
/// <remarks>Twin of tests\callresolve\run_type_read_bind.ps1 (8 checks -> 8 tests, same
/// expectations; fixtures fixtures\typeread\*). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_type_read_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrTypeReadBindTest = class
  strict private
    FWork: string;
    FDb: string;
    FLines: TArray<string>;
    FIndexExit: Integer;
    function LineOf(const pNeedle: string): Integer;
    function ReadBinds(const pNeedle, pName: string): string;
  public
    /// <summary>Indexes the fixtures once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>TR1: TTrStore.Create receiver read binds TTrStore.</summary>
    [Test] procedure TR1CreateReceiver;
    /// <summary>TR2: TTrStore.Kind receiver read binds TTrStore.</summary>
    [Test] procedure TR2KindReceiver;
    /// <summary>TR3: class-reference value read binds TTrStore.</summary>
    [Test] procedure TR3ClassReferenceValue;
    /// <summary>USG: usages of the qualified class reports 3 reads.</summary>
    [Test] procedure UsagesReportsThreeReads;
    /// <summary>PC: the Create call still edges TTrStore.Create.</summary>
    [Test] procedure CreateCallKeepsEdge;
    /// <summary>PC: the value read S still binds the local.</summary>
    [Test] procedure ValueReadStillBindsLocal;
    /// <summary>NOEDGE: no call_edges row targets the type.</summary>
    [Test] procedure NoEdgeTargetsTheType;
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

const
  TYPE_QNAME = 'uTrStore.TTrStore';

procedure TDLCrTypeReadBindTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('typeread', ['typeread\uTrStore.pas', 'typeread\uTrUser.pas'], Src);
  FLines:= TFile.ReadAllText(TPath.Combine(Src, 'uTrUser.pas')).Replace(#13#10, #10).Split([#10]);
  FDb:= TPath.Combine(FWork, 'typeread.sqlite');
  FIndexExit:= TCR.Index(Src, FDb, FWork).ExitCode;
end;

procedure TDLCrTypeReadBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLCrTypeReadBindTest.LineOf(const pNeedle: string): Integer;
begin
  for Result:= 1 to Length(FLines) do
    if Trim(FLines[Result - 1]) = pNeedle then
      Exit;
  raise EInvalidOpException.Create('fixture line not found: ' + pNeedle);
end;

function TDLCrTypeReadBindTest.ReadBinds(const pNeedle, pName: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(s.qualified_name, '''') AS q FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.kind = ''read'' AND r.name_text = ''' + pName + ''' AND r.start_line = ' + IntToStr(LineOf(pNeedle)));
  Result:= if R.RowCount <> 1 then '<' + IntToStr(R.RowCount) + ' read refs>' else R.Cell(0, 'q');
end;

procedure TDLCrTypeReadBindTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TDLCrTypeReadBindTest.TR1CreateReceiver;
begin
  Assert.AreEqual(TYPE_QNAME, ReadBinds('S := TTrStore.Create(''p'');', 'TTrStore'), 'bound symbol');
end;

procedure TDLCrTypeReadBindTest.TR2KindReceiver;
begin
  Assert.AreEqual(TYPE_QNAME, ReadBinds('K := TTrStore.Kind;', 'TTrStore'), 'bound symbol');
end;

procedure TDLCrTypeReadBindTest.TR3ClassReferenceValue;
begin
  Assert.AreEqual(TYPE_QNAME, ReadBinds('C := TTrStore;', 'TTrStore'), 'bound symbol');
end;

procedure TDLCrTypeReadBindTest.UsagesReportsThreeReads;
begin
  var U: string:= TDLEngine.Run(['usages', '--name', TYPE_QNAME, '--db', FDb], FWork).StdOut;
  Assert.IsTrue(TRegEx.IsMatch(U, 'reads: 3\b'), U);
end;

procedure TDLCrTypeReadBindTest.CreateCallKeepsEdge;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(t.qualified_name, '''') AS q FROM refs r LEFT JOIN call_edges e ON e.ref_id = r.id ' +
    'LEFT JOIN symbols t ON t.id = e.target_symbol_id WHERE r.kind = ''call'' AND r.name_text = ''Create'' AND r.start_line = ' +
    IntToStr(LineOf('S := TTrStore.Create(''p'');')));
  Assert.AreEqual(1, R.RowCount, 'call refs');
  Assert.AreEqual('uTrStore.TTrStore.Create', R.Cell(0, 'q'), 'edge target');
end;

procedure TDLCrTypeReadBindTest.ValueReadStillBindsLocal;
begin
  Assert.AreEqual('uTrUser.UseStore.S', ReadBinds('K := K + S.ClassName;', 'S'), 'bound symbol');
end;

procedure TDLCrTypeReadBindTest.NoEdgeTargetsTheType;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COUNT(*) AS n FROM call_edges e JOIN symbols t ON t.id = e.target_symbol_id WHERE t.qualified_name = ''' + TYPE_QNAME + '''');  // dl:ok sql-injection-concat@b24f -- REVIEWED 2026-12-03 DTEST1a-3: SQL text is built from test-controlled constants against a throwaway fixture DB, never user input
  Assert.AreEqual('0', R.Cell(0, 'n'), 'edges targeting the type');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrTypeReadBindTest);

end.
