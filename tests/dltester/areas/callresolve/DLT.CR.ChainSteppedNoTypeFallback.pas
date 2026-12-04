unit DLT.CR.ChainSteppedNoTypeFallback;

/// <summary>A chain step whose type cannot be resolved (FW.Lost: TNoSuchType) must not fall back
/// to the same-named TYPE Lost; unit-qualified and typed-member chains still resolve certain.</summary>
/// <remarks>Twin of tests\callresolve\run_chain_stepped_no_type_fallback.ps1 (4 checks -> 4
/// tests, same expectations, controls A2/A3 included). The fixture units are written by the
/// test as the runner did (index --project K7.dpr). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_chain_stepped_no_type_fallback.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrChainSteppedNoTypeFallbackTest = class
  strict private
    FWork: string;
    FDbExists: Boolean;
    FRows: TDLSqlResult;
    function Site(const pReceiver, pColumn: string): string;
  public
    /// <summary>Writes the fixture, indexes the project and reads the Run call sites once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V index built and the three Run sites were read.</summary>
    [Test] procedure IndexBuiltThreeSites;
    /// <summary>A1 FW.Lost.Run is NOT bound to the type Lost.</summary>
    [Test] procedure A1LostChainNotBoundToType;
    /// <summary>A2 CONTROL uK7.Lost.Run (unit-qualified type) -> certain uK7.Lost.Run.</summary>
    [Test] procedure A2UnitQualifiedCertain;
    /// <summary>A3 CONTROL FW.Me.Run (typed member) -> certain uK7.TWorker.Run.</summary>
    [Test] procedure A3TypedMemberCertain;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Engine,
  DLT.WorkDir;

const
  UNIT_TEXT =
    'unit uK7;'#10'interface'#10'type'#10'  Lost = class'#10'  public'#10'    procedure Run;'#10'  end;'#10 +
    '  TWorker = class'#10'  public'#10'    Me: TWorker;'#10'    function Lost: TNoSuchType;'#10'    procedure Run;'#10'  end;'#10 +
    '  THolder = class'#10'  private'#10'    FW: TWorker;'#10'  public'#10'    procedure ViaLost;'#10 +
    '    procedure ViaUnit;'#10'    procedure ViaMe;'#10'  end;'#10'implementation'#10 +
    'procedure Lost.Run; begin end;'#10'function TWorker.Lost: TNoSuchType; begin end;'#10 +
    'procedure TWorker.Run; begin end;'#10'procedure THolder.ViaLost;'#10'begin'#10'  FW.Lost.Run;'#10'end;'#10 +
    'procedure THolder.ViaUnit;'#10'begin'#10'  uK7.Lost.Run;'#10'end;'#10'procedure THolder.ViaMe;'#10'begin'#10 +
    '  FW.Me.Run;'#10'end;'#10'end.'#10;
  DPR_TEXT = 'program K7;'#10'uses'#10'  uK7 in ''uK7.pas'';'#10'begin'#10'end.'#10;

function TDLCrChainSteppedNoTypeFallbackTest.Site(const pReceiver, pColumn: string): string;
begin
  Result:= '';
  var P: TArray<string>:= TCR.Pick(FRows, 'rcv', pReceiver, pColumn);
  if Length(P) > 0 then
    Result:= P[0];
end;

procedure TDLCrChainSteppedNoTypeFallbackTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('k7');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uK7.pas'), UNIT_TEXT);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'K7.dpr'), DPR_TEXT);
  var Db: string:= TPath.Combine(FWork, 'k7.sqlite');
  TDLEngine.Run(['index', '--project', TPath.Combine(FWork, 'K7.dpr'), '--db', Db], FWork);
  FDbExists:= TFile.Exists(Db);
  if FDbExists then
    FRows:= TCR.Sql(Db, FWork,
      'SELECT r.receiver_text AS rcv, coalesce(e.confidence,'''') AS conf, coalesce(s.qualified_name,'''') AS target ' +
      'FROM refs r LEFT JOIN call_edges e ON e.ref_id = r.id LEFT JOIN symbols s ON s.id = e.target_symbol_id ' +
      'WHERE r.kind = ''call'' AND r.name_text = ''Run''');
end;

procedure TDLCrChainSteppedNoTypeFallbackTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrChainSteppedNoTypeFallbackTest.IndexBuiltThreeSites;
begin
  Assert.IsTrue(FDbExists, 'index built');
  Assert.AreEqual(3, FRows.RowCount, 'Run call sites');
end;

procedure TDLCrChainSteppedNoTypeFallbackTest.A1LostChainNotBoundToType;
begin
  Assert.IsTrue(Length(TCR.Pick(FRows, 'rcv', 'FW.Lost', 'target')) = 1, 'positive control: the FW.Lost site exists');
  Assert.IsTrue(Site('FW.Lost', 'target') <> 'uK7.Lost.Run', 'got ' + Site('FW.Lost', 'conf') + ' ' + Site('FW.Lost', 'target'));
end;

procedure TDLCrChainSteppedNoTypeFallbackTest.A2UnitQualifiedCertain;
begin
  Assert.IsTrue((Site('uK7.Lost', 'conf') = 'certain') and (Site('uK7.Lost', 'target') = 'uK7.Lost.Run'),
    'got ' + Site('uK7.Lost', 'conf') + ' ' + Site('uK7.Lost', 'target'));
end;

procedure TDLCrChainSteppedNoTypeFallbackTest.A3TypedMemberCertain;
begin
  Assert.IsTrue((Site('FW.Me', 'conf') = 'certain') and (Site('FW.Me', 'target') = 'uK7.TWorker.Run'),
    'got ' + Site('FW.Me', 'conf') + ' ' + Site('FW.Me', 'target'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrChainSteppedNoTypeFallbackTest);

end.
