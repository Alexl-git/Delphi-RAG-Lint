unit DLT.V312sql.Rules;

/// <summary>typed-text-in-sql-literal on the project tests\lint-project\sql312_typed, and taint-sql-injection on tests\lint-project\taint-objprop.</summary>
/// <remarks>A line that ends in // HIT must carry the rule; every other line must not. Category v312sql.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines and messages of 2.12, lane SQL312.</summary>
  [TestFixture]
  [Category('v312sql')]
  TDLTV312SqlRulesTest = class
  strict private
    var
      FWork: string;
      FAll : string;
    function LintAll(const pFixture: string; const pMore: TArray<string>): string;
  public
    /// <summary>Copies and indexes both projects once.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>Reports an edit, memo, combo box or input box whose text stands between quotes of an SQL or filter text: in a sum, in Format, through a
    /// variable, a field another routine fills, a parameter, a function result and a routine of the program that runs the text.</summary>
    [Test]
    procedure TypedText;
    /// <summary>Silent for QuotedStr, a parameter, a list the user only picks from, a mask, digits only, a read-only edit, a converted text, doubled quotes, a message and a log line.</summary>
    [Test]
    procedure Silent;
    /// <summary>The message begins with the name that breaks the statement and shows the parameter of BDE, ADO or FireDAC, QuotedStr for a filter.</summary>
    [Test]
    procedure WayOut;
    /// <summary>lint of one unit without an index gives the same lines as lint-all.</summary>
    [Test]
    procedure WithoutIndex;
    /// <summary>One place, one message: sql-injection-concat, sql-injection-format and taint-sql-injection give way on the line, and come back when the rule is off.</summary>
    [Test]
    procedure OnePlaceOneMessage;
    /// <summary>The rule is off without --enable.</summary>
    [Test]
    procedure OffByDefault;
    /// <summary>`Obj.Prop := X` reaches the reads of that member: silent for another field of the same object; still reported for the object as a
    /// whole, for a member that holds the written one, for two properties of one field, for a getter, and for the members of a string list.</summary>
    [Test]
    procedure MemberOfObject;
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
  AREA        = 'v312sql';
  FIXTURES    = 'tests\lint-project\';
  TYPED       = 'sql312_typed';
  MEMBERS     = 'taint-objprop';
  RULE_TYPED  = 'typed-text-in-sql-literal';
  RULE_TAINT  = 'taint-sql-injection';
  RULE_CONCAT = 'sql-injection-concat';
  OLDER: array[0..2] of string = (RULE_CONCAT, 'sql-injection-format', RULE_TAINT);
  SHOWN_CHARS = 200;

/// <summary>The findings of pRule in unit pUnit as `unit:line`, sorted, each once; pMessages gets their messages, one per line.</summary>
function FindingLines(const pJson, pRule, pUnit: string; out pMessages: string): string;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  var Lines: TList<string>:= TList<string>.Create;
  var Messages: TList<string>:= TList<string>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    for var F: TJSONValue in TJSONArray(Doc) do
    begin
      if (F.GetValue<string>('rule', '') <> pRule) or not SameText(TPath.GetFileNameWithoutExtension(F.GetValue<string>('file_path', '')), pUnit) then Continue;
      Messages.Add(F.GetValue<string>('message', ''));
      var Line: string:= Format('%s:%.4d', [pUnit, F.GetValue<Integer>('start_line', 0)]);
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

/// <summary>The lines of pUnit that end in // HIT, in the form of FindingLines.</summary>
function MarkedLines(const pFixture, pUnit: string): string;
begin
  var Marks: TArray<string>:= nil;
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURES + pFixture + '\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(Text) do
    if Text[I].EndsWith('// HIT') then Marks:= Marks + [Format('%s:%.4d', [pUnit, I + 1])];
  Result:= string.Join(' ', Marks);
  Assert.IsTrue(Result <> '', pUnit + ' has marks');
end;

function TDLTV312SqlRulesTest.LintAll(const pFixture: string; const pMore: TArray<string>): string;
begin
  var Arguments: TArray<string>:= ['lint-all', '--quiet', '--no-reindex', '--db', TPath.Combine(FWork, pFixture + '.sqlite'), '--json', '--library-db', 'none',
    '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')];
  Result:= TDLEngine.Run(Arguments + pMore, FWork).StdOut;
end;

procedure TDLTV312SqlRulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  for var Fixture: string in [TYPED, MEMBERS] do
  begin
    TDirectory.Copy(TDLPaths.Repo(FIXTURES + Fixture), TPath.Combine(FWork, Fixture));
    TDLEngine.Run(['index', TPath.Combine(FWork, Fixture), '--db', TPath.Combine(FWork, Fixture + '.sqlite')], FWork);
  end;
  FAll:= LintAll(TYPED, ['--enable', string.Join(',', [RULE_TYPED, OLDER[0], OLDER[1], OLDER[2]])]);
end;

procedure TDLTV312SqlRulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV312SqlRulesTest.TypedText;
begin
  // positive-control: typed-text-in-sql-literal
  var Messages: string;
  Assert.AreEqual(MarkedLines(TYPED, 'uTyped'), FindingLines(FAll, RULE_TYPED, 'uTyped', Messages));
end;

procedure TDLTV312SqlRulesTest.Silent;
begin
  var Messages: string;
  // positive-control: the two marked lines of the unit are reported
  Assert.AreEqual(MarkedLines(TYPED, 'uSilent'), FindingLines(FAll, RULE_TYPED, 'uSilent', Messages));
  Assert.AreEqual('', FindingLines(FAll, RULE_TYPED, 'uOther', Messages), 'uOther');
end;

procedure TDLTV312SqlRulesTest.WayOut;
begin
  var Messages: string;
  FindingLines(FAll, RULE_TYPED, 'uTyped', Messages);
  Assert.Contains(Messages, 'The text typed into edtName stands between quotes of an SQL text: a name with an apostrophe (O''Brien) ends the value there and the statement fails;');
  Assert.Contains(Messages, 'write :NAME without quotes in the text, then Query1.ParamByName(''NAME'').AsString := edtName.Text (BDE).');
  Assert.Contains(Messages, 'then ADOQuery1.Parameters.ParamByName(''CITY'').Value := Trim(edtName.Text) (ADO).');
  Assert.Contains(Messages, 'then FDQuery1.ParamByName(''NAME'').AsString := ''%'' + edtValue.Text + ''%'' (FireDAC).');
  Assert.Contains(Messages, 'A filter has no parameters: write QuotedStr(edtValue.Text) in place of the quotes and the value.');
  Assert.Contains(Messages, 'edtName (FTag, filled in FillField) stands');
  Assert.Contains(Messages, 'edtName (and 1 more in this text) stands');
end;

procedure TDLTV312SqlRulesTest.WithoutIndex;
begin
  var Json: string:= TDLEngine.Run(['lint', TDLPaths.Repo(FIXTURES + TYPED + '\uTyped.pas'), '--rule', RULE_TYPED, '--json', '--library-db', 'none',
    '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut;
  var Messages: string;
  Assert.AreEqual(MarkedLines(TYPED, 'uTyped'), FindingLines(Json, RULE_TYPED, 'uTyped', Messages));
end;

procedure TDLTV312SqlRulesTest.OnePlaceOneMessage;
begin
  var Messages: string;
  var Mine: TArray<string>:= FindingLines(FAll, RULE_TYPED, 'uTyped', Messages).Split([' ']);
  var Alone: string:= LintAll(TYPED, ['--enable', string.Join(',', [OLDER[0], OLDER[1], OLDER[2]])]);
  var Shared: Integer:= 0;
  for var Rule: string in OLDER do
  begin
    var Beside: string:= FindingLines(FAll, Rule, 'uTyped', Messages);
    var Before: string:= FindingLines(Alone, Rule, 'uTyped', Messages);
    for var Line: string in Mine do
    begin
      Assert.DoesNotContain(Beside, Line, Rule);
      if Before.Contains(Line) then Inc(Shared);
    end;
  end;
  // positive-control: without the new rule the older rules report some of the lines
  Assert.IsTrue(Shared > 0, 'the older rules report the lines when they are alone');
end;

procedure TDLTV312SqlRulesTest.OffByDefault;
begin
  var Messages: string;
  Assert.AreEqual('', FindingLines(LintAll(TYPED, []), RULE_TYPED, 'uTyped', Messages));
end;

procedure TDLTV312SqlRulesTest.MemberOfObject;
begin
  // positive-control: taint-sql-injection
  var Messages: string;
  Assert.AreEqual(MarkedLines(MEMBERS, 'uObjProp'), FindingLines(LintAll(MEMBERS, ['--rule', RULE_TAINT]), RULE_TAINT, 'uObjProp', Messages));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312SqlRulesTest);

end.