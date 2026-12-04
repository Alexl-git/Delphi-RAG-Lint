unit DLT.T2a2.BareRhsRefs;

/// <summary>A bare right-hand-side identifier (`r := MaxItems;`) is indexed as a READ ref at the use line; the type
/// name, the const declaration itself and an unused var gain no spurious read; find-callers surfaces the read site.</summary>
/// <remarks>Twin of tests\autotest\run_bare_rhs_refs.ps1 (9 checks -> 9 tests, same expectations; the refs are read
/// with the `sql` verb instead of the PowerShell sqlite helper). Category t2a2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_bare_rhs_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a2')]
  TT2a2BareRhsRefsTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexExit: Integer;
    FMaxReadLines: TArray<Integer>;
    FTFooReads: Integer;
    FKeeperReads: Integer;
    FFcExit: Integer;
    FFcRaw: string;
    function ReadLines(const pName: string): TArray<Integer>;
  public
    /// <summary>Writes the fixture, indexes it, reads the refs and find-callers back.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>POSITIVE: refs has a read row for MaxItems.</summary>
    [Test] procedure MaxItemsHasReadRow;
    /// <summary>POSITIVE: the MaxItems read row is NOT on the const-declaration line.</summary>
    [Test] procedure MaxItemsReadNotOnDeclLine;
    /// <summary>NEGATIVE: refs has ZERO read rows for TFoo.</summary>
    [Test] procedure TFooNoReads;
    /// <summary>NEGATIVE: no MaxItems read row on or before the declaration line.</summary>
    [Test] procedure MaxItemsNoReadOnDecl;
    /// <summary>NEGATIVE: refs has ZERO read rows for Keeper.</summary>
    [Test] procedure KeeperNoReads;
    /// <summary>find-callers --name MaxItems exits 0.</summary>
    [Test] procedure FindCallersExitsZero;
    /// <summary>find-callers --json parses as JSON.</summary>
    [Test] procedure FindCallersJsonParses;
    /// <summary>find-callers output mentions unit u.</summary>
    [Test] procedure FindCallersMentionsUnit;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir,
  DLT.FX,
  DLT.T2a2;

const
  DECL_LINE = 5;

function TT2a2BareRhsRefsTest.ReadLines(const pName: string): TArray<Integer>;
begin
  Result:= nil;
  var Res: TDLSqlResult:= TFX.Sql(FDb, FWork, 'SELECT name_text AS n, kind AS k, start_line AS l FROM refs WHERE name_text = ''' + pName +  // dl:ok sql-injection-concat@0a5d -- REVIEWED 2026-12-03 DTEST2a: pName is a literal identifier of this test own fixture, never external input
    ''' AND kind = ''read'' ORDER BY start_line');
  for var I: Integer:= 0 to Res.RowCount - 1 do
    Result:= Result + [StrToInt(Res.Cell(I, 'l'))];
end;

procedure TT2a2BareRhsRefsTest.SetupFixture;  // dl:ok duplicate-code@b0eb -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
begin
  FWork:= TDLWorkDir.New('t2a2barerhs');
  var Fix: string:= TPath.Combine(FWork, 'fixture');
  TDirectory.CreateDirectory(Fix);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Fix, 'u.pas'), TT2.Join([
    'unit u;',
    '',
    'interface',
    '',
    'const',
    '  MaxItems = 10;',
    '',
    'type',
    '  TFoo = class',
    '  end;',
    '',
    'var',
    '  Keeper: TFoo;',
    '',
    'procedure P;',
    '',
    'implementation',
    '',
    'procedure P;',
    'var',
    '  r: Integer;',
    'begin',
    '  r := MaxItems;',
    'end;',
    '',
    'end.'
    ]));
  FDb:= TPath.Combine(FWork, 'bareRhs.sqlite');
  FIndexExit:= TDLEngine.Run(['index', Fix, '--db', FDb], FWork).ExitCode;
  FMaxReadLines:= ReadLines('MaxItems');
  FTFooReads:= Length(ReadLines('TFoo'));
  FKeeperReads:= Length(ReadLines('Keeper'));
  var Fc: TDLRunResult:= TDLEngine.Run(['query', 'find-callers', '--name', 'MaxItems', '--db', FDb, '--json'], FWork);
  FFcExit:= Fc.ExitCode;
  FFcRaw:= Fc.StdOut;
end;

procedure TT2a2BareRhsRefsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TT2a2BareRhsRefsTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TT2a2BareRhsRefsTest.MaxItemsHasReadRow;
begin
  Assert.IsTrue(Length(FMaxReadLines) >= 1, 'read rows for MaxItems: ' + IntToStr(Length(FMaxReadLines)));
end;

procedure TT2a2BareRhsRefsTest.MaxItemsReadNotOnDeclLine;
begin
  Assert.IsTrue((Length(FMaxReadLines) >= 1) and (FMaxReadLines[0] > DECL_LINE), 'a decl-identifier leak disguised as a read row?');
end;

procedure TT2a2BareRhsRefsTest.TFooNoReads;
begin
  Assert.AreEqual(0, FTFooReads, 'read rows for TFoo');
end;

procedure TT2a2BareRhsRefsTest.MaxItemsNoReadOnDecl;
begin
  var OnDecl: Integer:= 0;
  for var L: Integer in FMaxReadLines do
    if L <= DECL_LINE then
      Inc(OnDecl);
  Assert.AreEqual(0, OnDecl, 'MaxItems read rows on/before the declaration line');
end;

procedure TT2a2BareRhsRefsTest.KeeperNoReads;
begin
  Assert.AreEqual(0, FKeeperReads, 'read rows for Keeper (never used as a bare RHS)');
end;

procedure TT2a2BareRhsRefsTest.FindCallersExitsZero;
begin
  Assert.AreEqual(0, FFcExit, 'find-callers exit code');
end;

procedure TT2a2BareRhsRefsTest.FindCallersJsonParses;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(FFcRaw);
  try
    Assert.IsNotNull(V, 'find-callers --json does not parse; raw=' + FFcRaw);
  finally
    V.Free;
  end;
end;

procedure TT2a2BareRhsRefsTest.FindCallersMentionsUnit;
begin
  Assert.IsTrue(TT2.Rx(FFcRaw, '\bu\b'), 'raw=' + FFcRaw);
end;

initialization
  TDUnitX.RegisterTestFixture(TT2a2BareRhsRefsTest);

end.
