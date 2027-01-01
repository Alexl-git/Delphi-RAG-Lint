unit DLT.V316fewer.Rules;

/// <summary>2.16 FP316: wrong findings of several rules, on the project tests\lint-project\fewerwrong.</summary>
/// <remarks>A line marked // HIT rule must be reported by that rule; no rule of the marks may report another line. The unmarked lines are the
/// findings that were wrong, the marked ones the true findings beside them. Category v316fewer.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines of the repaired rules.</summary>
  [TestFixture]
  [Category('v316fewer')]
  TDLTV316FewerRulesTest = class
  strict private
    FWork : string;
    FFound: TArray<string>;
    FRules: TArray<string>;
    function LintAll(const pEnable: TArray<string>): string;
  public
    /// <summary>Copies and indexes the project once and runs lint-all with every rule that a mark names.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>lint-all reports the marked lines of the unit and no other.</summary>
    /// <param name="pUnit">The unit: uDict and uDictOnly have equally named fields of several classes, uCounter names that only an include file or a
    /// left-out branch uses, uRaise exceptions raised through RaiseOuterException, uKeep
    /// objects handed to a const interface parameter, uHead a file of defines that is not found, uClosure file checks and deletions in anonymous
    /// methods, uRows resources in a row (2.17).</param>
    [Test]
    [TestCase('fields', 'uDict')]
    [TestCase('inherited', 'uDictOnly')]
    [TestCase('unseen', 'uCounter')]
    [TestCase('outer', 'uRaise')]
    [TestCase('table', 'uTable')]
    [TestCase('kept', 'uKeep')]
    [TestCase('head', 'uHead')]
    [TestCase('closure', 'uClosure')]
    [TestCase('rows', 'uRows')]
    procedure MarkedLinesOnly(const pUnit: string);
    /// <summary>lint of the one file with the index agrees for the rules that a file run evaluates.</summary>
    [Test] procedure OneFileAgrees;
    /// <summary>An include file that is not found can use anything: no claim about the routine that takes it in.</summary>
    [Test] procedure MissingIncludeFile;
    /// <summary>TryGetValue of a library class gives the variable a new object, also when a unit of the library that the file does not use has a
    /// TryGetValue that sets nothing (2.17). A file that uses that unit is reported.</summary>
    [Test] procedure RefilledByALibraryMethod;
    /// <summary>used-unit-not-resolvable knows the units that designide.dcp of the installed Delphi holds: they have no source and no .dcu (2.17).</summary>
    [Test] procedure UnitOfTheDesignPackage;
    /// <summary>unit-missing-from-uses knows the values of an enumeration inside a class of a used unit, and a with statement of the initialization part (2.17).</summary>
    [Test] procedure NamesInScope;
    /// <summary>A review mark of query-in-loop is called unused only by a run that has the index: a file run without one cannot see the query
    /// behind a call. A mark of a rule that needs no index is judged in every run.</summary>
    /// <param name="pWithIndex">True: lint gets the index.</param>
    /// <param name="pUnused">The lines whose mark is unused, with spaces between.</param>
    [Test]
    [TestCase('index', 'True,22 23')]
    [TestCase('no index', 'False,23')]
    procedure MarkOfAQueryInALoop(pWithIndex: Boolean; const pUnused: string);
    /// <summary>The same for the other rules of one file that ask the index: without one only the mark of a rule that needs none is unused.</summary>
    [Test] procedure MarksOfRulesThatAskTheIndex;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.IOUtils, System.JSON, System.Generics.Collections, System.RegularExpressions, System.StrUtils,
  DLT.Engine, DLT.Paths, DLT.WorkDir;

const
  AREA = 'v316fewer';
  FIXTURE = 'tests\lint-project\fewerwrong';
  UNITS: array[0..8] of string = ('uDict', 'uDictOnly', 'uCounter', 'uRaise', 'uTable', 'uKeep', 'uHead', 'uClosure', 'uRows');
  { a file run leaves these to lint-all }
  LINT_ALL_ONLY: array[0..1] of string = ('unused-global', 'unused-public-symbol');

{ The marks of one unit as `unit:line rule`, sorted. }
function MarksOf(const pUnit: string): TArray<string>;
begin
  Result:= nil;
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + pUnit + '.pas'));
  var Marker: TRegEx:= TRegEx.Create('// HIT ([\w\-, ]+)$');
  for var I: Integer:= 0 to High(Text) do
  begin
    var Mark: TMatch:= Marker.Match(Text[I]);
    if not Mark.Success then Continue;
    for var Rule: string in Mark.Groups[1].Value.Split([',']) do Result:= Result + [Format('%s:%.4d %s', [pUnit, I + 1, Trim(Rule)])];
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

function TDLTV316FewerRulesTest.LintAll(const pEnable: TArray<string>): string;
begin
  Result:= TDLEngine.Run(['lint-all', '--quiet', '--db', TPath.Combine(FWork, 'm.sqlite'), '--json', '--library-db', 'none', '--config',
    TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules'), '--enable', string.Join(',', pEnable)], FWork).StdOut;
end;

procedure TDLTV316FewerRulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  { some marked names stand in the interface part (2.18) }
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{"params":{"unused-global":{"sections":"all"}}}', TEncoding.ASCII);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'm.sqlite')], FWork);
  FRules:= nil;
  for var Name: string in UNITS do
    for var Mark: string in MarksOf(Name) do
      if not MatchStr(Mark.Split([' '])[1], FRules) then FRules:= FRules + [Mark.Split([' '])[1]];
  FFound:= FindingsIn(LintAll(FRules), FRules);
end;

procedure TDLTV316FewerRulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

// positive-control: every unit has marked lines, true findings of the same rules
procedure TDLTV316FewerRulesTest.MarkedLinesOnly(const pUnit: string);
begin
  var Marks: string:= OfUnit(MarksOf(pUnit), pUnit);
  Assert.AreNotEqual('', Marks, 'the unit has marks');
  Assert.AreEqual(Marks, OfUnit(FFound, pUnit));
end;

procedure TDLTV316FewerRulesTest.OneFileAgrees;
begin
  var Rules: TArray<string>:= nil;
  for var Rule: string in FRules do
    if not MatchStr(Rule, LINT_ALL_ONLY) then Rules:= Rules + [Rule];
  for var Name: string in ['uCounter', 'uDictOnly'] do
  begin
    var Expected: string:= '';
    for var Mark: string in MarksOf(Name) do
      if MatchStr(Mark.Split([' '])[1], Rules) then Expected:= Expected + Mark + sLineBreak;
    var Json: string:= TDLEngine.Run(['lint', TPath.Combine(FWork, 'src\' + Name + '.pas'), '--db', TPath.Combine(FWork, 'm.sqlite'), '--json', '--library-db', 'none',
      '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules'), '--enable', string.Join(',', Rules)], FWork).StdOut;
    Assert.AreEqual(Expected, OfUnit(FindingsIn(Json, Rules), Name), Name);
  end;
end;

// positive-control: Second has no include file and is reported
procedure TDLTV316FewerRulesTest.MissingIncludeFile;
const
  SOURCE = 'unit uGone;'#13#10'interface'#13#10'procedure First(pA: Integer);'#13#10'procedure Second(pB: Integer);'#13#10'implementation'#13#10 +
    'procedure First(pA: Integer);'#13#10'begin'#13#10'  {$I nowhere.inc}'#13#10'end;'#13#10'procedure Second(pB: Integer);'#13#10'begin'#13#10'  Writeln(1);'#13#10'end;'#13#10'end.'#13#10;
  RULE = 'unused-parameter';
  LINE_OF_SECOND = 10;
begin
  var Path: string:= TPath.Combine(FWork, 'uGone.pas');
  TFile.WriteAllText(Path, SOURCE, TEncoding.ASCII);
  var Json: string:= TDLEngine.Run(['lint', Path, '--json', '--library-db', 'none', '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir',
    TDLPaths.Repo('rules'), '--rule', RULE], FWork).StdOut;
  Assert.AreEqual(Format('uGone:%.4d %s', [LINE_OF_SECOND, RULE]), string.Join(' ', FindingsIn(Json, [RULE])));
end;

// positive-control: uOddUser uses the library unit whose TryGetValue sets nothing and is reported
procedure TDLTV316FewerRulesTest.RefilledByALibraryMethod;
const
  RULE = 'double-free';
  MAP_UNIT = 'unit %s;'#13#10'interface'#13#10'type'#13#10'  %s = class'#13#10'    function TryGetValue(const pKey: string; %s: Pointer): Boolean;'#13#10'  end;'#13#10 +
    'implementation'#13#10'function %1:s.TryGetValue(const pKey: string; %2:s: Pointer): Boolean;'#13#10'begin'#13#10'  Result:= False;'#13#10'end;'#13#10'end.'#13#10;
  USER_UNIT = 'unit %s;'#13#10'interface'#13#10'uses %s;'#13#10'procedure Go(pMap: %s);'#13#10'implementation'#13#10'procedure Go(pMap: %2:s);'#13#10'var'#13#10 +
    '  Item: TObject;'#13#10'begin'#13#10'  Item:= TObject.Create;'#13#10'  Item.Free;'#13#10'  if pMap.TryGetValue(''a'', Item) then Item.Free;'#13#10'end;'#13#10'end.'#13#10;
  LINE_OF_SECOND_FREE = 12;
begin
  var Home: string:= TPath.Combine(FWork, 'refill');
  var Own: string:= TPath.Combine(Home, 'own');
  var Shared: string:= TPath.Combine(Home, 'lib');
  TDirectory.CreateDirectory(Own);
  TDirectory.CreateDirectory(Shared);
  var LibraryDb: string:= TPath.Combine(Home, 'lib.sqlite');
  var Db: string:= TPath.Combine(Home, 'own.sqlite');
  TFile.WriteAllText(TPath.Combine(Shared, 'uMaps.pas'), Format(MAP_UNIT, ['uMaps', 'TMap', 'var pValue']), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Shared, 'uOdd.pas'), Format(MAP_UNIT, ['uOdd', 'TOdd', 'pValue']), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Own, 'uMapUser.pas'), Format(USER_UNIT, ['uMapUser', 'uMaps', 'TMap']), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Own, 'uOddUser.pas'), Format(USER_UNIT, ['uOddUser', 'uOdd', 'TOdd']), TEncoding.ASCII);
  TDLEngine.Run(['index', Shared, '--db', LibraryDb], FWork);
  TDLEngine.Run(['index', Own, '--db', Db, '--library-db', LibraryDb], FWork);
  var Json: string:= TDLEngine.Run(['lint-all', '--quiet', '--db', Db, '--json', '--library-db', LibraryDb, '--config', TPath.Combine(FWork, 'empty.json'),
    '--rules-dir', TDLPaths.Repo('rules'), '--rule', RULE], FWork).StdOut;
  Assert.AreEqual(Format('uOddUser:%.4d %s', [LINE_OF_SECOND_FREE, RULE]), string.Join(' ', FindingsIn(Json, [RULE])));
end;

// positive-control: DockFormer is no unit of the package and is reported
procedure TDLTV316FewerRulesTest.UnitOfTheDesignPackage;
const
  RULE = 'used-unit-not-resolvable';
  ENV_REGISTRY = 'DRAGLINT_TEST_BDS_REGISTRY';
  EXPERT = 'unit uExpert;'#13#10'interface'#13#10'uses'#13#10'  DockForm,'#13#10'  DockFormer;'#13#10'implementation'#13#10'end.'#13#10;
  STUDIO = '{"37.0":{"RootDir":"%0:s","Library":{"Win64":{"Search Path":"%0:s","Browsing Path":""}},"Environment Variables":{}}}';
  LINE_OF_UNKNOWN = 5;
begin
  var Home: string:= TPath.Combine(FWork, 'design');
  TDirectory.CreateDirectory(TPath.Combine(Home, 'own'));
  TDirectory.CreateDirectory(TPath.Combine(Home, 'lib\lib\Win64\release'));
  var LibraryDb: string:= TPath.Combine(Home, 'library-Win64-D13.sqlite');
  var Db: string:= TPath.Combine(Home, 'own.sqlite');
  TFile.WriteAllText(TPath.Combine(Home, 'own\uExpert.pas'), EXPERT, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Home, 'lib\uAny.pas'), 'unit uAny;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Home, 'lib\lib\Win64\release\designide.dcp'), 'PKX0'#0#0'BaseDock'#0#0#4#0'DockForm'#0#0#2, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Home, 'studio.json'), Format(STUDIO, [TPath.Combine(Home, 'lib').Replace('\', '\\')]), TEncoding.ASCII);
  TDLEngine.Run(['index', TPath.Combine(Home, 'lib'), '--db', LibraryDb], FWork);
  TDLEngine.Run(['index', TPath.Combine(Home, 'own'), '--db', Db, '--library-db', LibraryDb], FWork);
  SetEnvironmentVariable(ENV_REGISTRY, PChar(TPath.Combine(Home, 'studio.json')));
  try
    var Json: string:= TDLEngine.Run(['lint-all', '--quiet', '--db', Db, '--json', '--library-db', LibraryDb, '--config', TPath.Combine(FWork, 'empty.json'),
      '--rules-dir', TDLPaths.Repo('rules'), '--rule', RULE], FWork).StdOut;
    Assert.AreEqual(Format('uExpert:%.4d %s', [LINE_OF_UNKNOWN, RULE]), string.Join(' ', FindingsIn(Json, [RULE])));
  finally
    SetEnvironmentVariable(ENV_REGISTRY, nil);
  end;
end;

// positive-control: a scoped value, a value of a class of no used unit and a call behind the with statement are reported
procedure TDLTV316FewerRulesTest.NamesInScope;
const
  RULE = 'unit-missing-from-uses';
  UNITS: array[0..3] of string = (
    'lib\System.pas|unit System;~interface~type~  TObject = class~    procedure Free;~  end;~implementation~procedure TObject.Free;~begin~end;~end.~',
    'own\uWidget.pas|unit uWidget;~interface~type~  TWidget = class~  public type~    TLook = (lkPlain, lkRound);~  {$SCOPEDENUMS ON}~    TSize = (szTall);~' +
      '  {$SCOPEDENUMS OFF}~  public~    Look: TLook;~    Size: TSize;~  end;~implementation~end.~',
    'own\uOther.pas|unit uOther;~interface~type~  TOther = (lkPlain, szTall, otMine);~procedure Free;~implementation~procedure Free;~begin~end;~end.~',
    'own\uUser.pas|unit uUser;~interface~uses~  uWidget;~procedure Dress(pWidget: TWidget);~implementation~procedure Dress(pWidget: TWidget);~begin~' +
      '  pWidget.Look:= lkPlain;~  pWidget.Size:= szTall;~  if otMine = otMine then pWidget.Free;~end;~var~  Shared: TWidget;~initialization~  with Shared do~' +
      '    Free;~finalization~  Free;~end.~');
begin
  var Home: string:= TPath.Combine(FWork, 'scope');
  for var Text: string in UNITS do
  begin
    var Parts: TArray<string>:= Text.Split(['|']);
    TDirectory.CreateDirectory(ExtractFileDir(TPath.Combine(Home, Parts[0])));
    TFile.WriteAllText(TPath.Combine(Home, Parts[0]), Parts[1].Replace('~', #13#10), TEncoding.ASCII);
  end;
  var LibraryDb: string:= TPath.Combine(Home, 'library-Win64-D13.sqlite');
  var Db: string:= TPath.Combine(Home, 'own.sqlite');
  TDLEngine.Run(['index', TPath.Combine(Home, 'lib'), '--db', LibraryDb], FWork);
  TDLEngine.Run(['index', TPath.Combine(Home, 'own'), '--db', Db, '--library-db', LibraryDb], FWork);
  var Json: string:= TDLEngine.Run(['lint-all', '--quiet', '--db', Db, '--json', '--library-db', LibraryDb, '--config', TPath.Combine(FWork, 'empty.json'),
    '--rules-dir', TDLPaths.Repo('rules'), '--rule', RULE], FWork).StdOut;
  Assert.AreEqual('uUser:0010 ' + RULE + ' uUser:0011 ' + RULE + ' uUser:0019 ' + RULE, string.Join(' ', FindingsIn(Json, [RULE])));
end;

// positive-control: line 23 is reported in both runs, line 22 as soon as there is an index
procedure TDLTV316FewerRulesTest.MarkOfAQueryInALoop(pWithIndex: Boolean; const pUnused: string);
const
  PROJECT = 'tests\lint-project\querymark';
  RULE = 'review-marker-unused';
begin
  var Folder: string:= TPath.Combine(FWork, if pWithIndex then 'marks1' else 'marks0');
  var Db: string:= Folder + '.sqlite';
  TDirectory.Copy(TDLPaths.Repo(PROJECT), Folder);
  var Args: TArray<string>:= ['lint', TPath.Combine(Folder, 'uLoop.pas'), '--json', '--library-db', 'none', '--config', TPath.Combine(FWork, 'empty.json'),
    '--rules-dir', TDLPaths.Repo('rules'), '--enable', 'query-in-loop,division-by-zero-literal,' + RULE];
  if pWithIndex then
  begin
    TDLEngine.Run(['index', Folder, '--db', Db], FWork);
    Args:= Args + ['--db', Db];
  end;
  var Lines: TArray<string>:= nil;
  for var Finding: string in FindingsIn(TDLEngine.Run(Args, FWork).StdOut, [RULE]) do
    Lines:= Lines + [Finding.Split([':', ' '])[1].TrimLeft(['0'])];
  Assert.AreEqual(pUnused, string.Join(' ', Lines));
end;

// positive-control: the mark of division-by-zero-literal is reported, a rule that needs no index
procedure TDLTV316FewerRulesTest.MarksOfRulesThatAskTheIndex;
const
  ASKING: array[0..20] of string = ('query-in-loop', 'argument-equals-default', 'assignment-narrows', 'class-passed-as-interface', 'exhaustive-enum-case', 'explicit-default-property-reference',
    'identifier-case-mismatch', 'length-zero-compare', 'local-hides-unit-level-name', 'local-only-out-arg', 'lossy-cast', 'manual-min-max', 'member-hides-ancestor-member',
    'missing-const-param', 'public-writable-field', 'same-variable-two-var-params', 'stream-read-result-ignored', 'unused-parameter', 'var-param-could-be-out',
    'var-param-never-written', 'variant-record-punning');
  CONTROL = 'division-by-zero-literal';
begin
  var Text: string:= 'unit uMarks;'#13#10'interface'#13#10'implementation'#13#10'procedure Go;'#13#10'begin'#13#10;
  for var Rule: string in ASKING do Text:= Text + '  Writeln(1); // dl:ok ' + Rule + ' -- test'#13#10;
  Text:= Text + '  Writeln(1); // dl:ok ' + CONTROL + ' -- test'#13#10'end;'#13#10'end.'#13#10;
  var Path: string:= TPath.Combine(FWork, 'uMarks.pas');
  TFile.WriteAllText(Path, Text, TEncoding.ASCII);
  var Json: string:= TDLEngine.Run(['lint', Path, '--json', '--library-db', 'none', '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir',
    TDLPaths.Repo('rules'), '--enable', string.Join(',', ASKING) + ',' + CONTROL + ',review-marker-unused'], FWork).StdOut;
  Assert.AreEqual(1, TRegEx.Matches(Json, 'dl:ok marker for').Count, Json);
  Assert.Contains(Json, CONTROL);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV316FewerRulesTest);

end.
