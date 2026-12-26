unit DLT.V290newrule29a.Rules;

/// <summary>function-result-never-used, parameter-always-same-value and dataset-active-in-form on the projects of tests\lint-project\callrules.</summary>
/// <remarks>A line that ends with // HIT must carry the rule of its unit; every other line of the project must not. The unmarked routines are
/// the counter-cases. Category v290newrule29a.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines and messages of the rules.</summary>
  [TestFixture]
  [Category('v290newrule29a')]
  TDLTV290CallRulesTest = class
  strict private
    var
      FWork: string;
      FAll : string;
    function Arguments(const pVerb: TArray<string>; const pProject: string): TArray<string>;
  public
    /// <summary>Copies and indexes the projects once and runs lint-all with the rules named.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>function-result-never-used reports a function whose calls are all statements, in every form of a statement; silent when one
    /// call uses the result, for out parameters, chained calls, virtual, published, exported and foreign functions, interface methods, property
    /// accessors, generic functions, functions taken as a value, functions another build uses, functions only tests call, and functions without a
    /// call.</summary>
    [Test]
    procedure UnusedResult;
    /// <summary>The message names the function, its type, the number of calls and their places, once at the declaration.</summary>
    [Test]
    procedure UnusedResultMessage;
    /// <summary>parameter-always-same-value reports a parameter that gets one literal in three or more calls, or never gets a value;
    /// silent for two calls, different values, constants, expressions, variables, var parameters, virtual routines, routines taken as a
    /// value, a value that another build passes, a parameter that other routines share, a number of a group, an owner, and a filler.</summary>
    [Test]
    procedure SameValue;
    /// <summary>The message names all such parameters of the routine with their value.</summary>
    [Test]
    procedure SameValueMessage;
    /// <summary>dataset-active-in-form reports open datasets and connections of a form file, by their class; silent for rows in memory, a
    /// setting for the designer only, and components with another Active.</summary>
    [Test]
    procedure ActiveData;
    /// <summary>disallowed-dfm-property leaves these places to dataset-active-in-form while that rule is on, and reports them when it is off.</summary>
    [Test]
    procedure ActiveDataOnce;
    /// <summary>In a package only what the interface section hides is judged.</summary>
    [Test]
    procedure PackageShowsNoUsers;
    /// <summary>A lint-all without --enable reports open datasets; the two rules over all calls are OFF.</summary>
    [Test]
    procedure DefaultsOfTheNewRules;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA         = 'v290newrule29a';
  FIXTURE      = 'tests\lint-project\callrules';
  RULE_RESULT  = 'function-result-never-used';
  RULE_VALUE   = 'parameter-always-same-value';
  RULE_ACTIVE  = 'dataset-active-in-form';
  RULE_POLICY  = 'disallowed-dfm-property';
  ALL_RULES: array[0..2] of string = (RULE_RESULT, RULE_VALUE, RULE_ACTIVE);
  FORM_FILE    = 'uData.dfm';
  HIT_COMPONENT = 'Hit';
  OPEN_LINES: array[0..1] of string = ('Active = True', 'Connected = True');
  PROJECT_APP  = 'app';
  PROJECT_PACK = 'pkg';
  PROJECT_LIB  = 'lib';
  MARK_HIT     = '// HIT';
  SHOWN_CHARS  = 200;
/// <summary>The findings of pRule as `unit:line`, sorted, each once; pMessages gets their messages, one per line.</summary>
function FindingLines(const pJson, pRule: string; out pMessages: string): string;
begin
  pMessages:= '';
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  var Lines: TList<string>:= TList<string>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    for var F: TJSONValue in TJSONArray(Doc) do
    begin
      if F.GetValue<string>('rule', '') <> pRule then Continue;
      pMessages:= pMessages + F.GetValue<string>('message', '') + sLineBreak;
      var Line: string:= Format('%s:%.4d', [TPath.GetFileNameWithoutExtension(F.GetValue<string>('file_path', '')), F.GetValue<Integer>('start_line', 0)]);
      if not Lines.Contains(Line) then Lines.Add(Line);
    end;
    Lines.Sort;
    Result:= string.Join(' ', Lines.ToArray);
  finally
    Lines.Free;
    Doc.Free;
  end;
end;

/// <summary>The marked lines of a unit of pProject, in the form of FindingLines.</summary>
function MarkedLines(const pProject, pUnit: string): string;
begin
  Result:= '';
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + pProject + '\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(Text) do
    if Text[I].EndsWith(MARK_HIT) then Result:= Trim(Format('%s %s:%.4d', [Result, pUnit, I + 1]));
  Assert.IsTrue(Result <> '', pUnit + ' has marks');
end;

/// <summary>The lines of the form file that open a component with Hit in its name, in the form of FindingLines.</summary>
function OpenedLines: string;
begin
  Result:= '';
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + PROJECT_APP + '\' + FORM_FILE));
  var Wanted: Boolean:= False;
  for var I: Integer:= 0 to High(Text) do
  begin
    if Trim(Text[I]).StartsWith('object ') then Wanted:= Text[I].Contains(HIT_COMPONENT);
    if Wanted and MatchText(Trim(Text[I]), OPEN_LINES) then Result:= Trim(Format('%s uData:%.4d', [Result, I + 1]));
  end;
  Assert.IsTrue(Result <> '', FORM_FILE + ' has marks');
end;

function TDLTV290CallRulesTest.Arguments(const pVerb: TArray<string>; const pProject: string): TArray<string>;
begin
  Result:= pVerb + ['--db', TPath.Combine(FWork, pProject + '.sqlite'), '--json', '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir',
    TDLPaths.Repo('rules'), '--library-db', TPath.Combine(FWork, PROJECT_LIB + '.sqlite')];
end;

procedure TDLTV290CallRulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  for var Project: string in [PROJECT_LIB, PROJECT_APP, PROJECT_PACK] do
    TDLEngine.Run(['index', TPath.Combine(FWork, 'src\' + Project), '--db', TPath.Combine(FWork, Project + '.sqlite')], FWork);
  FAll:= TDLEngine.Run(Arguments(['lint-all', '--quiet', '--enable', string.Join(',', ALL_RULES)], PROJECT_APP), FWork).StdOut;
end;

procedure TDLTV290CallRulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV290CallRulesTest.UnusedResult;
begin
  // positive-control: function-result-never-used
  var Messages: string;
  Assert.AreEqual(MarkedLines(PROJECT_APP, 'uResult') + ' ' + MarkedLines(PROJECT_APP, 'uResultTest'), FindingLines(FAll, RULE_RESULT, Messages), RULE_RESULT + ': lint-all');
end;

procedure TDLTV290CallRulesTest.UnusedResultMessage;
begin
  var Messages: string;
  FindingLines(FAll, RULE_RESULT, Messages);
  Assert.Contains(Messages, 'None of the 2 calls of TStore.Save uses its result (Boolean): uResult.pas:');
  Assert.Contains(Messages, 'None of the 3 calls of FromOtherUnit uses its result (Integer): uResultUser.pas:');
  Assert.Contains(Messages, 'The only call of Once does not use its result (Integer): uResult.pas:');
  Assert.Contains(Messages, ' and 10 more. Look at the result where a failure matters, or make Branches a procedure');
end;

procedure TDLTV290CallRulesTest.SameValue;
begin
  // positive-control: parameter-always-same-value
  var Messages: string;
  Assert.AreEqual(MarkedLines(PROJECT_APP, 'uValue'), FindingLines(FAll, RULE_VALUE, Messages), RULE_VALUE + ': lint-all');
end;

procedure TDLTV290CallRulesTest.SameValueMessage;
begin
  var Messages: string;
  FindingLines(FAll, RULE_VALUE, Messages);
  Assert.Contains(Messages, 'All 3 calls of TLog.ForDb pass '''' for ASql: uValue.pas:');
  Assert.Contains(Messages, 'All 3 calls of Negative pass -1 for AOffset: ');
  Assert.Contains(Messages, 'All 3 calls of Grouped pass 2 for ARight and leave out ANote (default ''x;y''): ');
end;

procedure TDLTV290CallRulesTest.ActiveData;
begin
  // positive-control: dataset-active-in-form
  var Messages: string;
  Assert.AreEqual(OpenedLines, FindingLines(FAll, RULE_ACTIVE, Messages), RULE_ACTIVE + ': lint-all');
  Assert.Contains(Messages, 'qryHitOrders (TFDQuery) is saved with Active = True: creating TdmData opens the database');
  Assert.Contains(Messages, 'conHitMain (TFDConnection) is saved with Connected = True: creating TdmData connects to the database');
  var Alone: string:= TDLEngine.Run(Arguments(['lint', TPath.Combine(FWork, 'src\app\uData.pas'), '--rule', RULE_ACTIVE], PROJECT_APP), FWork).StdOut;
  Assert.AreEqual(OpenedLines, FindingLines(Alone, RULE_ACTIVE, Messages), RULE_ACTIVE + ': lint of the unit alone');
end;

procedure TDLTV290CallRulesTest.ActiveDataOnce;
begin
  var Messages: string;
  Assert.AreEqual('', FindingLines(FAll, RULE_POLICY, Messages), 'both on: one finding for one place');
  var Plain: string:= TDLEngine.Run(Arguments(['lint-all', '--quiet', '--disable', RULE_ACTIVE], PROJECT_APP), FWork).StdOut;
  Assert.IsTrue(FindingLines(Plain, RULE_POLICY, Messages) <> '', 'the policy reports when the new rule is off');
end;

procedure TDLTV290CallRulesTest.PackageShowsNoUsers;
begin
  // positive-control: the marked routine of the same unit
  var Messages: string;
  var Pack: string:= TDLEngine.Run(Arguments(['lint-all', '--quiet', '--enable', RULE_RESULT], PROJECT_PACK), FWork).StdOut;
  Assert.AreEqual(MarkedLines(PROJECT_PACK, 'uPack'), FindingLines(Pack, RULE_RESULT, Messages));
end;

// positive-control: the other tests see the findings of the same project with the rules named
procedure TDLTV290CallRulesTest.DefaultsOfTheNewRules;
begin
  var Messages: string;
  var Plain: string:= TDLEngine.Run(Arguments(['lint-all', '--quiet'], PROJECT_APP), FWork).StdOut;
  for var R: string in [RULE_RESULT, RULE_VALUE] do Assert.AreEqual('', FindingLines(Plain, R, Messages), R);
  Assert.AreEqual(OpenedLines, FindingLines(Plain, RULE_ACTIVE, Messages), RULE_ACTIVE + ' is on');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290CallRulesTest);

end.