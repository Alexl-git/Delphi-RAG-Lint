unit DLT.V318right.Rules;

/// <summary>2.18 FALSE318: wrong findings of case-same-branches, try-except-swallowed and unused-global, on the project tests\lint-project\rightshare.</summary>
/// <remarks>A line marked // HIT rule must be reported by that rule, // HIT+1 speaks of the line below; no rule of the marks may report another line. The unmarked places are the
/// findings that were wrong, the marked ones the true findings beside them. Category v318right.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines of the repaired rules.</summary>
  [TestFixture]
  [Category('v318right')]
  TDLTV318RightRulesTest = class
  strict private
    FWork : string;
    FJson : string;
    FRules: TArray<string>;
    function Lint(const pArgs: TArray<string>): string;
  public
    /// <summary>Copies and indexes the project once and runs lint-all with every rule that a mark names.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>lint-all reports the marked lines of the unit and no other.</summary>
    /// <param name="pUnit">The unit: uCases has case statements, uHandlers except parts, uGlobals names of a unit with an object file, uGlobalsLost
    /// those of a unit whose object file is not there, uGlobalsMany five routines that nothing calls.</param>
    [Test]
    [TestCase('cases', 'uCases')]
    [TestCase('handlers', 'uHandlers')]
    [TestCase('globals', 'uGlobals')]
    [TestCase('lost object', 'uGlobalsLost')]
    [TestCase('many', 'uGlobalsMany')]
    procedure MarkedLinesOnly(const pUnit: string);
    /// <summary>lint of the one file agrees for the two rules that a file run evaluates.</summary>
    /// <param name="pUnit">The unit.</param>
    [Test]
    [TestCase('cases', 'uCases')]
    [TestCase('handlers', 'uHandlers')]
    procedure OneFileAgrees(const pUnit: string);
    /// <summary>The one finding of a table names the number of its members and some of them.</summary>
    /// <param name="pText">Part of the message.</param>
    [Test]
    [TestCase('constants', '5 constants of this unit (implementation section) are never named in it: svcOpen')]
    [TestCase('routines', '5 routines of this unit (implementation section) are never named in it: Halved')]
    [TestCase('types', '5 types of this unit (interface section) are never named in the project: TLostWord')]
    procedure TableIsOneFinding(const pText: string);
    /// <summary>fix --apply deletes a constant that nothing names and leaves a table alone: a person decides about it.</summary>
    [Test] procedure FixLeavesATable;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON, System.Generics.Collections, System.RegularExpressions, System.StrUtils,
  DLT.Engine, DLT.Paths, DLT.WorkDir;

const
  AREA = 'v318right';
  FIXTURE = 'tests\lint-project\rightshare';
  UNITS: array[0..4] of string = ('uCases', 'uHandlers', 'uGlobals', 'uGlobalsLost', 'uGlobalsMany');
{ The marks of one unit as `unit:line rule`, sorted. }
function MarksOf(const pUnit: string): TArray<string>;
begin
  Result:= nil;
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + pUnit + '.pas'));
  var Marker: TRegEx:= TRegEx.Create('// HIT(\+1)? ([\w\-, ]+)$');
  for var I: Integer:= 0 to High(Text) do
  begin
    var Mark: TMatch:= Marker.Match(Text[I]);
    if not Mark.Success then Continue;
    var Line: Integer:= I + (if Mark.Groups[1].Length > 0 then 2 else 1);
    for var Rule: string in Mark.Groups[2].Value.Split([',']) do Result:= Result + [Format('%s:%.4d %s', [pUnit, Line, Trim(Rule)])];
  end;
  TArray.Sort<string>(Result);
end;

{ The findings of pRules in a --json answer, in the form of MarksOf, each once, sorted. }
function FindingsIn(const pJson: string; const pRules: TArray<string>): TArray<string>;
begin
  Result:= nil;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson);
    for var Finding: TJSONValue in TJSONArray(Doc) do
    begin
      var Rule: string:= Finding.GetValue<string>('rule', '');
      if not MatchStr(Rule, pRules) then Continue;
      var Line: string:= Format('%s:%.4d %s', [TPath.GetFileNameWithoutExtension(Finding.GetValue<string>('file_path', '')),
        Finding.GetValue<Integer>('start_line', 0), Rule]);
      if not MatchStr(Line, Result) then Result:= Result + [Line];
    end;
  finally
    Doc.Free;
  end;
  TArray.Sort<string>(Result);
end;

function OfUnit(const pLines: TArray<string>; const pUnit: string): string;
begin
  Result:= '';
  for var Line: string in pLines do
    if Line.StartsWith(pUnit + ':') then Result:= Result + Line + sLineBreak;
end;

function TDLTV318RightRulesTest.Lint(const pArgs: TArray<string>): string;
begin
  Result:= TDLEngine.Run(pArgs + ['--db', TPath.Combine(FWork, 'm.sqlite'), '--json', '--library-db', 'none', '--config', TPath.Combine(FWork, 'empty.json'),
    '--rules-dir', TDLPaths.Repo('rules'), '--enable', string.Join(',', FRules)], FWork).StdOut;
end;

procedure TDLTV318RightRulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  { the marks of unused-global stand in both parts of the units }
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{"params":{"unused-global":{"sections":"all"}}}', TEncoding.ASCII);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'm.sqlite')], FWork);
  FRules:= nil;
  for var Name: string in UNITS do
    for var Mark: string in MarksOf(Name) do
      if not MatchStr(Mark.Split([' '])[1], FRules) then FRules:= FRules + [Mark.Split([' '])[1]];
  FJson:= Lint(['lint-all', '--quiet']);
end;

procedure TDLTV318RightRulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

// positive-control: every unit has marked lines, true findings of the same rules
procedure TDLTV318RightRulesTest.MarkedLinesOnly(const pUnit: string);
begin
  var Marks: string:= OfUnit(MarksOf(pUnit), pUnit);
  Assert.AreNotEqual('', Marks, 'the unit has marks');
  Assert.AreEqual(Marks, OfUnit(FindingsIn(FJson, FRules), pUnit));
end;

procedure TDLTV318RightRulesTest.OneFileAgrees(const pUnit: string);
begin
  Assert.AreEqual(OfUnit(MarksOf(pUnit), pUnit), OfUnit(FindingsIn(Lint(['lint', TPath.Combine(FWork, 'src\' + pUnit + '.pas')]), FRules), pUnit));
end;

procedure TDLTV318RightRulesTest.TableIsOneFinding(const pText: string);
begin
  Assert.Contains(FJson, pText);
end;

// positive-control: LostLimit is deleted
procedure TDLTV318RightRulesTest.FixLeavesATable;
begin
  var Folder: string:= TPath.Combine(FWork, 'fix');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), Folder);
  { fix does not touch a line with a comment }
  var Mark: TRegEx:= TRegEx.Create(' *// HIT[^\r\n]*');
  for var Name: string in ['uGlobals', 'uGlobalsLost'] do
  begin
    var Path: string:= TPath.Combine(Folder, Name + '.pas');
    TFile.WriteAllText(Path, Mark.Replace(TFile.ReadAllText(Path), ''), TEncoding.ASCII);
  end;
  var Db: string:= TPath.Combine(FWork, 'fix.sqlite');
  TDLEngine.Run(['index', Folder, '--db', Db], FWork);
  TDLEngine.Run(['lint-all', '--quiet', '--db', Db, '--library-db', 'none', '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir',
    TDLPaths.Repo('rules'), '--rule', 'unused-global', '--fix', '--apply', '--no-compile-gate'], FWork);
  Assert.DoesNotContain(TFile.ReadAllText(TPath.Combine(Folder, 'uGlobalsLost.pas')), 'LostLimit');
  Assert.Contains(TFile.ReadAllText(TPath.Combine(Folder, 'uGlobals.pas')), 'svcOpen');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV318RightRulesTest);

end.
