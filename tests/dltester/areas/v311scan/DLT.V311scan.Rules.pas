unit DLT.V311scan.Rules;

/// <summary>Five rules of 2.11 over properties, events, copy routines, arguments and dataset fields, on the project tests\lint-project\scanrules.</summary>
/// <remarks>A line that ends in // HIT must carry the rule in lint-all; every other line must not. The
/// unmarked declarations are the counter-cases, each with its reason beside it. Category v311scan.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines of the rules.</summary>
  [TestFixture]
  [Category('v311scan')]
  TDLTV311ScanRulesTest = class
  strict private
    var
      FWork: string;
      FAll : string;
    function Arguments(const pVerb: TArray<string>): TArray<string>;
    function CheckUnit(const pRule, pUnit, pMark: string): string;
  public
    /// <summary>Copies and indexes the project once and runs lint-all with the rules named.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>property-replaces-owned-object reports a direct write and a setter that stores; silent for a setter that copies or frees, an
    /// object from outside, a flag that tells who frees, and an object the class does not create. Silent for a setter that field-object-overwritten
    /// reports, as long as that rule is on.</summary>
    [Test]
    procedure OwnedProperty;
    /// <summary>event-never-fired reports an event with a direct write and one with a comparing setter; silent for an event that is called,
    /// given to a call, called in a branch that is not compiled, read through the property, or handed on by its setter.</summary>
    [Test]
    procedure SilentEvent;
    /// <summary>assign-misses-property names Angle and none of a state, a property nobody reads or nobody publishes, a property named in a comment, Tag and an event; silent for a copy in
    /// two routines and for a routine that copies one property of five.</summary>
    [Test]
    procedure AssignGap;
    /// <summary>arguments-in-swapped-order reports Target, Source; silent for width and height, first and second, two arguments whose names say nothing, and for a routine that calls both ways.</summary>
    [Test]
    procedure SwappedArguments;
    /// <summary>self-assignment reports a property and its field of one object: once per with statement, and outside one when no setter runs; silent for a
    /// parameter of that name, Self in front, two objects, another property of that name, a field that cannot be seen there, and a setter called on purpose.</summary>
    [Test]
    procedure SelfAssignment;
    /// <summary>--fix deletes `FMark := FMark` and keeps the assignment between a property and its field: there the right value is missing.</summary>
    [Test]
    procedure SelfAssignmentFix;
    /// <summary>dataset-field-unknown reports a name the form does not list; silent for FindField, a dataset without fields and one that gets fields in code.</summary>
    [Test]
    procedure UnknownField;
    /// <summary>A lint-all without --enable reports the rules that are on and none of those that are off.</summary>
    [Test]
    procedure DefaultsOfTheRules;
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
  AREA          = 'v311scan';
  FIXTURE       = 'tests\lint-project\scanrules';
  RULE_OWNED    = 'property-replaces-owned-object';
  RULE_OLDER    = 'field-object-overwritten';
  RULE_EVENT    = 'event-never-fired';
  RULE_ASSIGN   = 'assign-misses-property';
  RULE_SWAP     = 'arguments-in-swapped-order';
  RULE_SELF     = 'self-assignment';
  RULE_UNKNOWN  = 'dataset-field-unknown';
  ON_RULES: array[0..1] of string = (RULE_EVENT, RULE_ASSIGN);
  OFF_RULES: array[0..2] of string = (RULE_OWNED, RULE_SWAP, RULE_UNKNOWN);
  MARK_HIT      = '// HIT';
  SHOWN_CHARS   = 200;

/// <summary>The findings of pRule as `unit:line`, sorted, each once; pMessages gets their messages, one per line.</summary>
function FindingLines(const pJson, pRule: string; out pMessages: string): string;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  var Lines: TList<string>:= TList<string>.Create;
  var Messages: TList<string>:= TList<string>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    for var F: TJSONValue in TJSONArray(Doc) do
    begin
      if F.GetValue<string>('rule', '') <> pRule then Continue;
      Messages.Add(F.GetValue<string>('message', ''));
      var Line: string:= Format('%s:%.4d', [TPath.GetFileNameWithoutExtension(F.GetValue<string>('file_path', '')), F.GetValue<Integer>('start_line', 0)]);
      if not Lines.Contains(Line) then Lines.Add(Line);
    end;
    Lines.Sort;
    pMessages:= string.Join(sLineBreak, Messages.ToArray);
    Result:= string.Join(' ', Lines.ToArray);
  finally
    Messages.Free;
    Lines.Free;
    Doc.Free;
  end;
end;

/// <summary>The lines of pUnit that end in pMark, in the form of FindingLines.</summary>
function MarkedLines(const pUnit, pMark: string): string;
begin
  var Marks: TArray<string>:= nil;
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(Text) do
    if Text[I].EndsWith(pMark) then Marks:= Marks + [Format('%s:%.4d', [pUnit, I + 1])];
  Result:= string.Join(' ', Marks);
  Assert.IsTrue(Result <> '', pUnit + ' has marks');
end;

function TDLTV311ScanRulesTest.Arguments(const pVerb: TArray<string>): TArray<string>;
begin
  Result:= pVerb + ['--db', TPath.Combine(FWork, 'm.sqlite'), '--json', '--library-db', 'none', '--config', TPath.Combine(FWork, 'empty.json'),
    '--rules-dir', TDLPaths.Repo('rules')];
end;

procedure TDLTV311ScanRulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'm.sqlite')], FWork);
  FAll:= TDLEngine.Run(Arguments(['lint-all', '--quiet', '--enable', string.Join(',', ON_RULES) + ',' + string.Join(',', OFF_RULES)]), FWork).StdOut;
end;

procedure TDLTV311ScanRulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

/// <summary>Compares the findings with the marks; returns the messages.</summary>
function TDLTV311ScanRulesTest.CheckUnit(const pRule, pUnit, pMark: string): string;
begin
  Assert.AreEqual(MarkedLines(pUnit, pMark), FindingLines(FAll, pRule, Result), pRule + ': lint-all');
end;

procedure TDLTV311ScanRulesTest.OwnedProperty;
begin
  // positive-control: property-replaces-owned-object
  var Messages: string:= CheckUnit(RULE_OWNED, 'uOwned', MARK_HIT);
  Assert.Contains(Messages, 'TBase.Names puts the given object into FNames');
  // positive-control: the older rule reports the setter that this one leaves out
  CheckUnit(RULE_OLDER, 'uOwned', '// OLDER');
  var Alone: string:= TDLEngine.Run(Arguments(['lint-all', '--quiet', '--enable', RULE_OWNED, '--disable', RULE_OLDER]), FWork).StdOut;
  Assert.AreEqual(MarkedLines('uOwned', MARK_HIT) + ' ' + MarkedLines('uOwned', '// OLDER'), FindingLines(Alone, RULE_OWNED, Messages), 'without the older rule');
end;

procedure TDLTV311ScanRulesTest.SilentEvent;
begin
  // positive-control: event-never-fired
  var Messages: string:= CheckUnit(RULE_EVENT, 'uEvents', MARK_HIT);
  Assert.Contains(Messages, 'Nothing calls TWorker.OnStart: uEvents.pas, line ');
  Assert.Contains(Messages, 'Nothing calls TWorker.OnStop: a handler can be assigned');
end;

procedure TDLTV311ScanRulesTest.AssignGap;
begin
  // positive-control: assign-misses-property
  Assert.Contains(CheckUnit(RULE_ASSIGN, 'uAssign', MARK_HIT), 'of TFontData and leaves out Angle, Slant:');
end;

procedure TDLTV311ScanRulesTest.SwappedArguments;
begin
  // positive-control: arguments-in-swapped-order
  Assert.Contains(CheckUnit(RULE_SWAP, 'uSwap', MARK_HIT), 'gets Target where it expects ASource, and Source where it expects ATarget');
end;

procedure TDLTV311ScanRulesTest.SelfAssignment;
begin
  // positive-control: self-assignment
  var Messages: string:= CheckUnit(RULE_SELF, 'uSelf', '// SELF');
  Assert.Contains(Messages, 'FText := Text copies nothing (and 3 more like it in this statement): inside `with Source as TNote`');
  Assert.Contains(Messages, 'Text := FText changes nothing: FText is the field behind the property Text');
end;

procedure TDLTV311ScanRulesTest.SelfAssignmentFix;
begin
  var Work: string:= TPath.Combine(FWork, 'fix');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), Work);
  var Db: string:= TPath.Combine(FWork, 'fix.sqlite');
  TDLEngine.Run(['index', Work, '--db', Db], FWork);
  TDLEngine.Run(['lint-all', '--quiet', '--db', Db, '--library-db', 'none', '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules'),
    '--fix', '--apply', '--no-compile-gate'], FWork);
  var Text: string:= TFile.ReadAllText(TPath.Combine(Work, 'uSelf.pas'));
  // positive-control: the plain self-assignment goes
  Assert.DoesNotContain(Text, 'FMark := FMark; // SELF', 'the fix ran');
  Assert.Contains(Text, 'FSize := Size; // SELF');
  Assert.Contains(Text, 'Text := FText; // SELF');
  Assert.Contains(Text, 'FText := Text; // SELF');
end;

procedure TDLTV311ScanRulesTest.UnknownField;
begin
  // positive-control: dataset-field-unknown
  Assert.Contains(CheckUnit(RULE_UNKNOWN, 'uFields', MARK_HIT), 'Orders has 4 fields in uFields.dfm, and none is called CITY');
end;

procedure TDLTV311ScanRulesTest.DefaultsOfTheRules;
begin
  var Json: string:= TDLEngine.Run(Arguments(['lint-all', '--quiet']), FWork).StdOut;
  var Messages: string;
  for var Rule: string in ON_RULES do Assert.AreNotEqual('', FindingLines(Json, Rule, Messages), Rule + ' is on');
  for var Rule: string in OFF_RULES do Assert.AreEqual('', FindingLines(Json, Rule, Messages), Rule + ' is off');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311ScanRulesTest);

end.
