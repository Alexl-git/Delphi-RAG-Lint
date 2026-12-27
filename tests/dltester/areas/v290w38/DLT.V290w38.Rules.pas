unit DLT.V290w38.Rules;

/// <summary>The six rules of 2.9 that were proved on real code before they were written, on the project tests\lint-project\proofrules.</summary>
/// <remarks>A line marked // HIT (uShapes: // HIT-RESULT, // HIT-EMPTY, // HIT-NESTED) must carry the rule in lint-all; every other line of the project must not. The unmarked
/// routines are the counter-cases. Category v290w38.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines of the proved rules of 2.9.</summary>
  [TestFixture]
  [Category('v290w38')]
  TDLTV290ProofRulesTest = class
  strict private
    var
      FWork: string;
      FAll : string;
    function Arguments(const pVerb: TArray<string>): TArray<string>;
    procedure CheckUnit(const pRule, pUnit, pMark: string);
    procedure CheckFileRule(const pRule, pMark: string);
  public
    /// <summary>Copies and indexes the project once and runs lint-all with the OFF rules named.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>function-body-omits-result-type reports a function body without its type; silent for a full head, a procedure and an operator.</summary>
    [Test]
    procedure NoResultType;
    /// <summary>local-string-set-empty-at-start reports '' in the first assignments; silent for Result, a var parameter, a ShortString, an
    /// absolute variable, a second assignment, and an assignment behind a statement that may use the variable.</summary>
    [Test]
    procedure EmptyAtStart;
    /// <summary>local-used-only-in-nested-routine reports a variable that one nested routine sets and then reads; silent when it reads
    /// first, sets it under a condition, calls itself, when two nested routines use it, or when the name is declared again.</summary>
    [Test]
    procedure NestedOnly;
    /// <summary>override-reads-field-set-later reports the read; silent for a test of the field, an early return, a value set before inherited or in
    /// the override, and a call the base constructor makes under a condition.</summary>
    [Test]
    procedure FieldSetLater;
    /// <summary>exception-escapes-native-callback reports a raise in the callback and one two calls below it; silent with try..except at
    /// either place, for an address that stays in Delphi code, and for a routine whose address nobody takes.</summary>
    [Test]
    procedure NativeCallback;
    /// <summary>dataset-loop-without-disablecontrols reports while and repeat; silent with DisableControls in the routine, its caller or its callee, in
    /// OnCreate, for a dataset without a grid, and for a loop that does not step.</summary>
    [Test]
    procedure DatasetLoop;
    /// <summary>A lint-all without --enable reports local-used-only-in-nested-routine and none of the other new rules.</summary>
    [Test]
    procedure DefaultsOfTheNewRules;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA          = 'v290w38';
  FIXTURE       = 'tests\lint-project\proofrules';
  RULE_RESULT   = 'function-body-omits-result-type';
  RULE_EMPTY    = 'local-string-set-empty-at-start';
  RULE_NESTED   = 'local-used-only-in-nested-routine';
  RULE_LATER    = 'override-reads-field-set-later';
  RULE_CALLBACK = 'exception-escapes-native-callback';
  RULE_DATASET  = 'dataset-loop-without-disablecontrols';
  ALL_RULES: array[0..5] of string = (RULE_RESULT, RULE_EMPTY, RULE_NESTED, RULE_LATER, RULE_CALLBACK, RULE_DATASET);
  SHAPES       = 'uShapes';
  MARK_HIT     = '// HIT';
  SHOWN_CHARS  = 200;

/// <summary>The findings of pRule as `unit:line`, sorted, each once.</summary>
function FindingLines(const pJson, pRule: string): string;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  var Lines: TList<string>:= TList<string>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    for var F: TJSONValue in TJSONArray(Doc) do
    begin
      var Line: string:= Format('%s:%.4d', [TPath.GetFileNameWithoutExtension(F.GetValue<string>('file_path', '')), F.GetValue<Integer>('start_line', 0)]);
      if (F.GetValue<string>('rule', '') = pRule) and not Lines.Contains(Line) then Lines.Add(Line);
    end;
    Lines.Sort;
    Result:= string.Join(' ', Lines.ToArray);
  finally
    Lines.Free;
    Doc.Free;
  end;
end;

/// <summary>The lines of pUnit that carry pMark, in the form of FindingLines.</summary>
function MarkedLines(const pUnit, pMark: string): string;
begin
  Result:= '';
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(Text) do
    if Text[I].EndsWith(pMark) then Result:= Trim(Format('%s %s:%.4d', [Result, pUnit, I + 1]));
  Assert.IsTrue(Result <> '', pUnit + ' has marks ' + pMark);
end;

function TDLTV290ProofRulesTest.Arguments(const pVerb: TArray<string>): TArray<string>;
begin
  Result:= pVerb + ['--db', TPath.Combine(FWork, 'm.sqlite'), '--json', '--library-db', 'none', '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')];
end;

procedure TDLTV290ProofRulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'm.sqlite')], FWork);
  FAll:= TDLEngine.Run(Arguments(['lint-all', '--quiet', '--enable', string.Join(',', ALL_RULES)]), FWork).StdOut;
end;

procedure TDLTV290ProofRulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV290ProofRulesTest.CheckUnit(const pRule, pUnit, pMark: string);
begin
  Assert.AreEqual(MarkedLines(pUnit, pMark), FindingLines(FAll, pRule), pRule + ': lint-all');
end;

procedure TDLTV290ProofRulesTest.CheckFileRule(const pRule, pMark: string);
begin
  CheckUnit(pRule, SHAPES, pMark);
  var Alone: string:= TDLEngine.Run(Arguments(['lint', TPath.Combine(FWork, 'src\' + SHAPES + '.pas'), '--rule', pRule]), FWork).StdOut;
  Assert.AreEqual(MarkedLines(SHAPES, pMark), FindingLines(Alone, pRule), pRule + ': lint of the unit alone');
end;

procedure TDLTV290ProofRulesTest.NoResultType;
begin
  // positive-control: function-body-omits-result-type
  CheckFileRule(RULE_RESULT, MARK_HIT + '-RESULT');
end;

procedure TDLTV290ProofRulesTest.EmptyAtStart;
begin
  // positive-control: local-string-set-empty-at-start
  CheckFileRule(RULE_EMPTY, MARK_HIT + '-EMPTY');
end;

procedure TDLTV290ProofRulesTest.NestedOnly;
begin
  // positive-control: local-used-only-in-nested-routine
  CheckFileRule(RULE_NESTED, MARK_HIT + '-NESTED');
end;

procedure TDLTV290ProofRulesTest.FieldSetLater;
begin
  // positive-control: override-reads-field-set-later
  CheckUnit(RULE_LATER, 'uOrder', MARK_HIT);
end;

procedure TDLTV290ProofRulesTest.NativeCallback;
begin
  // positive-control: exception-escapes-native-callback
  CheckUnit(RULE_CALLBACK, 'uCallback', MARK_HIT);
end;

procedure TDLTV290ProofRulesTest.DatasetLoop;
begin
  // positive-control: dataset-loop-without-disablecontrols
  CheckUnit(RULE_DATASET, 'uGridForm', MARK_HIT);
end;

// positive-control: the other tests see the findings of the same project with the rules named
procedure TDLTV290ProofRulesTest.DefaultsOfTheNewRules;
begin
  var Plain: string:= TDLEngine.Run(Arguments(['lint-all', '--quiet']), FWork).StdOut;
  for var R: string in ALL_RULES do
    if R = RULE_NESTED then Assert.AreNotEqual('', FindingLines(Plain, R), R + ' is ON since 2.9')
    else Assert.AreEqual('', FindingLines(Plain, R), R);
  Assert.IsTrue(Length(Plain) > SHOWN_CHARS, 'the default run reports something');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290ProofRulesTest);

end.
