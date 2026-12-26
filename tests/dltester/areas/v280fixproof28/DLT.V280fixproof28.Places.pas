unit DLT.V280fixproof28.Places;

/// <summary>The places at which a fix of the possible tier is proved to change nothing (2.8 FIXPROOF28).</summary>
/// <remarks>One unit per rule in tests\autofix\v280-edge. It is compiled and run, fixed by a plain `lint-all --fix --apply` (no
/// --fix-rule), compiled and run again. The routines (or units) named Fix.. must be rewritten, the ones named Keep.. must keep every
/// byte; FixLib.. needs the platform library and counts as Keep.. here. The compiler checks pass as skipped without rsvars.bat.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One test per edge unit, and the two notes on stderr.</summary>
  [TestFixture]
  [Category('v280fixproof28')]
  TFixPlacesTest = class
  public
    /// <summary>The proved places are fixed, the others are untouched, and the program prints the same.</summary>
    /// <param name="pCase">Base name of the unit: the rule id, with `~shape` behind it when a rule has several.</param>
    [Test]
    [TestCaseProvider('DLTFixPlaces')]
    procedure OnlyProvedPlacesAreFixed(const pCase: string);
    /// <summary>A place that is not proved is named on stderr with its line and the reason.</summary>
    [Test]
    procedure ReasonIsTold;
    /// <summary>`--rule X --enable X --fix` for a rule that is certain nowhere says what is held back and how to write it.</summary>
    [Test]
    procedure RuleThatIsNeverCertainSaysSo;
    /// <summary>identifier-case-mismatch respells every use of a name in one run, also two on one line.</summary>
    [Test]
    procedure EveryUseIsRespelledInOneRun;
    /// <summary>A class helper with a Free in a unit only the library index has, and a used unit in no index, both hold back
    /// redundant-assigned-free; a helper without a Free does not.</summary>
    [Test]
    procedure HelperOfALibraryUnitCounts;
    /// <summary>A fixer that leaves a place alone says why, with the line.</summary>
    [Test]
    procedure DeclinedFixSaysWhy;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Rtti,
  System.RegularExpressions,
  System.Generics.Collections,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.DApt,
  FireDAC.Phys.SQLite,
  DUnitX.Types,
  DUnitX.InternalDataProvider,
  DUnitX.TestDataProvider,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.Fix.Common;

const
  { the unit of such a case is told to be free of effects throughout, which it is not }
  WRONG_FACT = '~wrongfact';
  EDGES = 'tests\autofix\v280-edge\';
  RUN_TIMEOUT_MS = 60000;
  MAIN_DPR = 'program Main;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses'#13#10'  Fixture in ''Fixture.pas'';'#13#10'begin'#13#10'  Run;'#13#10'end.'#13#10;
  ROUTINE = '(?ms)^(?:procedure|function|constructor|destructor) (?:T\w+\.)?((?:Fix|Keep)\w+).*?^end;';

type
  /// <summary>Supplies the edge units, one case per file.</summary>
  TFixPlacesProvider = class(TTestDataProvider)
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

constructor TFixPlacesProvider.Create;  // dl:ok missing-inherited-ctor@3eef -- REVIEWED 2026-12-25 FIXPROOF28: TTestDataProvider.Create is abstract
begin
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(EDGES), '*.pas') do FNames:= FNames + [TPath.GetFileNameWithoutExtension(F)];
end;

function TFixPlacesProvider.GetCaseCount(const pMethodName: string): Integer;
begin
  Result:= Length(FNames);
end;

function TFixPlacesProvider.GetCaseName(const pMethodName: string; const pCaseNumber: Integer): string;
begin
  Result:= FNames[pCaseNumber];
end;

function TFixPlacesProvider.GetCaseParams(const pMethodName: string; const pCaseNumber: Integer): TValueArray;
begin
  Result:= [TValue.From<string>(FNames[pCaseNumber])];
end;

{ the edge unit as Fixture.pas beside a program that runs it, and the units of its own folder }
procedure Prepare(const pWork, pCase: string);
begin
  var Own: string:= TDLPaths.Repo(EDGES + pCase + '.units');
  if TDirectory.Exists(Own) then
    for var F: string in TDirectory.GetFiles(Own, '*.pas') do TFile.Copy(F, TPath.Combine(pWork, TPath.GetFileName(F)));
  TFile.Copy(TDLPaths.Repo(EDGES + pCase + '.pas'), TPath.Combine(pWork, 'Fixture.pas'));
  TFile.WriteAllText(TPath.Combine(pWork, 'Main.dpr'), MAIN_DPR, TEncoding.ASCII);
end;

{ builds and runs Main.dpr: its output, or the compiler errors after 'BUILD FAILED' }
function OutputOf(const pWork: string): string;
begin
  var Exe: string:= TPath.Combine(pWork, 'Main.exe');
  if TFile.Exists(Exe) then TFile.Delete(Exe);
  var Detail: string;
  if not TFix.Compiles(pWork, 'Main.dpr', '-B -Q', Detail) then Exit('BUILD FAILED ' + Detail);
  if not TFile.Exists(Exe) then Exit('');   { no compiler here }
  Result:= TDLProcess.Run(Exe, [], pWork, RUN_TIMEOUT_MS).StdOut;
end;

{ writes the purity fact "no effect" for every routine of the index pDb }
procedure CallAllEffectFree(const pDb: string);
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    C.ExecSQL('UPDATE symbol_facts SET effect_free = 1, effect_summary = '''', effect_witness = NULL');
  finally
    C.Free;
  end;
end;

{ indexes pWork and runs a plain batch fix of the one rule: no --fix-rule }
function ApplyFix(const pWork, pRule: string; pWrongFact: Boolean = False): string;
begin
  var Db: string:= TPath.Combine(pWork, 'i.sqlite');
  TDLEngine.Run(['index', pWork, '--db', Db, '--library-db', 'none'], pWork);
  if pWrongFact then CallAllEffectFree(Db);
  Result:= TDLEngine.Run(['lint-all', '--db', Db, '--library-db', 'none', '--rule', pRule, '--enable', pRule, '--fix', '--apply', '--no-backup',
    '--no-compile-gate'], pWork).Both;
end;

{ the named parts of pWork: each routine of Fixture.pas and each unit called Fix.. or Keep.. }
procedure ReadParts(const pWork: string; pParts: TDictionary<string, string>);
begin
  var Text: string:= TFile.ReadAllText(TPath.Combine(pWork, 'Fixture.pas'));
  Text:= Text.Substring(Text.IndexOf('implementation'));
  for var M: TMatch in TRegEx.Matches(Text, ROUTINE) do pParts.AddOrSetValue(M.Groups[1].Value, M.Value);
  for var F: string in TDirectory.GetFiles(pWork, '*.pas') do
  begin
    var Name: string:= TPath.GetFileNameWithoutExtension(F);
    if (Name.StartsWith('Fix') or Name.StartsWith('Keep')) and (Name <> 'Fixture') then pParts.AddOrSetValue(Name, TFile.ReadAllText(F));
  end;
end;

procedure TFixPlacesTest.OnlyProvedPlacesAreFixed(const pCase: string);
begin
  var Work: string:= TDLWorkDir.New('v280fixproof');
  var Old: TDictionary<string, string>:= TDictionary<string, string>.Create;
  var New: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    Prepare(Work, pCase);
    var Before: string:= OutputOf(Work);
    Assert.DoesNotContain(Before, 'BUILD FAILED', 'the fixture itself');
    ReadParts(Work, Old);
    Assert.IsTrue(Old.Count > 0, 'control: the unit has named routines');
    var Log: string:= ApplyFix(Work, pCase.Split(['~'])[0], pCase.EndsWith(WRONG_FACT));
    { control: the rule did report the calls }
    { the two routines that call Insert or Add of a list have no finding: the rule reads the call itself and does not need the planted fact }
    if pCase.EndsWith(WRONG_FACT) then Assert.Contains(Log, 'fix: 1 certain (applied), 9 possible');
    ReadParts(Work, New);
    var Wrong: string:= '';
    for var One: TPair<string, string> in Old do
    begin
      var Now: string:= '';
      New.TryGetValue(One.Key, Now);
      var Wanted: Boolean:= One.Key.StartsWith('Fix') and not One.Key.StartsWith('FixLib');
      if (Now <> One.Value) <> Wanted then Wrong:= Wrong + ' ' + One.Key + (if Wanted then ' (not fixed)' else ' (changed)');
    end;
    Assert.AreEqual('', Wrong, 'the engine said: ' + Log);
    Assert.AreEqual(Before, OutputOf(Work), 'the program after the fix');
  finally
    New.Free;
    Old.Free;
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TFixPlacesTest.ReasonIsTold;
begin
  var Work: string:= TDLWorkDir.New('v280fixproof');
  try
    Prepare(Work, 'criticalsection-not-released');
    var Log: string:= ApplyFix(Work, 'criticalsection-not-released');
    Assert.Contains(Log, 'criticalsection-not-released: possible, not written: `10 div AValue` may raise');
    Assert.Contains(Log, 'criticalsection-not-released: possible, not written: Count is a property, whose access may run code');
    Assert.DoesNotContain(Log, 'Fixture.pas:49 criticalsection-not-released: possible', 'the proved place has no such line');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TFixPlacesTest.RuleThatIsNeverCertainSaysSo;
const
  UNIT_TEXT = 'unit Fixture;'#13#10'interface'#13#10'procedure P;'#13#10'implementation'#13#10'uses Winapi.Windows;'#13#10 +
    'procedure P;'#13#10'begin'#13#10'  OutputDebugString(''x'');'#13#10'end;'#13#10'end.'#13#10;
begin
  var Work: string:= TDLWorkDir.New('v280fixproof');
  try
    TFile.WriteAllText(TPath.Combine(Work, 'Fixture.pas'), UNIT_TEXT, TEncoding.ASCII);
    var Log: string:= ApplyFix(Work, 'outputdebugstring');
    Assert.Contains(Log, 'outputdebugstring: 1 possible fix(es) not written: the debugger does not get the text afterwards. ' +
      '--fix-rule outputdebugstring writes them.');
    Assert.Contains(Log, 'autofix: no fixable findings (of 1 finding(s)); 1 possible fix(es) are written only with --fix-rule <id>');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TFixPlacesTest.EveryUseIsRespelledInOneRun;
const
  UNIT_TEXT = 'unit Fixture;'#13#10'interface'#13#10'procedure P;'#13#10'implementation'#13#10'var'#13#10'  Total: Integer;'#13#10 +
    'procedure P;'#13#10'var'#13#10'  Alpha: Integer;'#13#10'begin'#13#10'  Alpha:= 1;'#13#10'  alpha:= alpha + alpha;'#13#10 +
    '  total:= total + alpha;'#13#10'end;'#13#10'end.'#13#10;
begin
  var Work: string:= TDLWorkDir.New('v280fixproof');
  try
    TFile.WriteAllText(TPath.Combine(Work, 'Fixture.pas'), UNIT_TEXT, TEncoding.ASCII);
    var Log: string:= ApplyFix(Work, 'identifier-case-mismatch');
    var Now: string:= TFile.ReadAllText(TPath.Combine(Work, 'Fixture.pas'));
    Assert.Contains(Now, 'Alpha:= Alpha + Alpha;', False, 'a local; the engine said: ' + Log);
    Assert.Contains(Now, 'Total:= Total + Alpha;', False, 'a unit variable; the engine said: ' + Log);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TFixPlacesTest.HelperOfALibraryUnitCounts;
const
  HELPER = 'unit HelpLib;'#13#10'interface'#13#10'type'#13#10'  TAny = class helper for TObject'#13#10'    procedure %s;'#13#10'  end;'#13#10 +
    'implementation'#13#10'procedure TAny.%0:s;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  UNIT_TEXT = 'unit Fixture;'#13#10'interface'#13#10'uses HelpLib;'#13#10'type'#13#10'  TThing = class'#13#10'  end;'#13#10'procedure P(A: TThing);'#13#10 +
    'implementation'#13#10'procedure P(A: TThing);'#13#10'begin'#13#10'  if Assigned(A) then A.Free;'#13#10'end;'#13#10'end.'#13#10;
  RULE = 'redundant-assigned-free';
  WHY = 'redundant-assigned-free: possible, not written: the class or a class helper may have a Free of its own';

  { fixes Fixture.pas with the library ALib ('none': without one): what the engine said and whether the unit changed }
  function FixWith(const AWork, ALib: string; out AChanged: Boolean): string;
  begin
    var Project: string:= TPath.Combine(AWork, 'prj');
    var Source: string:= TPath.Combine(Project, 'Fixture.pas');
    var Db: string:= TPath.Combine(AWork, 'i.sqlite');
    TFile.WriteAllText(Source, UNIT_TEXT, TEncoding.ASCII);
    if TFile.Exists(Db) then TFile.Delete(Db);
    TDLEngine.Run(['index', Project, '--db', Db, '--library-db', ALib], AWork);
    Result:= TDLEngine.Run(['lint-all', '--db', Db, '--library-db', ALib, '--rule', RULE, '--fix', '--apply', '--no-backup', '--no-compile-gate'], AWork).Both;
    AChanged:= TFile.ReadAllText(Source) <> UNIT_TEXT;
  end;

  function LibraryWith(const AWork, AMethod: string): string;
  begin
    var Folder: string:= TPath.Combine(AWork, 'lib' + AMethod);
    TDirectory.CreateDirectory(Folder);
    TFile.WriteAllText(TPath.Combine(Folder, 'HelpLib.pas'), Format(HELPER, [AMethod]), TEncoding.ASCII);
    Result:= TPath.Combine(AWork, 'lib' + AMethod + '.sqlite');
    TDLEngine.Run(['index', Folder, '--db', Result, '--library-db', 'none'], AWork);
  end;

begin
  var Work: string:= TDLWorkDir.New('v280fixproof');
  try
    TDirectory.CreateDirectory(TPath.Combine(Work, 'prj'));
    var Changed: Boolean;
    var Log: string:= FixWith(Work, 'none', Changed);
    Assert.IsFalse(Changed, 'a used unit no index has: ' + Log);
    Assert.Contains(Log, 'redundant-assigned-free: possible, not written: a used unit may declare an Assigned of its own');
    Log:= FixWith(Work, LibraryWith(Work, 'Free'), Changed);
    Assert.IsFalse(Changed, 'the helper of the library: ' + Log);
    Assert.Contains(Log, WHY);
    Log:= FixWith(Work, LibraryWith(Work, 'Show'), Changed);
    Assert.IsTrue(Changed, 'control, a helper without a Free: ' + Log);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TFixPlacesTest.DeclinedFixSaysWhy;
const
  LOOP = 'unit Fixture;'#13#10'interface'#13#10'implementation'#13#10'function Sum(const A: array of Integer): Integer;'#13#10'var'#13#10 +
    '  I, %s: Integer;'#13#10'begin'#13#10'  Result:= 0;'#13#10'  for I:= 0 to High(A) do'#13#10'    %1:s;'#13#10'end;'#13#10'end.'#13#10;
  CLAUSE = 'unit Fixture;'#13#10'interface'#13#10'uses UnitA, UnitB;'#13#10'procedure P;'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10 +
    '  A;'#13#10'  B;'#13#10'end;'#13#10'end.'#13#10;
  USED = 'unit Unit%s;'#13#10'interface'#13#10'procedure %0:s;'#13#10'implementation'#13#10'procedure %0:s;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;

  procedure Says(const ARule, AText, AReason: string);
  begin
    var Work: string:= TDLWorkDir.New('v280fixproof');
    try
      TFile.WriteAllText(TPath.Combine(Work, 'Fixture.pas'), AText, TEncoding.ASCII);
      for var One: string in ['A', 'B'] do TFile.WriteAllText(TPath.Combine(Work, 'Unit' + One + '.pas'), Format(USED, [One]), TEncoding.ASCII);
      Assert.Contains(ApplyFix(Work, ARule), 'Fixture.pas:' + AReason);
    finally
      TDLWorkDir.Drop(Work);
    end;
  end;

begin
  Says('index-loop-to-for-in', Format(LOOP, ['J', 'begin for J:= 0 to 1 do Result:= Result + A[I]; end']), '9 index-loop-to-for-in not fixed: another for loop stands inside');
  Says('index-loop-to-for-in', Format(LOOP, ['LItem', 'LItem:= A[I]']), '9 index-loop-to-for-in not fixed: the routine already uses the name LItem');
  Says('uses-movable-to-implementation', CLAUSE, '3 uses-movable-to-implementation not fixed: another unit of the same line is moved in this run; run --fix again');
end;
initialization
  TestDataProviderManager.RegisterProvider('DLTFixPlaces', TFixPlacesProvider);
  TDUnitX.RegisterTestFixture(TFixPlacesTest);

end.