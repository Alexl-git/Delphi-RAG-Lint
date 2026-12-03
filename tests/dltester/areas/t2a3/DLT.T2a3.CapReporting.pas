unit DLT.T2a3.CapReporting;

/// <summary>Every capped list SAYS it was capped: `context --max-callers` (`3 of 7`, note, JSON omitted/cap),
/// `query --text --limit` and `top --limit` (a lower-bound note), the note on stderr under --json, exit code
/// unchanged by the cap, and a cap that is NOT reached prints no omitted line (positive controls).</summary>
/// <remarks>Twin of tests\autotest\run_cap_reporting.ps1 (15 checks -> 15 tests, same expectations). The usage
/// log is switched off (DRAGLINT_USAGE_LOG=0) for the fixture's lifetime. Category t2a3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_cap_reporting.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a3')]
  TDLT2a3CapReportingTest = class
  strict private
    FWork: string;
    FDb: string;
    FOldLog: string;
    function Ctx(const pExtra: array of string): string;
    function Q(const pArgs: array of string; out pCode: Integer): string;
  public
    /// <summary>Builds and indexes the fixture (7 call sites of TW.Save).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder and restores the usage-log variable.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure FixtureIndexBuilt;
    /// <summary>T1: context header says `3 of 7`.</summary>
    [Test] procedure ContextHeaderThreeOfSeven;
    /// <summary>T1b: context prints the omitted note with the rerun hint.</summary>
    [Test] procedure ContextOmittedNote;
    /// <summary>T1c: context json omitted = 4.</summary>
    [Test] procedure ContextJsonOmitted;
    /// <summary>T1d: context json cap = 3 and caller_count stays 3.</summary>
    [Test] procedure ContextJsonCap;
    /// <summary>P1: POSITIVE CONTROL: cap 50 prints Callers (7) and no omitted line.</summary>
    [Test] procedure ControlContextCapNotReached;
    /// <summary>P1b: POSITIVE CONTROL: json omitted 0, cap 50.</summary>
    [Test] procedure ControlContextJsonNotReached;
    /// <summary>V: the phrase has more than 2 hits.</summary>
    [Test] procedure PhraseHasManyHits;
    /// <summary>T2: query --text --limit 2 prints an omitted note.</summary>
    [Test] procedure QueryTextOmittedNote;
    /// <summary>T2b: exit code is unchanged by the cap.</summary>
    [Test] procedure QueryTextExitUnchanged;
    /// <summary>T2c: POSITIVE CONTROL: --limit 50 prints no omitted line.</summary>
    [Test] procedure ControlQueryTextNoNote;
    /// <summary>T3: query --text --json stdout stays a parseable array of 2.</summary>
    [Test] procedure QueryTextJsonBareArray;
    /// <summary>T3b: the note goes to stderr under --json.</summary>
    [Test] procedure QueryTextJsonNoteOnStderr;
    /// <summary>T4: top --limit 1 prints an omitted note.</summary>
    [Test] procedure TopOmittedNote;
    /// <summary>T4b: top --limit 1 prints exactly one data row.</summary>
    [Test] procedure TopOneDataRow;
    /// <summary>T4c: POSITIVE CONTROL: top --limit 500 prints no omitted line.</summary>
    [Test] procedure ControlTopNoNote;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Engine,
  DLT.T2a3.Util,
  DLT.WorkDir;

const
  USAGE_VAR = 'DRAGLINT_USAGE_LOG';
  CALL_SITES = 7;  // distinct TW.Save call sites of the fixture
  SMALL_CAP = 3;  // --max-callers below the caller count
  BIG_CAP = 50;  // --max-callers above the caller count
  SMALL_LIMIT = 2;  // the --limit the omitted note is asked for
  JSON_SHOW = 120;  // characters of stdout quoted in a failure message

function TDLT2a3CapReportingTest.Ctx(const pExtra: array of string): string;
var
  Args: TArray<string>;
  C: Integer;
begin
  Args:= ['context', '--task', 'modify uW.TW.Save', '--db', FDb];
  for var A: string in pExtra do
    Args:= Args + [A];
  Result:= TT2a3.Verb(Args, FWork, C);
end;

function TDLT2a3CapReportingTest.Q(const pArgs: array of string; out pCode: Integer): string;
begin
  Result:= TT2a3.Verb(pArgs, FWork, pCode);
end;

procedure TDLT2a3CapReportingTest.SetupFixture;
begin
  FOldLog:= GetEnvironmentVariable(USAGE_VAR);
  SetEnvironmentVariable(USAGE_VAR, '0');
  FWork:= TDLWorkDir.New('t2a3-capreport');
  var Src: string:= TPath.Combine(FWork, 'src');
  TT2a3.Put(TPath.Combine(Src, 'uW.pas'), ['unit uW;', '', 'interface', '', 'type', '  TW = class', '  public',
    '    class procedure Save(const AName: string);', '  end;', '', 'implementation', '',
    'class procedure TW.Save(const AName: string);', 'begin', 'end;', '', 'end.']);
  var Body: TArray<string>:= ['unit uUse;', '', 'interface', '', 'procedure Run;', '', 'implementation', '', 'uses uW;', '',
    'procedure Run;', 'begin'];
  for var I: Integer:= 1 to CALL_SITES do
    Body:= Body + [Format('  TW.Save(''zzcapphrase %d'');', [I])];
  Body:= Body + ['end;', '', 'end.'];
  TT2a3.Put(TPath.Combine(Src, 'uUse.pas'), Body);
  FDb:= TPath.Combine(FWork, 'cap.sqlite');
  var C: Integer;
  Q(['index', Src, '--db', FDb], C);
end;

procedure TDLT2a3CapReportingTest.TearDownFixture;
begin
  if FOldLog = '' then
    SetEnvironmentVariable(USAGE_VAR, nil)
  else
    SetEnvironmentVariable(USAGE_VAR, PChar(FOldLog));
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a3CapReportingTest.FixtureIndexBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), FDb);
end;

procedure TDLT2a3CapReportingTest.ContextHeaderThreeOfSeven;
begin
  Assert.IsTrue(TT2a3.Rx(Ctx(['--max-callers', '3', '--format', 'markdown']), '## Callers \(3 of 7\)'), 'header');
end;

procedure TDLT2a3CapReportingTest.ContextOmittedNote;
begin
  Assert.IsTrue(TT2a3.Rx(Ctx(['--max-callers', '3', '--format', 'markdown']), '-- 4 omitted by cap 3; rerun with --max-callers 7'), 'note');
end;

procedure TDLT2a3CapReportingTest.ContextJsonOmitted;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Ctx(['--max-callers', '3', '--format', 'json']));
  try
    Assert.AreEqual(4, (V as TJSONObject).GetValue<Integer>('omitted'), 'omitted');
  finally
    V.Free;
  end;
end;

procedure TDLT2a3CapReportingTest.ContextJsonCap;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Ctx(['--max-callers', '3', '--format', 'json']));
  try
    var O: TJSONObject:= V as TJSONObject;
    Assert.IsTrue((O.GetValue<Integer>('cap') = SMALL_CAP) and (O.GetValue<Integer>('caller_count') = SMALL_CAP),
      Format('cap=%d caller_count=%d', [O.GetValue<Integer>('cap'), O.GetValue<Integer>('caller_count')]));
  finally
    V.Free;
  end;
end;

procedure TDLT2a3CapReportingTest.ControlContextCapNotReached;
begin
  var M: string:= Ctx(['--max-callers', '50', '--format', 'markdown']);
  Assert.IsTrue(TT2a3.Rx(M, '## Callers \(7\)') and not TT2a3.Rx(M, 'omitted'), 'cap 50: ' + M);
end;

procedure TDLT2a3CapReportingTest.ControlContextJsonNotReached;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Ctx(['--max-callers', '50', '--format', 'json']));
  try
    var O: TJSONObject:= V as TJSONObject;
    Assert.IsTrue((O.GetValue<Integer>('omitted') = 0) and (O.GetValue<Integer>('cap') = BIG_CAP),
      Format('omitted=%d cap=%d', [O.GetValue<Integer>('omitted'), O.GetValue<Integer>('cap')]));
  finally
    V.Free;
  end;
end;

procedure TDLT2a3CapReportingTest.PhraseHasManyHits;
begin
  var C: Integer;
  var Full: string:= Q(['query', '--text', 'zzcapphrase', '--db', FDb, '--limit', '50'], C);
  var N: Integer:= TT2a3.CountLines(Full, 'zzcapphrase');
  Assert.IsTrue(N > SMALL_LIMIT, Format('got %d: %s', [N, Full]));
end;

procedure TDLT2a3CapReportingTest.QueryTextOmittedNote;
begin
  var C: Integer;
  var T: string:= Q(['query', '--text', 'zzcapphrase', '--db', FDb, '--limit', '2'], C);
  Assert.IsTrue(TT2a3.Rx(T, '-- at least \d+ omitted by cap 2; rerun with --limit 4'), T);
end;

procedure TDLT2a3CapReportingTest.QueryTextExitUnchanged;
begin
  var Capped, Full: Integer;
  Q(['query', '--text', 'zzcapphrase', '--db', FDb, '--limit', '2'], Capped);
  Q(['query', '--text', 'zzcapphrase', '--db', FDb, '--limit', '50'], Full);
  Assert.AreEqual(Full, Capped, 'exit code capped vs uncapped');
end;

procedure TDLT2a3CapReportingTest.ControlQueryTextNoNote;
begin
  var C: Integer;
  Assert.IsFalse(TT2a3.Rx(Q(['query', '--text', 'zzcapphrase', '--db', FDb, '--limit', '50'], C), 'omitted'), 'limit 50 note');
end;

procedure TDLT2a3CapReportingTest.QueryTextJsonBareArray;
begin
  var C: Integer;
  var J: string:= Q(['query', '--text', 'zzcapphrase', '--db', FDb, '--limit', '2', '--json'], C);
  var V: TJSONValue:= TJSONObject.ParseJSONValue(J);
  try
    Assert.IsTrue((V is TJSONArray) and ((V as TJSONArray).Count = 2), 'stdout=' + Copy(J, 1, JSON_SHOW));
  finally
    V.Free;
  end;
end;

procedure TDLT2a3CapReportingTest.QueryTextJsonNoteOnStderr;
begin
  var R: TDLRunResult:= TDLEngine.Run(['query', '--text', 'zzcapphrase', '--db', FDb, '--limit', '2', '--json'], FWork);
  Assert.IsTrue(TT2a3.Rx(R.StdErr, 'omitted by cap 2'), 'stderr=' + R.StdErr);
end;

procedure TDLT2a3CapReportingTest.TopOmittedNote;
begin
  var C: Integer;
  var T: string:= Q(['top', '--db', FDb, '--limit', '1'], C);
  Assert.IsTrue(TT2a3.Rx(T, '-- at least 1 omitted by cap 1; rerun with --limit 2'), T);
end;

procedure TDLT2a3CapReportingTest.TopOneDataRow;
begin
  var C: Integer;
  var T: string:= Q(['top', '--db', FDb, '--limit', '1'], C);
  Assert.AreEqual(1, TT2a3.CountLines(T, '^\s+\d+\s'), T);
end;

procedure TDLT2a3CapReportingTest.ControlTopNoNote;
begin
  var C: Integer;
  Assert.IsFalse(TT2a3.Rx(Q(['top', '--db', FDb, '--limit', '500'], C), 'omitted'), 'top limit 500 note');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a3CapReportingTest);

end.
