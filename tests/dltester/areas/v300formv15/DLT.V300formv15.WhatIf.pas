unit DLT.V300formv15.WhatIf;

/// <summary>form-check with a change to try, and the switches the DL Console needs of form-check and form-realign.</summary>
/// <remarks>The label OkFits of tests\lint-project\formcheck has room for its text in Tahoma 8 and not in Segoe UI 12, and not when the
/// text is 60 % longer. Category v300formv15.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>The verbs from the outside.</summary>
  [TestFixture]
  [Category('v300formv15')]
  TDLTV300WhatIfTest = class
  strict private
    FWork: string;
    function Run(const pArguments: TArray<string>; pExit: Integer = 0): string;
    function Check(const pMore: TArray<string>; pExit: Integer = 0): string;
    class function Marks(const pAnswer, pForm: string): string; static;
  public
    /// <summary>Copies and indexes the two example projects.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The control that no longer fits is new, the ones that did not fit before are kept.</summary>
    [Test]
    [TestCase('Font', '--font-change;Tahoma:8=Segoe UI:12|font Tahoma 8 becomes Segoe UI 12', '|')]
    [TestCase('Text', '--text-growth;60|texts 60 % longer', '|')]
    procedure NewAndKept(const pSwitch, pSays: string);
    /// <summary>A scaled form has the numbers of the scaled form: twice as large at 200 %.</summary>
    [Test] procedure ScaledNumbers;
    /// <summary>A change that touches nothing says so and has no findings; the forms stay as they were on disk.</summary>
    [Test] procedure Untouched;
    /// <summary>A rule that cannot compare is named, not silently left out.</summary>
    [Test] procedure OtherRulesAreNamed;
    /// <summary>--pages writes a page for every form, also without findings, and the JSON names it.</summary>
    [Test] procedure PageForEachForm;
    /// <summary>A value that cannot be read is a usage error that names the switch.</summary>
    [Test]
    [TestCase('NoNewFont', '--font-change;Tahoma|--font-change takes', '|')]
    [TestCase('OneSize', '--font-change;Tahoma:8=Segoe UI|a size for both fonts', '|')]
    [TestCase('BadSize', '--font-change;Tahoma:x=Segoe UI:9|--font-change takes', '|')]
    [TestCase('Scale', '--scale;20|--scale takes', '|')]
    [TestCase('Growth', '--text-growth;much|--text-growth takes', '|')]
    procedure BadValues(const pSwitch, pSays: string);
    /// <summary>form-realign takes several forms and looks at no other one.</summary>
    [Test] procedure RealignSeveralForms;
    /// <summary>form-realign writes the page into the file and the JSON to the screen in one run; without a file it refuses.</summary>
    [Test] procedure RealignPageAndJson;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  AREA = 'v300formv15';
  ORDER_FORM = 'OrderForm';

procedure TDLTV300WhatIfTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  for var Name in ['formcheck', 'visualrealign'] do
  begin
    TDirectory.Copy(TDLPaths.Repo('tests\lint-project\' + Name), TPath.Combine(FWork, Name));
    Run(['index', TPath.Combine(FWork, Name + '\app'), '--db', TPath.Combine(FWork, Name + '.sqlite')]);
    Run(['index', TPath.Combine(FWork, Name + '\lib'), '--db', TPath.Combine(FWork, Name + '-lib.sqlite')]);
  end;
end;

procedure TDLTV300WhatIfTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV300WhatIfTest.Run(const pArguments: TArray<string>; pExit: Integer): string;
begin
  var Ran:= TDLEngine.Run(pArguments, FWork);
  Assert.AreEqual(pExit, Integer(Ran.ExitCode), Ran.Both);
  Result:= if pExit = 0 then Ran.StdOut else Ran.Both;
end;

function TDLTV300WhatIfTest.Check(const pMore: TArray<string>; pExit: Integer): string;
begin
  var Arguments: TArray<string>:= ['form-check', '--db', TPath.Combine(FWork, 'formcheck.sqlite'), '--library-db', TPath.Combine(FWork, 'formcheck-lib.sqlite')];
  { the program, not the engine in this process: form-check starts lint-all as a process of its own }
  var Ran:= TDLProcess.Run(TDLPaths.EngineExe, Arguments + pMore, FWork);
  Assert.AreEqual(pExit, Integer(Ran.ExitCode), Ran.StdOut + Ran.StdErr);
  Result:= if pExit = 0 then Ran.StdOut else Ran.StdOut + Ran.StdErr;
end;

{ `Control change` of the findings of a form, in their order }
class function TDLTV300WhatIfTest.Marks(const pAnswer, pForm: string): string;
begin
  Result:= '';
  var Doc:= TJSONObject.ParseJSONValue(pAnswer);
  try
    Assert.IsNotNull(Doc, pAnswer);
    for var Form in Doc.GetValue<TJSONArray>('forms') do
      if Form.GetValue<string>('name') = pForm then
        for var Item in Form.GetValue<TJSONArray>('findings') do
          Result:= Result + Format('%s %s;', [Item.GetValue<string>('control'), Item.GetValue<string>('change', '-')]);
  finally
    Doc.Free;
  end;
end;

procedure TDLTV300WhatIfTest.NewAndKept(const pSwitch, pSays: string);
begin
  Assert.DoesNotContain(Marks(Check(['--json']), ORDER_FORM), 'OkFits', 'control: it fits as it is');
  var Answer:= Check(pSwitch.Split([';']) + ['--json']);
  var Found:= Marks(Answer, ORDER_FORM);
  Assert.StartsWith('HitOnForm kept;OkFits new;HitButton kept;', Found);
  Assert.Contains(Answer, pSays);
end;

procedure TDLTV300WhatIfTest.ScaledNumbers;
begin
  var Answer:= Check(['--scale', '200', '--json']);
  Assert.StartsWith('HitOnForm kept;HitButton kept;', Marks(Answer, ORDER_FORM));
  var Doc:= TJSONObject.ParseJSONValue(Answer);
  try
    for var Form in Doc.GetValue<TJSONArray>('forms') do
      if Form.GetValue<string>('name') = ORDER_FORM then
      begin
        Assert.AreEqual(192, Form.GetValue<Integer>('pixels_per_inch'));
        { 8, 9, 60 x 13 as it is }
        Assert.AreEqual('16 18 120 26', Format('%d %d %d %d', [Form.GetValue<Integer>('findings[0].frame.left'), Form.GetValue<Integer>('findings[0].frame.top'),
          Form.GetValue<Integer>('findings[0].frame.width'), Form.GetValue<Integer>('findings[0].frame.height')]));
      end;
  finally
    Doc.Free;
  end;
end;

procedure TDLTV300WhatIfTest.Untouched;
begin
  var FormFile:= TPath.Combine(FWork, 'formcheck\app\uOrder.dfm');
  var Before:= TFile.ReadAllText(FormFile);
  var Answer:= Check(['--font-change', 'Courier New=Arial', '--json']);
  Assert.AreEqual('', Marks(Answer, ORDER_FORM));
  Assert.Contains(Answer, 'touches no value of this form');
  Check(['--font-change', 'Tahoma=Arial', '--json']);
  Assert.AreEqual(Before, TFile.ReadAllText(FormFile), 'nothing is written');
end;

procedure TDLTV300WhatIfTest.OtherRulesAreNamed;
begin
  Assert.DoesNotContain(Check(['--json']), 'cannot compare a form', 'control: without a change every rule runs');
  var Doc:= TJSONObject.ParseJSONValue(Check(['--text-growth', '10', '--json']));
  var Rules:= TJSONObject.ParseJSONValue(Run(['rules', '--json', '--category', 'visual']));
  try
    var Ran:= '';
    for var Item in Doc.GetValue<TJSONArray>('rules') do
      Ran:= Ran + Item.GetValue<string>('id') + ' ';
    Assert.Contains(Ran, 'dfm-text-cut ');
    var Notes:= Doc.GetValue<TJSONArray>('notes').ToJSON;
    for var Item in (if Rules is TJSONArray then TJSONArray(Rules) else Rules.GetValue<TJSONArray>('rules')) do
      if (Item.GetValue<string>('category', '') = 'visual') and not Ran.Contains(Item.GetValue<string>('id') + ' ') then
        Assert.Contains(Notes, Item.GetValue<string>('id'));
  finally
    Rules.Free;
    Doc.Free;
  end;
end;

procedure TDLTV300WhatIfTest.PageForEachForm;
begin
  var Folder:= TPath.Combine(FWork, 'pages of all');
  var Doc:= TJSONObject.ParseJSONValue(Check(['--pages', Folder, '--json']));
  try
    var Forms:= Doc.GetValue<TJSONArray>('forms');
    Assert.AreEqual(2, Forms.Count);
    for var Form in Forms do
    begin
      var Page:= Form.GetValue<string>('page');
      Assert.StartsWith(Folder, Page);
      var Text:= TFile.ReadAllText(Page, TEncoding.UTF8);
      Assert.Contains(Text, '<svg class="form"', 'a picture, also without findings');
      Assert.AreEqual(Form.GetValue<string>('name') = ORDER_FORM, Text.Contains('HitOnForm') or Text.Contains('class="mark"'), 'only its own form: ' + Page);
      { a link inside the page leads to something in it }
      for var Part in Copy(Text.Split(['href="#']), 1) do
        Assert.Contains(Text, ' id="' + Part.Split(['"'])[0] + '"');
    end;
  finally
    Doc.Free;
  end;
end;

procedure TDLTV300WhatIfTest.BadValues(const pSwitch, pSays: string);
begin
  Assert.Contains(Check(pSwitch.Split([';']), 2), pSays);
end;

function FilesOf(const pAnswer: string): string;
begin
  Result:= '';
  var Doc:= TJSONObject.ParseJSONValue(pAnswer);
  try
    Assert.IsNotNull(Doc, pAnswer);
    for var Form in Doc.GetValue<TJSONArray>('forms') do
      Result:= Result + TPath.GetFileName(Form.GetValue<string>('file')) + ' ';
  finally
    Doc.Free;
  end;
end;

procedure TDLTV300WhatIfTest.RealignSeveralForms;
begin
  var Base: TArray<string>:= ['form-realign', '--db', TPath.Combine(FWork, 'visualrealign.sqlite'), '--library-db', TPath.Combine(FWork, 'visualrealign-lib.sqlite'), '--json'];
  Assert.IsTrue(FilesOf(Run(Base)).Split([' ']) <> nil, 'control');
  Assert.Contains(FilesOf(Run(Base)), 'uGrow.dfm', 'control: more forms have findings');
  var Both:= TPath.Combine(FWork, 'visualrealign\app\uGrid.dfm') + ';' + TPath.Combine(FWork, 'visualrealign\app\uMoves.dfm');
  Assert.AreEqual('uGrid.dfm uMoves.dfm ', FilesOf(Run(Base + ['--form', Both])));
end;

procedure TDLTV300WhatIfTest.RealignPageAndJson;
begin
  var Base: TArray<string>:= ['form-realign', '--db', TPath.Combine(FWork, 'visualrealign.sqlite'), '--library-db', TPath.Combine(FWork, 'visualrealign-lib.sqlite'), '--json',
    '--html'];
  Assert.Contains(Run(Base, 2), 'need --output');
  var Page:= TPath.Combine(FWork, 'plan.html');
  Assert.Contains(FilesOf(Run(Base + ['--output', Page])), 'uMoves.dfm');
  Assert.Contains(TFile.ReadAllText(Page, TEncoding.UTF8), '<svg');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300WhatIfTest);

end.