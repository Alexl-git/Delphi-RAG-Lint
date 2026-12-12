unit DLT.CR.EnumCastBind;

/// <summary>An enum type-cast call `TEnum(x)` binds refs.symbol_id to the enum TYPE (own, used, unit
/// qualified; the last-listed unit wins a clash), writes NO call edge, and a class cast binds the class with no call edge (1.69 HARDCAST-TYPE) --
/// after a full index AND after an incremental re-index of the using unit.</summary>
/// <remarks>Twin of tests\callresolve\run_enum_cast_bind.ps1 (21 checks -> 21 tests, same expectations:
/// 2 index exits, the enum-casts log line, and per phase 4 binds + 4 no-edge checks + 1 class control).
/// Both phases are computed in SetupFixture because the incremental step mutates the staged unit.
/// Category callresolve.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>run_enum_cast_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrEnumCastBindTest = class
  strict private
    FWork: string;
    FFull: Integer;
    FInc: Integer;
    FEnumCastLines: Integer;
    FFacts: TDictionary<string, string>;
    procedure Probe(const pPhase, pMarker, pName: string; const pSrc, pDb: string);
    procedure ProbeAll(const pPhase, pSrc, pDb: string);
    procedure CheckBind(const pPhase, pMarker, pWant: string);
    procedure CheckNoEdge(const pPhase, pMarker: string);
    procedure CheckClassCast(const pPhase: string);
  public
    /// <summary>Indexes, probes, touches the using unit, re-indexes, probes again.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>full: EC-OWN binds TOwnKind to uEcUse.TOwnKind.</summary>
    [Test] procedure FullOwnBinds;
    /// <summary>full: EC-OWN writes no call edge.</summary>
    [Test] procedure FullOwnNoEdge;
    /// <summary>full: EC-USED binds TLibKind to uEcLib.TLibKind.</summary>
    [Test] procedure FullUsedBinds;
    /// <summary>full: EC-USED writes no call edge.</summary>
    [Test] procedure FullUsedNoEdge;
    /// <summary>full: NEG-AMBIGUOUS binds TClashE to uEcLib2.TClashE (last listed unit wins).</summary>
    [Test] procedure FullClashBinds;
    /// <summary>full: NEG-AMBIGUOUS writes no call edge.</summary>
    [Test] procedure FullClashNoEdge;
    /// <summary>full: NEG-QUALIFIED binds the unit-qualified TLibKind to uEcLib.TLibKind.</summary>
    [Test] procedure FullQualifiedBinds;
    /// <summary>full: NEG-QUALIFIED writes no call edge.</summary>
    [Test] procedure FullQualifiedNoEdge;
    /// <summary>full: NEG-CLASS TLibClass(pO) binds uEcLib.TLibClass, no call edge (1.69 HARDCAST-TYPE).</summary>
    [Test] procedure FullClassCastBindsType;
    /// <summary>calls-stage enum-casts: line present.</summary>
    [Test] procedure EnumCastsLinePresent;
    /// <summary>incremental index exits 0.</summary>
    [Test] procedure IncrementalIndexExitsZero;
    /// <summary>incremental: EC-OWN binds TOwnKind to uEcUse.TOwnKind.</summary>
    [Test] procedure IncOwnBinds;
    /// <summary>incremental: EC-OWN writes no call edge.</summary>
    [Test] procedure IncOwnNoEdge;
    /// <summary>incremental: EC-USED binds TLibKind to uEcLib.TLibKind.</summary>
    [Test] procedure IncUsedBinds;
    /// <summary>incremental: EC-USED writes no call edge.</summary>
    [Test] procedure IncUsedNoEdge;
    /// <summary>incremental: NEG-AMBIGUOUS binds TClashE to uEcLib2.TClashE.</summary>
    [Test] procedure IncClashBinds;
    /// <summary>incremental: NEG-AMBIGUOUS writes no call edge.</summary>
    [Test] procedure IncClashNoEdge;
    /// <summary>incremental: NEG-QUALIFIED binds the unit-qualified TLibKind to uEcLib.TLibKind.</summary>
    [Test] procedure IncQualifiedBinds;
    /// <summary>incremental: NEG-QUALIFIED writes no call edge.</summary>
    [Test] procedure IncQualifiedNoEdge;
    /// <summary>incremental: NEG-CLASS TLibClass(pO) binds uEcLib.TLibClass, no call edge (1.69 HARDCAST-TYPE).</summary>
    [Test] procedure IncClassCastBindsType;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.CR.G1,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

procedure TDLCrEnumCastBindTest.Probe(const pPhase, pMarker, pName: string; const pSrc, pDb: string);
begin
  var Hits: TArray<string>:= [];
  var Use: string:= TPath.Combine(pSrc, 'uEcUse.pas');
  for var L: string in TFile.ReadAllLines(Use) do
    if L.Contains('// ' + pMarker) then
      Hits:= Hits + [L];
  Assert.IsTrue(Length(Hits) = 1, 'marker ' + pMarker + ' found ' + Length(Hits).ToString + ' times');
  var Ln: Integer:= 0;
  var Ls: TArray<string>:= TFile.ReadAllLines(Use);
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].Contains('// ' + pMarker) then
      Ln:= I + 1;
  var R: TDLSqlResult:= TCR.Sql(pDb, FWork,
    'SELECT r.id, r.symbol_id, t.qualified_name AS tq, (SELECT COUNT(*) FROM call_edges e WHERE e.ref_id = r.id) AS edges ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols t ON t.id = r.symbol_id ' +
    'WHERE f.path LIKE ''%uEcUse.pas'' AND r.kind = ''call'' AND r.start_line = ' + Ln.ToString +
    ' AND r.name_text = ''' + pName + '''');
  var Bound: Integer:= 0;
  for var I: Integer:= 0 to R.RowCount - 1 do
    if R.Cell(I, 'symbol_id') <> '' then
      Inc(Bound);
  FFacts.AddOrSetValue(pPhase + '|' + pMarker + '|rows', R.RowCount.ToString);
  FFacts.AddOrSetValue(pPhase + '|' + pMarker + '|bound', Bound.ToString);
  if R.RowCount = 1 then
  begin
    FFacts.AddOrSetValue(pPhase + '|' + pMarker + '|tq', R.Cell(0, 'tq'));
    FFacts.AddOrSetValue(pPhase + '|' + pMarker + '|edges', R.Cell(0, 'edges'));
  end;
end;

procedure TDLCrEnumCastBindTest.ProbeAll(const pPhase, pSrc, pDb: string);
begin
  Probe(pPhase, 'EC-OWN', 'TOwnKind', pSrc, pDb);
  Probe(pPhase, 'EC-USED', 'TLibKind', pSrc, pDb);
  Probe(pPhase, 'NEG-AMBIGUOUS', 'TClashE', pSrc, pDb);
  Probe(pPhase, 'NEG-QUALIFIED', 'TLibKind', pSrc, pDb);
  Probe(pPhase, 'NEG-CLASS', 'TLibClass', pSrc, pDb);
end;

procedure TDLCrEnumCastBindTest.SetupFixture;
begin
  FFacts:= TDictionary<string, string>.Create;
  var Src: string;
  FWork:= TG1.StageFolder('enumcasts', 'enumcasts', Src);
  var Db: string:= TPath.Combine(FWork, 'enumcasts.sqlite');
  var First: TDLRunResult:= TCR.Index(Src, Db, FWork);
  FFull:= First.ExitCode;
  ProbeAll('full', Src, Db);
  FEnumCastLines:= Length(TG1.LinesWith(First.Both, 'enum-casts: '));
  var Use: string:= TPath.Combine(Src, 'uEcUse.pas');
  TFile.AppendAllText(Use, '{ touched }' + #13#10, TEncoding.ASCII);
  FInc:= TCR.Index(Src, Db, FWork).ExitCode;
  ProbeAll('inc', Src, Db);
end;

procedure TDLCrEnumCastBindTest.TearDownFixture;
begin
  FFacts.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrEnumCastBindTest.CheckBind(const pPhase, pMarker, pWant: string);
begin
  var Rows: string:= FFacts[pPhase + '|' + pMarker + '|rows'];  // dl:ok dictionary-get-without-check@57c9 -- REVIEWED 2026-12-03 DTEST1a-3: key was just stored by the fixture; a miss is a test failure
  var Got: string:= if Rows = '1' then FFacts[pPhase + '|' + pMarker + '|tq'] else 'rows=' + Rows;
  Assert.AreEqual(pWant, Got, pPhase + ' ' + pMarker);
end;

procedure TDLCrEnumCastBindTest.CheckNoEdge(const pPhase, pMarker: string);
begin
  Assert.AreEqual('1', FFacts[pPhase + '|' + pMarker + '|rows'], pPhase + ' ' + pMarker + ' rows');  // dl:ok dictionary-get-without-check@b9bf -- REVIEWED 2026-12-03 DTEST1a-3: key was just stored by the fixture; a miss is a test failure
  Assert.AreEqual('0', FFacts[pPhase + '|' + pMarker + '|edges'], pPhase + ' ' + pMarker + ' edges');
end;

procedure TDLCrEnumCastBindTest.CheckClassCast(const pPhase: string);
begin
  { 1.69 EXT169-RES-A HARDCAST-TYPE: the class cast binds the class type, identity only (was: stays unbound). }
  CheckBind(pPhase, 'NEG-CLASS', 'uEcLib.TLibClass');
  CheckNoEdge(pPhase, 'NEG-CLASS');
end;

procedure TDLCrEnumCastBindTest.IndexExitsZero;
begin
  Assert.IsTrue(FFull = 0, 'exit ' + FFull.ToString);
end;

procedure TDLCrEnumCastBindTest.FullOwnBinds;
begin
  CheckBind('full', 'EC-OWN', 'uEcUse.TOwnKind');
end;

procedure TDLCrEnumCastBindTest.FullOwnNoEdge;
begin
  CheckNoEdge('full', 'EC-OWN');
end;

procedure TDLCrEnumCastBindTest.FullUsedBinds;
begin
  CheckBind('full', 'EC-USED', 'uEcLib.TLibKind');
end;

procedure TDLCrEnumCastBindTest.FullUsedNoEdge;
begin
  CheckNoEdge('full', 'EC-USED');
end;

procedure TDLCrEnumCastBindTest.FullClashBinds;
begin
  CheckBind('full', 'NEG-AMBIGUOUS', 'uEcLib2.TClashE');
end;

procedure TDLCrEnumCastBindTest.FullClashNoEdge;
begin
  CheckNoEdge('full', 'NEG-AMBIGUOUS');
end;

procedure TDLCrEnumCastBindTest.FullQualifiedBinds;
begin
  CheckBind('full', 'NEG-QUALIFIED', 'uEcLib.TLibKind');
end;

procedure TDLCrEnumCastBindTest.FullQualifiedNoEdge;
begin
  CheckNoEdge('full', 'NEG-QUALIFIED');
end;

procedure TDLCrEnumCastBindTest.FullClassCastBindsType;
begin
  CheckClassCast('full');
end;

procedure TDLCrEnumCastBindTest.EnumCastsLinePresent;
begin
  Assert.IsTrue(FEnumCastLines = 1, 'enum-casts lines');
end;

procedure TDLCrEnumCastBindTest.IncrementalIndexExitsZero;
begin
  Assert.IsTrue(FInc = 0, 'exit ' + FInc.ToString);
end;

procedure TDLCrEnumCastBindTest.IncOwnBinds;
begin
  CheckBind('inc', 'EC-OWN', 'uEcUse.TOwnKind');
end;

procedure TDLCrEnumCastBindTest.IncOwnNoEdge;
begin
  CheckNoEdge('inc', 'EC-OWN');
end;

procedure TDLCrEnumCastBindTest.IncUsedBinds;
begin
  CheckBind('inc', 'EC-USED', 'uEcLib.TLibKind');
end;

procedure TDLCrEnumCastBindTest.IncUsedNoEdge;
begin
  CheckNoEdge('inc', 'EC-USED');
end;

procedure TDLCrEnumCastBindTest.IncClashBinds;
begin
  CheckBind('inc', 'NEG-AMBIGUOUS', 'uEcLib2.TClashE');
end;

procedure TDLCrEnumCastBindTest.IncClashNoEdge;
begin
  CheckNoEdge('inc', 'NEG-AMBIGUOUS');
end;

procedure TDLCrEnumCastBindTest.IncQualifiedBinds;
begin
  CheckBind('inc', 'NEG-QUALIFIED', 'uEcLib.TLibKind');
end;

procedure TDLCrEnumCastBindTest.IncQualifiedNoEdge;
begin
  CheckNoEdge('inc', 'NEG-QUALIFIED');
end;

procedure TDLCrEnumCastBindTest.IncClassCastBindsType;
begin
  CheckClassCast('inc');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrEnumCastBindTest);

end.
