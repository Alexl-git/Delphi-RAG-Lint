unit DLT.T2a3.CircularUsesDetail;

/// <summary>The circular-uses report section says WHAT to move: per edge `source -> target [section uses]`,
/// the coupling symbols (`needs:`), BREAK HERE only for a cycle with an interface edge, the opposite advice for
/// an implementation-only cycle, and the multi-line detail never reaches the one-line finding records.</summary>
/// <remarks>Twin of tests\autotest\run_circular_uses_detail.ps1 (9 checks -> 9 tests, same expectations).
/// Runs `lint-all` in-process on a scratch project and reads the lint-report-*.txt it writes. Category t2a3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_circular_uses_detail.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a3')]
  TDLT2a3CircularUsesDetailTest = class
  strict private
    FWork: string;
    FDbExists: Boolean;
    FReport: string;
    FSection: string;
    FFindingLines: TArray<string>;
    procedure Pair(const pName, pOther, pIntfUses, pImplUses, pBody: string);
  public
    /// <summary>Builds the two cycles, indexes, runs lint-all and splits the report.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>0: the fixture is indexed.</summary>
    [Test] procedure FixtureIndexed;
    /// <summary>0b: a report was written.</summary>
    [Test] procedure ReportWritten;
    /// <summary>1: CONTROL: a cycle is reported at all.</summary>
    [Test] procedure ControlCycleReported;
    /// <summary>2: per-edge lines appear, with the uses SECTION named.</summary>
    [Test] procedure PerEdgeLinesNameSection;
    /// <summary>3: the coupling SYMBOLS are named.</summary>
    [Test] procedure CouplingSymbolsNamed;
    /// <summary>4: the interface-edge cycle is marked BREAK HERE.</summary>
    [Test] procedure InterfaceEdgeBreakHere;
    /// <summary>5: an implementation-only cycle says so.</summary>
    [Test] procedure ImplOnlyCycleSaysSo;
    /// <summary>6: the two advice shapes do not both attach to the same cycle.</summary>
    [Test] procedure AdviceShapesNotMixed;
    /// <summary>7: circular-uses still emits standard one-line findings (one per cycle).</summary>
    [Test] procedure StandardOneLineFindings;
    /// <summary>8: no finding line carries the narrative (detail leaked into Message).</summary>
    [Test] procedure NoDetailLeakedIntoFindings;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2a3.Util,
  DLT.WorkDir;

procedure TDLT2a3CircularUsesDetailTest.Pair(const pName, pOther, pIntfUses, pImplUses, pBody: string);
var
  L: TArray<string>;
  Tn: string;
begin
  Tn:= 'T' + pName.Substring(1) + 'Thing';
  L:= ['unit ' + pName + ';', '', 'interface', ''];
  if pIntfUses <> '' then
    L:= L + ['uses', '  ' + pIntfUses + ';', ''];
  L:= L + ['type', '  ' + Tn + ' = class', '  public', '    procedure ' + pName.Substring(1) + 'Run;', '  end;', '',
    'implementation', ''];
  if pImplUses <> '' then
    L:= L + ['uses', '  ' + pImplUses + ';', ''];
  L:= L + ['procedure ' + Tn + '.' + pName.Substring(1) + 'Run;', 'var', '  X: ' + pBody, 'begin', '  X:= ' + pBody.Replace(';', '') + '.Create;',
    '  X.' + pOther.Substring(1) + 'Run;', 'end;', '', 'end.'];
  TT2a3.Put(TPath.Combine(FWork, pName + '.pas'), L);
end;

procedure TDLT2a3CircularUsesDetailTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a3-cycdetail');
  // cycle 1: uAlpha <-> uBeta, uAlpha's edge is an INTERFACE uses (must say BREAK HERE).
  Pair('uAlpha', 'uBeta', 'uBeta', '', 'TBetaThing;');
  Pair('uBeta', 'uAlpha', '', 'uAlpha', 'TAlphaThing;');
  // cycle 2: uGam <-> uDel, BOTH edges implementation-only.
  Pair('uGam', 'uDel', '', 'uDel', 'TDelThing;');
  Pair('uDel', 'uGam', '', 'uGam', 'TGamThing;');
  var C: Integer;
  var Db: string:= TPath.Combine(FWork, 'fx.sqlite');
  TT2a3.Verb(['index', FWork, '--db', Db, '--rebuild'], FWork, C);
  FDbExists:= TFile.Exists(Db);
  TT2a3.Verb(['lint-all', '--db', Db, '--quiet'], FWork, C);
  var Newest: string:= '';
  var NewestTime: TDateTime:= 0;
  { 1.67 TAILS167-LINT T3: the default report goes to <temp>\drag-lint\reports\<db base>\ (no longer beside the DB) }
  var ReportDir: string:= TPath.Combine(TPath.Combine(TPath.Combine(TPath.GetTempPath, 'drag-lint'), 'reports'), 'fx');  // dl-hyg:ok READS where the in-process engine wrote its default report: this run's redirected TEMP
  for var Dir: string in [ReportDir, TPath.Combine(FWork, '_D-RAG'), FWork] do
    if TDirectory.Exists(Dir) then
      for var F: string in TDirectory.GetFiles(Dir, 'lint-report-*.txt') do
        if (Newest = '') or (TFile.GetLastWriteTime(F) > NewestTime) then
        begin
          Newest:= F;
          NewestTime:= TFile.GetLastWriteTime(F);
        end;
  FReport:= Newest;
  if FReport = '' then
    Exit;
  var Lines: TArray<string>:= TFile.ReadAllText(FReport).Replace(#13#10, #10).Split([#10]);
  var SecEnd: Integer:= 0;
  for var I: Integer:= 0 to High(Lines) do
    if TT2a3.Rx(Lines[I], '  \[(error|warning|info|hint)\]') then
    begin
      SecEnd:= I;
      Break;
    end;
  FSection:= '';
  for var I: Integer:= 0 to (if SecEnd > 0 then SecEnd - 1 else 0) do
    FSection:= FSection + Lines[I] + #10;
  for var L: string in Lines do
    if TT2a3.Rx(L, '\[warning\] circular-uses:') then
      FFindingLines:= FFindingLines + [L];
end;

procedure TDLT2a3CircularUsesDetailTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a3CircularUsesDetailTest.FixtureIndexed;
begin
  Assert.IsTrue(FDbExists, 'fx.sqlite missing');
end;

procedure TDLT2a3CircularUsesDetailTest.ReportWritten;
begin
  Assert.AreNotEqual('', FReport, 'no lint-report-*.txt under ' + FWork);
end;

procedure TDLT2a3CircularUsesDetailTest.ControlCycleReported;
begin
  Assert.IsTrue(TT2a3.Rx(FSection, 'Circular unit dependency'), 'no cycle found -- every assertion below would be vacuous');
end;

procedure TDLT2a3CircularUsesDetailTest.PerEdgeLinesNameSection;
begin
  Assert.IsTrue(TT2a3.Rx(FSection, '->.*\[(interface|implementation) uses\]'), 'section=' + FSection);
end;

procedure TDLT2a3CircularUsesDetailTest.CouplingSymbolsNamed;
begin
  Assert.IsTrue(TT2a3.Rx(FSection, 'needs: \w'), 'section=' + FSection);
end;

procedure TDLT2a3CircularUsesDetailTest.InterfaceEdgeBreakHere;
begin
  Assert.IsTrue(TT2a3.Rx(FSection, 'BREAK HERE'), 'uAlpha uses uBeta in its INTERFACE; section=' + FSection);
end;

procedure TDLT2a3CircularUsesDetailTest.ImplOnlyCycleSaysSo;
begin
  Assert.IsTrue(TT2a3.Rx(FSection, 'every edge is implementation-section'), 'section=' + FSection);
end;

procedure TDLT2a3CircularUsesDetailTest.AdviceShapesNotMixed;
begin
  Assert.IsFalse(TT2a3.Rx(FSection, 'break it at an edge marked BREAK HERE[\s\S]*every edge is implementation-section[\s\S]*break it at an edge marked'),
    'the two advice shapes attach to the same cycle');
end;

procedure TDLT2a3CircularUsesDetailTest.StandardOneLineFindings;
begin
  Assert.IsTrue(Length(FFindingLines) >= 2, 'found ' + Length(FFindingLines).ToString + ' (expected one per cycle)');
end;

procedure TDLT2a3CircularUsesDetailTest.NoDetailLeakedIntoFindings;
begin
  var Leaked: Integer:= 0;
  for var L: string in FFindingLines do
    if TT2a3.Rx(L, 'needs: |BREAK HERE') then
      Inc(Leaked);
  Assert.AreEqual(0, Leaked, 'detail leaked into a finding line');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a3CircularUsesDetailTest);

end.
