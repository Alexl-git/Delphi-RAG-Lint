unit DLT.V300formv11.Category;

/// <summary>The three form rules that moved to the category visual, and the configurations written before the move.</summary>
/// <remarks>Fixture tests\lint-project\visualcat: one duplicate TabOrder, one step back of the Tab key and one label accelerator without
/// FocusControl. Category v300formv11.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Category, ids, defaults and configuration files of the moved rules.</summary>
  [TestFixture]
  [Category('v300formv11')]
  TDLTV300VisualCategoryTest = class
  strict private
    FWork: string;
    function Rules(const pExtra: TArray<string>): string;
    function Fired(const pConfig: string): string;
    function Quoted(const pCategory: string): string;
  public
    /// <summary>Copies the fixture into a work folder.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>`rules --json` shows the three rules under visual with their old ids and defaults.</summary>
    [Test]
    procedure CategoryAndDefaults;
    /// <summary>`rules --category visual` lists them; `explain` names the category.</summary>
    [Test]
    procedure CategoryFilterAndExplain;
    /// <summary>Without a configuration all three report (dfm-tab-order-not-visual is ON since 2.13).</summary>
    [Test]
    procedure Defaults;
    /// <summary>A configuration that names the ids as disabled still works.</summary>
    [Test]
    procedure ConfigById;
    /// <summary>A category switched on or off is stored as the ids of its rules (the options page does so). A list made when the three
    /// were in bug-patterns still holds them; a list made from the category visual holds them too.</summary>
    [Test]
    procedure WholeCategory;
    /// <summary>A dl:ok marker in the unit that names a moved rule is still read as a marker of that rule: on the field of the
    /// control it silences the finding in the form file, and it is judged by its id (here: no hash).</summary>
    [Test]
    procedure MarkerByRuleId;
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
  AREA = 'v300formv11';
  FIXTURE = 'tests\lint-project\visualcat';
  RULE_DUP = 'dfm-duplicate-tab-order';
  RULE_ORDER = 'dfm-tab-order-not-visual';
  RULE_LABEL = 'label-accelerator-without-focuscontrol';
  VISUAL = 'visual';
  SHOWN = 200;

procedure TDLTV300VisualCategoryTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
end;

procedure TDLTV300VisualCategoryTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV300VisualCategoryTest.Rules(const pExtra: TArray<string>): string;
begin
  var Arguments: TArray<string>:= ['rules', '--json', '--rules-dir', TDLPaths.Repo('rules')];
  Result:= TDLEngine.Run(Arguments + pExtra, FWork).StdOut;
end;

{ The ids of the three rules that are reported, in the order of the constants, each once. }
function TDLTV300VisualCategoryTest.Fired(const pConfig: string): string;
begin
  var ConfigPath: string:= TPath.Combine(FWork, 'config.json');
  TFile.WriteAllText(ConfigPath, pConfig, TEncoding.ASCII);
  var Json: string:= TDLEngine.Run(['lint', TPath.Combine(FWork, 'src\uCat.pas'), '--json', '--config', ConfigPath, '--rules-dir',
    TDLPaths.Repo('rules')], FWork).StdOut;
  var Doc:= TJSONObject.ParseJSONValue(Json);
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + Json.Substring(0, SHOWN));
    Result:= '';
    for var Id in [RULE_DUP, RULE_ORDER, RULE_LABEL] do
      for var Item in TJSONArray(Doc) do
        if Item.GetValue<string>('rule', '') = Id then
        begin
          Result:= Result + Id + ';';
          Break;
        end;
  finally
    Doc.Free;
  end;
end;

{ `"id","id"` of every rule the catalogue has in the category. }
function TDLTV300VisualCategoryTest.Quoted(const pCategory: string): string;
begin
  var Json: string:= Rules(['--category', pCategory]);
  var Doc:= TJSONObject.ParseJSONValue(Json);
  try
    Assert.IsTrue(Doc is TJSONObject, 'rules parsed: ' + Json.Substring(0, SHOWN));
    Result:= '';
    for var Item in Doc.GetValue<TJSONArray>('rules') do
    begin
      if Result <> '' then Result:= Result + ',';
      Result:= Result + '"' + Item.GetValue<string>('id') + '"';
    end;
  finally
    Doc.Free;
  end;
end;

procedure TDLTV300VisualCategoryTest.CategoryAndDefaults;
begin
  var Json: string:= Rules([]);
  var Doc:= TJSONObject.ParseJSONValue(Json);
  try
    var Seen: string:= '';
    for var Item in Doc.GetValue<TJSONArray>('rules') do
      for var Id in [RULE_DUP, RULE_ORDER, RULE_LABEL] do
        if Item.GetValue<string>('id') = Id then
        begin
          Assert.AreEqual(VISUAL, Item.GetValue<string>('category'), Id);
          Assert.IsTrue(Item.GetValue<Boolean>('default_enabled'), Id); { RULE_ORDER is ON since 2.13 }
          Seen:= Seen + Id + ';';
        end;
    Assert.AreEqual<Integer>(3, Integer(Length(Seen.Split([';'], TStringSplitOptions.ExcludeEmpty))), Seen);
  finally
    Doc.Free;
  end;
end;

procedure TDLTV300VisualCategoryTest.CategoryFilterAndExplain;
begin
  var Ids: string:= Quoted(VISUAL);
  for var Id in [RULE_DUP, RULE_ORDER, RULE_LABEL] do
    Assert.Contains(Ids, '"' + Id + '"');
  var Explained: string:= TDLEngine.Run(['explain', RULE_DUP, '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut;
  Assert.Contains(Explained, '[' + VISUAL + ',');
end;

procedure TDLTV300VisualCategoryTest.Defaults;
begin
  Assert.AreEqual(RULE_DUP + ';' + RULE_ORDER + ';' + RULE_LABEL + ';', Fired('{}'));
end;

procedure TDLTV300VisualCategoryTest.ConfigById;
begin
  Assert.AreEqual(RULE_ORDER + ';', Fired('{"disabled":["' + RULE_DUP + '","' + RULE_LABEL + '"]}'), 'two disabled');
  Assert.AreEqual(RULE_DUP + ';' + RULE_LABEL + ';', Fired('{"disabled":["' + RULE_ORDER + '"]}'), 'one disabled');
end;

procedure TDLTV300VisualCategoryTest.WholeCategory;
begin
  var Old: string:= '"' + RULE_DUP + '","' + RULE_ORDER + '","' + RULE_LABEL + '",' + Quoted('bug-patterns');
  Assert.AreEqual('', Fired('{"disabled":[' + Old + ']}'), 'bug-patterns of 2.9 off');
  Assert.AreEqual(RULE_DUP + ';' + RULE_ORDER + ';' + RULE_LABEL + ';', Fired('{"enabled":[' + Old + ']}'), 'bug-patterns of 2.9 on');
  Assert.AreEqual('', Fired('{"disabled":[' + Quoted(VISUAL) + ']}'), 'visual off');
  Assert.AreEqual(RULE_DUP + ';' + RULE_ORDER + ';' + RULE_LABEL + ';', Fired('{"enabled":[' + Quoted(VISUAL) + ']}'), 'visual on');
  Assert.AreEqual(RULE_DUP + ';' + RULE_ORDER + ';' + RULE_LABEL + ';', Fired('{"disabled":[' + Quoted('bug-patterns') + ']}'), 'bug-patterns of 2.10 off');
end;

procedure TDLTV300VisualCategoryTest.MarkerByRuleId;
begin
  var UnitPath: string:= TPath.Combine(FWork, 'src\uCat.pas');
  var Original: string:= TFile.ReadAllText(UnitPath);
  try
    TFile.WriteAllText(UnitPath, Original.Replace('TwinEdit: TEdit;', 'TwinEdit: TEdit; // dl:ok ' + RULE_DUP + ' -- reviewed'), TEncoding.ASCII);
    var ConfigPath: string:= TPath.Combine(FWork, 'config.json');
    TFile.WriteAllText(ConfigPath, '{}', TEncoding.ASCII);
    var Json: string:= TDLEngine.Run(['lint', UnitPath, '--json', '--config', ConfigPath, '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut;
    Assert.DoesNotContain(Json, 'review-marker-unused');
    Assert.Contains(Json, 'dl:ok marker for \"' + RULE_DUP + '\"');
    Assert.AreEqual(RULE_ORDER + ';' + RULE_LABEL + ';', Fired('{}'));
  finally
    TFile.WriteAllText(UnitPath, Original, TEncoding.ASCII);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300VisualCategoryTest);

end.
