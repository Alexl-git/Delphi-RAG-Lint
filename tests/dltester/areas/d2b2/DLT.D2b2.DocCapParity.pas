unit DLT.D2b2.DocCapParity;

/// <summary>The doc-drift checker and the document writer build doc facts with the SAME caps (run_doc_cap_parity.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_cap_parity.ps1 (7 checks -> 7 tests). Category d2b2.
/// A local .drag-lint.json (found by walking up from the spawned engine's cwd) sets docs.max_return_cases;
/// only that value changes between phases. PRECONDITION tests fail (not skip) when the fixture produced no
/// truncated Returns: line, because every later test would then be vacuous.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Checker/writer cap parity.</summary>
  [TestFixture]
  [Category('d2b2')]
  TDLD2b2DocCapParityTest = class
  strict private
    FWork: string;
    FReturnsLines: Integer;
    FShown: Integer;
    FSeventhShown: Boolean;
    FStale6: Integer;
    FStale20: Integer;
    FSame: Boolean;
    FSecondOut: string;
  public
    /// <summary>Runs the four phases once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>PRECONDITION: exactly one Returns: fact line.</summary>
    [Test] procedure PreconditionOneReturnsLine;
    /// <summary>PRECONDITION: exactly 6 of 9 cases shown (cap took effect).</summary>
    [Test] procedure PreconditionSixOfNineShown;
    /// <summary>PRECONDITION: the 7th case 'g' is not shown.</summary>
    [Test] procedure PreconditionSeventhAbsent;
    /// <summary>POSITIVE: zero "managed facts block is out of date" at cap 6.</summary>
    [Test] procedure PositiveZeroStaleAtCap6;
    /// <summary>NEGATIVE CONTROL: the finding fires when the caps diverge (cap 20).</summary>
    [Test] procedure NegativeControlFiresAtCap20;
    /// <summary>CONVERGENCE: file byte-identical after the second pass.</summary>
    [Test] procedure ConvergenceByteIdentical;
    /// <summary>CONVERGENCE: the second pass applied 0 edits.</summary>
    [Test] procedure ConvergenceZeroEdits;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  FIXTURE = 'unit uCapPar;'#10'interface'#10'/// <summary>Maps a kind to its code.</summary>'#10 +
    '/// <returns>The mapped code.</returns>'#10'function Grab(const AKind: Integer): string;'#10 +
    'procedure Caller01;'#10'implementation'#10'function Grab(const AKind: Integer): string;'#10'begin'#10 +
    '  Result := ''a'';'#10'  if AKind = 1 then Result := ''b'';'#10'  if AKind = 2 then Result := ''c'';'#10 +
    '  if AKind = 3 then Result := ''d'';'#10'  if AKind = 4 then Result := ''e'';'#10 +
    '  if AKind = 5 then Result := ''f'';'#10'  if AKind = 6 then Result := ''g'';'#10 +
    '  if AKind = 7 then Result := ''h'';'#10'  if AKind = 8 then Result := ''i'';'#10'end;'#10 +
    'procedure Caller01; begin Grab(1); end;'#10'end.'#10;

procedure SetCap(const pManifest: string; pCap: Integer);
begin
  TFile.WriteAllText(pManifest, '{ "docs": { "max_return_cases": ' + IntToStr(pCap) + ', "max_callers": 5 } }', TEncoding.ASCII);  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: max_callers value of the old runner's manifest
end;

procedure TDLD2b2DocCapParityTest.SetupFixture;
begin
  var Dir: string;
  FWork:= TD1.NewWork('d2b2capparity', Dir);
  Dir:= FWork + '\fx';
  ForceDirectories(Dir);
  var UnitFile: string:= Dir + '\uCapPar.pas';
  var Db: string:= Dir + '\fx.sqlite';
  var Manifest: string:= Dir + '\.drag-lint.json';
  TD1.Put(UnitFile, FIXTURE);
  SetCap(Manifest, 6);  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: docs.max_return_cases cap under test
  TD1.Spawn(['index', Dir, '--db', Db], Dir);
  TD1.Spawn(['document', '--qname', 'uCapPar.Grab', '--db', Db, '--apply', '--no-backup'], Dir);
  var Text: string:= TD1.Get(UnitFile);
  var RetLine: string:= '';
  FReturnsLines:= 0;
  for var L: string in TD1.Lines(Text) do
    if TD1.M(L, 'Returns:') then
    begin
      if FReturnsLines = 0 then
        RetLine:= L;
      Inc(FReturnsLines);
    end;
  FShown:= TRegEx.Matches(RetLine, '''[a-i]''').Count;
  FSeventhShown:= TRegEx.IsMatch(RetLine, '''g''', [roIgnoreCase]);
  TD1.Spawn(['index', Dir, '--db', Db], Dir);
  // doc-drift is a lint-all rule: `lint <file>` omits it (see the old runner's header)
  FStale6:= TRegEx.Matches(TD1.Spawn(['lint-all', '--db', Db], Dir).Both, 'managed facts block is out of date').Count;
  SetCap(Manifest, 20);  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: diverging cap of the negative control
  FStale20:= TRegEx.Matches(TD1.Spawn(['lint-all', '--db', Db], Dir).Both, 'managed facts block is out of date').Count;
  SetCap(Manifest, 6);  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: docs.max_return_cases cap under test
  var Before: string:= TD1.Get(UnitFile);
  FSecondOut:= TD1.Spawn(['document', '--qname', 'uCapPar.Grab', '--db', Db, '--apply', '--no-backup'], Dir).Both;
  FSame:= Before = TD1.Get(UnitFile);
end;

procedure TDLD2b2DocCapParityTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b2DocCapParityTest.PreconditionOneReturnsLine;
begin
  Assert.AreEqual(1, FReturnsLines, 'Returns: fact lines (0 = the fixture is vacuous)');
end;

procedure TDLD2b2DocCapParityTest.PreconditionSixOfNineShown;
begin
  Assert.AreEqual(6, FShown, 'cases shown (cap took effect)');  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: the cap under test
end;

procedure TDLD2b2DocCapParityTest.PreconditionSeventhAbsent;
begin
  Assert.IsFalse(FSeventhShown, '7th case g shown (past cap)');
end;

procedure TDLD2b2DocCapParityTest.PositiveZeroStaleAtCap6;
begin
  Assert.AreEqual(0, FStale6, 'stale findings at cap 6');
end;

procedure TDLD2b2DocCapParityTest.NegativeControlFiresAtCap20;
begin
  Assert.IsTrue(FStale20 >= 1, 'the finding must fire when the caps diverge; count=' + IntToStr(FStale20));
end;

procedure TDLD2b2DocCapParityTest.ConvergenceByteIdentical;
begin
  Assert.IsTrue(FSame, 'file changed by the second pass');
end;

procedure TDLD2b2DocCapParityTest.ConvergenceZeroEdits;
begin
  Assert.IsFalse(TD1.M(FSecondOut, '[1-9]\d* edit\(s\) applied'), FSecondOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b2DocCapParityTest);

end.
