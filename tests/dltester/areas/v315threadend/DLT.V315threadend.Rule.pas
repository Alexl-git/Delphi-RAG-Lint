unit DLT.V315threadend.Rule;

/// <summary>2.15 THREADEND315: thread-not-waited-for and the marks of `run-order end`, on the project tests\lint-project\threadends.</summary>
/// <remarks>A line marked // HIT must be reported by both; every other line must not. The unmarked routines are the counter-cases. uPumps,
/// uChannel and uSession are shortened copies of three places that were at fault in this engine. Category v315threadend.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines of the rule and of the report.</summary>
  [TestFixture]
  [Category('v315threadend')]
  TDLTV315ThreadEndRuleTest = class
  strict private
    FWork: string;
    FAll : string;
    function Run(const pMore: TArray<string>): string;
  public
    /// <summary>Copies and indexes the project once and runs lint-all with the rule named.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>lint-all reports each marked line of the unit and no other: handles closed or dropped, a wait with a time limit, threads that free
    /// themselves without a counter, anonymous threads, tasks without Wait; silent where somebody waits, also by a flag the thread sets last, counts,
    /// terminates or takes the thread over. uGathered: a thread added to an array with + is waited for when the array is. uOutside: a wait without a
    /// limit for a thread that waits for another program without one.</summary>
    /// <param name="pUnit">The unit.</param>
    [Test]
    [TestCase('handles', 'uHandles')]
    [TestCase('objects', 'uObjects')]
    [TestCase('tasks', 'uTasks')]
    [TestCase('pumps', 'uPumps')]
    [TestCase('channel', 'uChannel')]
    [TestCase('session', 'uSession')]
    [TestCase('flags', 'uFlags')]
    [TestCase('gathered', 'uGathered')]
    [TestCase('outside', 'uOutside')]
    procedure MarkedLinesOnly(const pUnit: string);
    /// <summary>A message says why nobody waits, what can happen and what to do.</summary>
    [Test] procedure MessagesSayWhatAndHow;
    /// <summary>One file without an index gives the same lines where the thread class is declared in it.</summary>
    [Test] procedure WithoutIndex;
    /// <summary>A class of the project says nothing about a class of that name from a library: the file does not use its unit. A base class that only
    /// the unit of its descendant uses is still found.</summary>
    [Test] procedure ClassOfAnUnusedUnit;
    /// <summary>The rule is off: a lint-all without --enable reports none.</summary>
    [Test] procedure OffByDefault;
    /// <summary>`run-order end` marks exactly the marked lines of all units of the program.</summary>
    [Test] procedure ReportMarksTheSameLines;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON, System.Generics.Collections, System.RegularExpressions,
  DLT.Engine, DLT.Paths, DLT.WorkDir;

const
  AREA = 'v315threadend';
  FIXTURE = 'tests\lint-project\threadends';
  RULE = 'thread-not-waited-for';
  UNITS: array[0..8] of string = ('uChannel', 'uFlags', 'uGathered', 'uHandles', 'uObjects', 'uOutside', 'uPumps', 'uSession', 'uTasks');
  MARK_HIT = '// HIT';

{ A sorted list, each entry once, as one text. }
function Joined(pLines: TList<string>): string;
begin
  pLines.Sort;
  Result:= string.Join(' ', pLines.ToArray);
end;

{ The findings in pUnit, or in every unit for '', as `unit:line`; pMessages gets their messages, one per line. }
function FindingLines(const pJson, pUnit: string; out pMessages: string): string;
begin
  var Messages: TArray<string>:= nil;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  var Lines: TList<string>:= TList<string>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson);
    for var F: TJSONValue in TJSONArray(Doc) do
    begin
      var Name: string:= TPath.GetFileNameWithoutExtension(F.GetValue<string>('file_path', ''));
      if (F.GetValue<string>('rule', '') <> RULE) or ((pUnit <> '') and not SameText(Name, pUnit)) then Continue;
      Messages:= Messages + [F.GetValue<string>('message', '')];
      var Line: string:= Format('%s:%.4d', [Name, F.GetValue<Integer>('start_line', 0)]);
      if not Lines.Contains(Line) then Lines.Add(Line);
    end;
    pMessages:= string.Join(sLineBreak, Messages);
    Result:= Joined(Lines);
  finally
    Lines.Free;
    Doc.Free;
  end;
end;

{ The marked lines of the units, in the form of FindingLines. }
function MarkedLines(const pUnits: TArray<string>): string;
begin
  var Lines: TList<string>:= TList<string>.Create;
  try
    for var Name: string in pUnits do
    begin
      var Before: Integer:= Lines.Count;
      var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + Name + '.pas'));
      for var I: Integer:= 0 to High(Text) do
        if Text[I].EndsWith(MARK_HIT) then Lines.Add(Format('%s:%.4d', [Name, I + 1]));
      Assert.IsTrue(Lines.Count > Before, Name + ' has marks');
    end;
    Result:= Joined(Lines);
  finally
    Lines.Free;
  end;
end;

function TDLTV315ThreadEndRuleTest.Run(const pMore: TArray<string>): string;
begin
  var Arguments: TArray<string>:= ['lint-all', '--quiet', '--db', TPath.Combine(FWork, 'm.sqlite'), '--json', '--library-db', 'none', '--config',
    TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')];
  Result:= TDLEngine.Run(Arguments + pMore, FWork).StdOut;
end;

procedure TDLTV315ThreadEndRuleTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'm.sqlite')], FWork);
  FAll:= Run(['--enable', RULE]);
end;

procedure TDLTV315ThreadEndRuleTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

// positive-control: thread-not-waited-for
procedure TDLTV315ThreadEndRuleTest.MarkedLinesOnly(const pUnit: string);
var
  Texts: string;
begin
  Assert.AreEqual(MarkedLines([pUnit]), FindingLines(FAll, pUnit, Texts));
end;

procedure TDLTV315ThreadEndRuleTest.MessagesSayWhatAndHow;
const
  PARTS: array[0..3] of string = ('access violation', 'WaitFor', 'time limit', 'Wait');
var
  Texts: string;
begin
  FindingLines(FAll, '', Texts);
  for var Part: string in PARTS do Assert.Contains(Texts, Part);
end;

procedure TDLTV315ThreadEndRuleTest.WithoutIndex;
const
  ALONE: array[0..6] of string = ('uFlags', 'uGathered', 'uHandles', 'uTasks', 'uOutside', 'uPumps', 'uSession');
var
  Texts: string;
begin
  for var Name: string in ALONE do
    Assert.AreEqual(MarkedLines([Name]), FindingLines(TDLEngine.Run(['lint', TPath.Combine(FWork, 'src\' + Name + '.pas'), '--rule', RULE, '--json', '--library-db',
      'none', '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut, Name, Texts), Name);
end;

// positive-control: uNear uses the class of the project itself, uFar one whose base class stands in a unit it does not use
procedure TDLTV315ThreadEndRuleTest.ClassOfAnUnusedUnit;
const
  THREAD_UNIT = 'unit %s;'#13#10'interface'#13#10'uses System.Classes%s;'#13#10'type'#13#10'  %s = class(%s)'#13#10'  protected'#13#10'    procedure Execute; override;'#13#10 +
    '%s  end;'#13#10'implementation'#13#10'%sprocedure %2:s.Execute;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  FREES_ITSELF: array[0..1] of string = ('  public'#13#10'    constructor Create;'#13#10,
    'constructor %s.Create;'#13#10'begin'#13#10'  inherited Create(False);'#13#10'  FreeOnTerminate:= True;'#13#10'end;'#13#10);
  USER_UNIT = 'unit %s;'#13#10'interface'#13#10'procedure Go;'#13#10'implementation'#13#10'uses %s;'#13#10'procedure Go;'#13#10'begin'#13#10'  %s.Create;'#13#10'end;'#13#10'end.'#13#10;
  START_LINE = 8;
var
  Texts: string;
begin
  var Home: string:= TPath.Combine(FWork, 'reach');
  var Own: string:= TPath.Combine(Home, 'own');
  var Shared: string:= TPath.Combine(Home, 'lib');
  TDirectory.CreateDirectory(Own);
  TDirectory.CreateDirectory(Shared);
  var LibraryDb: string:= TPath.Combine(Home, 'lib.sqlite');
  var Db: string:= TPath.Combine(Home, 'own.sqlite');
  TFile.WriteAllText(TPath.Combine(Shared, 'uLibPump.pas'), Format(THREAD_UNIT, ['uLibPump', '', 'TPump', 'TThread', '', '']), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Own, 'uStranger.pas'), Format(THREAD_UNIT, ['uStranger', '', 'TPump', 'TThread', FREES_ITSELF[0], Format(FREES_ITSELF[1],
    ['TPump'])]), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Own, 'uBase.pas'), Format(THREAD_UNIT, ['uBase', '', 'TBasePump', 'TThread', '', '']), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Own, 'uMid.pas'), Format(THREAD_UNIT, ['uMid', ', uBase', 'TMidPump', 'TBasePump', FREES_ITSELF[0], Format(FREES_ITSELF[1],
    ['TMidPump'])]), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Own, 'uLibUser.pas'), Format(USER_UNIT, ['uLibUser', 'uLibPump', 'TPump']), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Own, 'uNear.pas'), Format(USER_UNIT, ['uNear', 'uStranger', 'TPump']), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Own, 'uFar.pas'), Format(USER_UNIT, ['uFar', 'uMid', 'TMidPump']), TEncoding.ASCII);
  TDLEngine.Run(['index', Shared, '--db', LibraryDb], FWork);
  TDLEngine.Run(['index', Own, '--db', Db, '--library-db', LibraryDb], FWork);
  var Found: string:= TDLEngine.Run(['lint-all', '--quiet', '--db', Db, '--json', '--library-db', LibraryDb, '--config', TPath.Combine(FWork, 'empty.json'),
    '--rules-dir', TDLPaths.Repo('rules'), '--enable', RULE], FWork).StdOut;
  Assert.AreEqual(Format('uFar:%.4d uNear:%0:.4d', [START_LINE]), FindingLines(Found, '', Texts));
end;

// positive-control: MarkedLinesOnly sees the findings of the same project with the rule named
procedure TDLTV315ThreadEndRuleTest.OffByDefault;
var
  Texts: string;
begin
  Assert.AreEqual('', FindingLines(Run([]), '', Texts));
end;

procedure TDLTV315ThreadEndRuleTest.ReportMarksTheSameLines;
begin
  var R: TDLRunResult:= TDLEngine.Run(['run-order', 'end', '--project', TPath.Combine(FWork, 'src\ThreadEnds.dpr'), '--platform', 'win64'], FWork);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  var Lines: TList<string>:= TList<string>.Create;
  try
    for var M: TMatch in TRegEx.Matches(R.StdOut, '\[thread-not-waited-for\].*\\(\w+)\.pas\((\d+)\)') do
    begin
      var Line: string:= Format('%s:%.4d', [M.Groups[1].Value, StrToInt(M.Groups[2].Value)]);
      if not Lines.Contains(Line) then Lines.Add(Line);
    end;
    Assert.AreEqual(MarkedLines(TArray<string>.Create(UNITS[0], UNITS[1], UNITS[2], UNITS[3], UNITS[4], UNITS[5], UNITS[6], UNITS[7],
      UNITS[8])), Joined(Lines));
  finally
    Lines.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV315ThreadEndRuleTest);

end.