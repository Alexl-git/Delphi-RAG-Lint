unit DLT.V270claims27b.LineDelete;

/// <summary>The automatic fixes that delete whole lines never take other code with them (2.7 CLAIMS27-B).</summary>
/// <remarks>Per rule one unit in tests\autofix\v270-linedel: the statement or declaration alone on its line, two on a line, a
/// single-line `if`, a `case` branch and a trailing comment, as far as the rule reports them. The unit is built with dcc and run,
/// fixed with `lint-all --fix --apply` (no compile gate: the bytes themselves are judged), compared with its .expected.pas, built and
/// run again, also with the define ALT, whose branches the lint does not see. Until 2.6.0 self-assignment, unused-local and unused-private-member lost code here. Compiler checks pass as
/// skipped without rsvars.bat.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One test per rule whose fix deletes lines, and one for the reason given when a finding is left alone.</summary>
  [TestFixture]
  [Category('v270claims27b')]
  TLineDeleteTest = class
  public
    /// <summary>The fix writes the expected bytes with CRLF line ends, the program prints what it printed before in both builds
    /// (with and without the define ALT), and a second run changes nothing.</summary>
    /// <param name="pCase">Base name of the fixture: the rule id, with `~shape` behind it when a rule has several.</param>
    [Test]
    [TestCaseProvider('DLTLineDelete')]
    procedure FixKeepsOtherCode(const pCase: string);
    /// <summary>A finding that stays is named with its line and the reason.</summary>
    [Test]
    procedure RefusalSaysWhy;
    /// <summary>`X:= X` stays when X is a property (own, inherited, array, default), stands in a with statement or has a call in its
    /// index, and the reason names the code that would no longer run.</summary>
    [Test]
    procedure SelfAssignmentOfAPropertyStays;
    /// <summary>Without an index only the routine's own locals and parameters are proved: fields, unit variables and properties
    /// stay.</summary>
    [Test]
    procedure WithoutAnIndexOnlyLocalsAreProved;
    /// <summary>What a batch (no --fix-rule) writes unasked gives the same output for the edge inputs of the fixture: nil, an empty
    /// string or list, a missing key, an exception, a getter that counts, NaN, the ends of a type, a Variant.</summary>
    /// <param name="pCase">Base name of the fixture in tests\autofix\v270-edge: the rule id, `~shape` behind it; `~asked`: a rule that is off by
    /// default, run with --enable and --fix-rule.</param>
    [Test]
    [TestCaseProvider('DLTFixEdges')]
    procedure BatchFixKeepsTheResult(const pCase: string);
    /// <summary>A repair that changes a result on purpose is listed as possible / result-may-differ by a batch, and is written when
    /// --fix-rule names the rule.</summary>
    [Test]
    procedure ResultChangingFixWaitsForTheRequest;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.Rtti,
  DUnitX.Types,
  DUnitX.InternalDataProvider,
  DUnitX.TestDataProvider,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.SharedFixture,
  DLT.WorkDir,
  DLT.Fix.Common;

const
  FIXTURES = 'tests\autofix\v270-linedel\';
  EDGES = 'tests\autofix\v270-edge\';
  RUN_TIMEOUT_MS = 60000;
  MAIN_DPR = 'program Main;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses'#13#10'  Fixture in ''Fixture.pas'';'#13#10'begin'#13#10'  Run;'#13#10'end.'#13#10;
  EXPECTED = '.expected.pas';
  { these need the ancestors of the class to be known }
  LIBRARY_RULES: array[0..2] of string = ('with-statement', 'nested-with', 'with-hides-outer-symbol');
  LIBRARY_NAME = 'library.sqlite';
  LIBRARY_SOURCE = 'tests\lint-claims\b\library';  { a stand-in with TObject: the installed index may be in a rebuild }

type
  /// <summary>Supplies the fixtures of the edge inputs, one case per unit.</summary>
  TFixEdgeProvider = class(TTestDataProvider)
  strict private
    FNames: TArray<string>;
  public
    /// <summary>Scans the fixture folder once.</summary>
    constructor Create; override;
    /// <summary>Number of cases.</summary>
    function GetCaseCount(const pMethodName: string): Integer; override;
    /// <summary>The case name.</summary>
    function GetCaseName(const pMethodName: string; const pCaseNumber: Integer): string; override;
    /// <summary>The single parameter: the case name.</summary>
    function GetCaseParams(const pMethodName: string; const pCaseNumber: Integer): TValueArray; override;
  end;

  /// <summary>Supplies the fixture names, one case per unit that has an .expected.pas beside it.</summary>
  TLineDeleteProvider = class(TTestDataProvider)
  strict private
    FNames: TArray<string>;
  public
    /// <summary>Scans the fixture folder once.</summary>
    constructor Create; override;
    /// <summary>Number of cases.</summary>
    function GetCaseCount(const pMethodName: string): Integer; override;
    /// <summary>The case name.</summary>
    function GetCaseName(const pMethodName: string; const pCaseNumber: Integer): string; override;
    /// <summary>The single parameter: the case name.</summary>
    function GetCaseParams(const pMethodName: string; const pCaseNumber: Integer): TValueArray; override;
  end;

constructor TLineDeleteProvider.Create;  // dl:ok missing-inherited-ctor@8253 -- REVIEWED 2026-12-25 CLAIMS27-B: TTestDataProvider.Create is abstract
begin
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURES), '*' + EXPECTED) do
    FNames:= FNames + [TPath.GetFileName(F).Replace(EXPECTED, '')];
end;

function TLineDeleteProvider.GetCaseCount(const pMethodName: string): Integer;
begin
  Result:= Length(FNames);
end;

function TLineDeleteProvider.GetCaseName(const pMethodName: string; const pCaseNumber: Integer): string;
begin
  Result:= FNames[pCaseNumber];
end;

function TLineDeleteProvider.GetCaseParams(const pMethodName: string; const pCaseNumber: Integer): TValueArray;
begin
  Result:= [TValue.From<string>(FNames[pCaseNumber])];
end;

constructor TFixEdgeProvider.Create;  // dl:ok missing-inherited-ctor@9f72 -- REVIEWED 2026-12-25 CLAIMS27-B: TTestDataProvider.Create is abstract
begin
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(EDGES), '*.pas') do FNames:= FNames + [TPath.GetFileNameWithoutExtension(F)];
end;

function TFixEdgeProvider.GetCaseCount(const pMethodName: string): Integer;
begin
  Result:= Length(FNames);
end;

function TFixEdgeProvider.GetCaseName(const pMethodName: string; const pCaseNumber: Integer): string;
begin
  Result:= FNames[pCaseNumber];
end;

function TFixEdgeProvider.GetCaseParams(const pMethodName: string; const pCaseNumber: Integer): TValueArray;
begin
  Result:= [TValue.From<string>(FNames[pCaseNumber])];
end;

{ Copies the case's unit to pWork as Fixture.pas beside a program that calls it, and the units it may use. }
procedure Prepare(const pWork, pCase: string; const pFolder: string = FIXTURES);
begin
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURES + 'units'), '*.pas') do
    TFile.Copy(F, TPath.Combine(pWork, TPath.GetFileName(F)));
  TFile.Copy(TDLPaths.Repo(pFolder + pCase + '.pas'), TPath.Combine(pWork, 'Fixture.pas'));
  TFile.WriteAllText(TPath.Combine(pWork, 'Main.dpr'), MAIN_DPR, TEncoding.ASCII);
end;

{ Builds and runs Main.dpr: its output, or the compiler errors after 'BUILD FAILED'. }
function OutputOf(const pWork, pDefine: string): string;
begin
  var Exe: string:= TPath.Combine(pWork, 'Main.exe');
  if TFile.Exists(Exe) then TFile.Delete(Exe);
  var Detail: string;
  if not TFix.Compiles(pWork, 'Main.dpr', '-B -Q -D' + pDefine, Detail) then Exit('BUILD FAILED ' + Detail);
  if not TFile.Exists(Exe) then Exit('');   { no compiler here }
  Result:= TDLProcess.Run(Exe, [], pWork, RUN_TIMEOUT_MS).StdOut;
end;

{ The output of both builds; the second one only for a unit that asks for it. }
function OutputsOf(const pWork, pCase: string): string;
begin
  Result:= OutputOf(pWork, 'NONE');
  if TFile.ReadAllText(TDLPaths.Repo(FIXTURES + pCase + '.pas')).Contains('DEF ALT}') then
    Result:= Result + '--- ALT ---' + OutputOf(pWork, 'ALT');
end;

{ Indexes pWork and applies the rule's fix. }
function ApplyFix(const pWork, pRule: string): string;
begin
  var Db: string:= TPath.Combine(pWork, 'i.sqlite');
  var Lib: string:= 'none';
  if MatchText(pRule, LIBRARY_RULES) then
  begin
    Lib:= TPath.Combine(TDLSharedFixture.Folder('claims-b-library', procedure(pDir: string)
      begin
        TDLEngine.Run(['index', TDLPaths.Repo(LIBRARY_SOURCE), '--db', TPath.Combine(pDir, LIBRARY_NAME), '--library-db', 'none'], pDir);
      end), LIBRARY_NAME);
  end;
  TDLEngine.Run(['index', pWork, '--db', Db, '--library-db', Lib], pWork);
  Result:= TDLEngine.Run(['lint-all', '--db', Db, '--library-db', Lib, '--rule', pRule, '--fix', '--fix-rule', pRule, '--apply',
    '--no-backup', '--no-compile-gate'], pWork).Both;
end;

procedure TLineDeleteTest.FixKeepsOtherCode(const pCase: string);
begin
  var Rule: string:= pCase.Split(['~'])[0];
  var Work: string:= TDLWorkDir.New('v270linedel');
  try
    Prepare(Work, pCase);
    var Pas: string:= TPath.Combine(Work, 'Fixture.pas');
    var Before: string:= OutputsOf(Work, pCase);
    Assert.DoesNotContain(Before, 'BUILD FAILED', 'the fixture itself');
    var Log: string:= ApplyFix(Work, Rule);
    var Written: string:= TFile.ReadAllText(Pas);
    Assert.AreEqual(TFile.ReadAllText(TDLPaths.Repo(FIXTURES + pCase + EXPECTED)), Written, 'the written bytes; the engine said: ' + Log);
    Assert.DoesNotContain(Written.Replace(#13#10, ''), #10, 'a bare LF');
    Assert.AreEqual(Before, OutputsOf(Work, pCase), 'the program after the fix');
    Log:= ApplyFix(Work, Rule);
    Assert.AreEqual(Written, TFile.ReadAllText(Pas), 'the second run; the engine said: ' + Log);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;
procedure TLineDeleteTest.RefusalSaysWhy;
begin
  var Work: string:= TDLWorkDir.New('v270linedel');
  try
    Prepare(Work, 'self-assignment');
    var Log: string:= ApplyFix(Work, 'self-assignment');
    Assert.Contains(Log, 'Fixture.pas:28 self-assignment not fixed: it is the one statement after `then`');
    Assert.Contains(Log, 'Fixture.pas:40 self-assignment not fixed: its line carries a dl:ok review');
    Assert.Contains(Log, 'Fixture.pas:43 self-assignment not fixed: it is the one statement after `:`');
    Assert.Contains(Log, 'Fixture.pas:53 self-assignment not fixed: it spans lines');
    TDLWorkDir.Drop(Work);
    Work:= TDLWorkDir.New('v270linedel');
    Prepare(Work, 'code-after-exit');
    Assert.Contains(ApplyFix(Work, 'code-after-exit'), 'code-after-exit not fixed: the dead code holds a comment');
    TDLWorkDir.Drop(Work);
    Work:= TDLWorkDir.New('v270linedel');
    Prepare(Work, 'unused-local~ifdef');
    { 2.11: a local that a branch left out of this build uses is no finding any more; the refusal left is another one }
    Log:= ApplyFix(Work, 'unused-local');
    Assert.IsFalse(Log.Contains('a conditional branch this build leaves out'), Log);
    Assert.Contains(Log, 'Fixture.pas:46 unused-local not fixed');
    Assert.Contains(Log, 'fix: 2 certain (applied)');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TLineDeleteTest.SelfAssignmentOfAPropertyStays;
begin
  var Work: string:= TDLWorkDir.New('v270linedel');
  try
    Prepare(Work, 'self-assignment~property');
    var Log: string:= ApplyFix(Work, 'self-assignment');
    Assert.Contains(Log, 'self-assignment not fixed: Own is a property, whose access may run code');
    Assert.Contains(Log, 'self-assignment not fixed: FRows is a property, whose access may run code');
    Assert.Contains(Log, 'self-assignment not fixed: Cells is a property, whose access may run code');
    Assert.Contains(Log, 'self-assignment not fixed: Self is not proved to be an array, a default property may run code');
    Assert.Contains(Log, 'self-assignment not fixed: NextId may run code');
    Assert.Contains(Log, 'self-assignment not fixed: RowCount stands inside a with statement');
    Assert.Contains(Log, 'self-assignment not fixed: Local is a unit variable, which a property of an ancestor may hide');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TLineDeleteTest.WithoutAnIndexOnlyLocalsAreProved;
begin
  var Work: string:= TDLWorkDir.New('v270linedel');
  try
    Prepare(Work, 'self-assignment~property');
    var Pas: string:= TPath.Combine(Work, 'Fixture.pas');
    var Log: string:= TDLEngine.Run(['lint', Pas, '--rule', 'self-assignment', '--fix', '--fix-rule', 'self-assignment', '--apply',
      '--no-backup', '--no-compile-gate'], Work).Both;
    var Written: string:= TFile.ReadAllText(Pas);
    for var Kept: string in ['RowCount', 'Own', 'FWidth', 'FShared', 'FRows', 'Total', 'Local', 'Self[0]', 'Cells[1]'] do
      Assert.Contains(Written, '  ' + Kept + ':= ' + Kept + ';', 'nothing proves ' + Kept + '; the engine said: ' + Log);
    for var Gone: string in ['Kind', 'pCode', 'List[0]'] do
      Assert.DoesNotContain(Written, '  ' + Gone + ':= ' + Gone + ';', Gone + ' is declared in the routine; the engine said: ' + Log);
    Assert.Contains(Log, 'self-assignment not fixed: FWidth is not proved to be a variable, a parameter or a field (no index)');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

{ Applies what a batch over the rule writes unasked. }
function ApplyBatch(const pWork, pRule: string; const pMore: TArray<string>): string;
begin
  var Db: string:= TPath.Combine(pWork, 'i.sqlite');
  TDLEngine.Run(['index', pWork, '--db', Db, '--library-db', 'none'], pWork);
  var Args: TArray<string>:= ['lint-all', '--db', Db, '--library-db', 'none', '--rule', pRule, '--fix', '--no-backup', '--no-compile-gate'];
  Result:= TDLEngine.Run(Args + pMore, pWork).Both;
end;

procedure TLineDeleteTest.BatchFixKeepsTheResult(const pCase: string);
begin
  var Work: string:= TDLWorkDir.New('v270edge');
  try
    Prepare(Work, pCase, EDGES);
    var Before: string:= OutputOf(Work, 'NONE');
    Assert.DoesNotContain(Before, 'BUILD FAILED', 'the fixture itself');
    var Rule: string:= pCase.Split(['~'])[0];
    var Asked: Boolean:= pCase.EndsWith('~asked');
    var More: TArray<string>:= ['--apply'];
    if Asked then More:= More + ['--enable', Rule, '--fix-rule', Rule];
    var Log: string:= ApplyBatch(Work, Rule, More);
    if Asked then Assert.Contains(Log, 'autofix: applied', 'a certain fix the rule writes on request only');
    Assert.AreEqual(Before, OutputOf(Work, 'NONE'), 'the program after the fix; the engine said: ' + Log);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TLineDeleteTest.ResultChangingFixWaitsForTheRequest;
const
  RULE = 'free-then-nil-to-freeandnil';
  SOURCE = 'unit Fixture;'#13#10'interface'#13#10'procedure Run;'#13#10'implementation'#13#10'uses System.SysUtils;'#13#10
    + 'var Box: TObject;'#13#10'procedure Run;'#13#10'begin'#13#10'  Box:= TObject.Create;'#13#10'  Box.Free;'#13#10'  Box:= nil;'#13#10
    + 'end;'#13#10'end.'#13#10;
begin
  var Work: string:= TDLWorkDir.New('v270edge');
  try
    var Pas: string:= TPath.Combine(Work, 'Fixture.pas');
    TFile.WriteAllText(Pas, SOURCE, TEncoding.ASCII);
    Assert.Contains(ApplyBatch(Work, RULE, ['--apply']), 'result-may-differ=1');
    Assert.AreEqual(SOURCE, TFile.ReadAllText(Pas), 'a batch writes nothing');
    Assert.Contains(ApplyBatch(Work, RULE, ['--diff']), '--fix-rule ' + RULE, 'the row names the command');
    var Log: string:= ApplyBatch(Work, RULE, ['--fix-rule', RULE, '--apply']);
    Assert.Contains(TFile.ReadAllText(Pas), 'FreeAndNil(Box);', 'asked for; the engine said: ' + Log);
    Assert.Contains(Log, '(possible fix: the result can change for some input)', 'and says that it is no certain fix');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TestDataProviderManager.RegisterProvider('DLTFixEdges', TFixEdgeProvider);
  TestDataProviderManager.RegisterProvider('DLTLineDelete', TLineDeleteProvider);
  TDUnitX.RegisterTestFixture(TLineDeleteTest);

end.
