unit DLT.V300formv8.Outside;

/// <summary>dfm-control-outside-parent on the project tests\lint-project\visualoutside.</summary>
/// <remarks>A control whose name starts with Hit must be reported, one that starts with Ok must not. Category v300formv8.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Findings and messages of the rule.</summary>
  [TestFixture]
  [Category('v300formv8')]
  TDLTV300VisualOutsideTest = class
  strict private
    FWork: string;
    FAll: string;
    function LintAll(const pRules: string): string;
    class function Reported(const pJson: string): string; static;
  public
    /// <summary>Copies and indexes the project once and runs lint-all with the rule.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>Reported: a control past the bottom of an alTop panel, past the left edge, past the right edge it is tied to, past two edges,
    /// wholly outside, on a dialog and in an alClient panel of a dialog, past one panel of a TDBCtrlGrid, a text and a check box whose text ends
    /// outside; an inherited control in the form that moves it, any other in the form it comes from; in a frame only the left edge; a frame that a
    /// dialog makes smaller than its content; on a page with a stored DesignSize, or beside one, from the second pixel.
    /// Silent: a side the parent can grow on, one pixel, a scroll box, a panel that sizes itself, a bevel, a hidden control, an empty end of a
    /// label or check box, a label whose text is not known, a parent or control that code moves, also from another form, a form that sets its
    /// own size, a tied control whose parent was drawn in another size (DesignSize), a rolled-up panel, a control that covers its parent, a page that an
    /// aligned child proves to be larger, up to 9 px on a page without a stored area, a frame with its own size or one that code makes larger, a part of a graphic control, an AutoSize label that is wider only with the font of this computer.</summary>
    [Test]
    procedure OutsideParent;
    /// <summary>The message names the control, the parent with its area, the pixels and the edge; a control that lies wholly outside has a sentence
    /// of its own; the reason about the window stands there only when the growth of the parent matters.</summary>
    [Test]
    [TestCase('Down', 'HitDown (TButton) reaches 5 px past the bottom edge of its parent TopPanel (TPanel), client area 600 x 50 px. ' +
      'That part is never seen, the parent does not become higher with the window.', '|')]
    [TestCase('Tied', 'HitTiedRight (TButton) reaches 55 px past the right edge of its parent TopPanel (TPanel), client area 600 x 50 px. That part is never seen.', '|')]
    [TestCase('Corner', 'HitCorner (TButton) reaches 55 px past the right edge and 15 px past the bottom edge of its parent Fixed (TPanel), client area 100 x 50 px. ' +
      'That part is never seen, the parent does not become wider or higher with the window.', '|')]
    [TestCase('Wholly', 'HitWhollyBelow (TEdit) lies wholly outside its parent TopPanel (TPanel), client area 600 x 50 px: Left = 300, Top = 80. ' +
      'The user never sees it, the parent does not become higher with the window.', '|')]
    [TestCase('Panel', 'HitPanelLow (TEdit) reaches 11 px past the bottom edge of its parent Grid (TDBCtrlGrid), one panel 303 x 100 px. ' +
      'That part is never seen, the parent does not become higher with the window.', '|')]
    [TestCase('Page', 'HitNotWholly (TButton) reaches 29 px past the bottom edge of its parent Plain (TTabSheet), client area about 200 x 100 px. ' +
      'That part is never seen, the parent does not become higher with the window.', '|')]
    [TestCase('PageWithArea', 'HitExact (TButton) reaches 6 px past the bottom edge of its parent Big (TTabSheet), client area 200 x 109 px. ' +
      'That part is never seen, the parent does not become higher with the window.', '|')]
    [TestCase('DefaultPanel', 'HitUsual (TEdit) reaches 9 px past the bottom edge of its parent Usual (TDBCtrlGrid), one panel 200 x 72 px. ' +
      'That part is never seen, the parent does not become higher with the window.', '|')]
    [TestCase('Frame', 'HitPart (TWidePart) is 220 x 100 px here and 300 x 100 px in its own file: FarButton, FarEdit of it reach up to 70 px past the right edge. ' +
      'That part is never seen.', '|')]
    procedure Messages(const pMessage: string);
    /// <summary>The finding stands on the line that opens the object in the form file.</summary>
    [Test]
    procedure LineOfTheObject;
    /// <summary>The rule takes part in "what if": with a font of 18 points a label whose text ends inside its parent ends outside; the findings the form
    /// has already are kept.</summary>
    [Test]
    procedure WhatIfTheFontGrows;
    /// <summary>The rule is ON and of the category visual.</summary>
    [Test]
    procedure DefaultAndVisual;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir,
  DRagLint.Core.Interfaces,
  DRagLint.Lint.Config,
  DRagLint.Storage.SQLite,
  DRagLint.V151.Api,
  DRagLint.V280.CompilerNeeds,
  DRagLint.V300.VisualChecks,
  DRagLint.V300.VisualRun,
  DRagLint.Visual.Model,
  DRagLint.Visual.Simulate;

type
  { Tries one change on the form of one file. }
  TTrial = class
  public
    FormName, New, Kept: string;
    Checks: TArray<IVisualCheck>;
    procedure Visit(const pForm: TVisualForm);
  end;

const
  AREA = 'v300formv8';
  FIXTURE = 'tests\lint-project\visualoutside';
  RULE = 'dfm-control-outside-parent';
  APP = 'app';
  LIBRARY_NAME = 'lib';
  SHOWN = 200;

function TDLTV300VisualOutsideTest.LintAll(const pRules: string): string;
begin
  var Arguments: TArray<string>:= ['lint-all', '--quiet', '--db', TPath.Combine(FWork, APP + '.sqlite'), '--json', '--config',
    TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite')];
  if pRules <> '' then
    Arguments:= Arguments + ['--enable', pRules];
  Result:= TDLEngine.Run(Arguments, FWork).StdOut;
end;

procedure TDLTV300VisualOutsideTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  for var Project in [LIBRARY_NAME, APP] do
    TDLEngine.Run(['index', TPath.Combine(FWork, 'src\' + Project), '--db', TPath.Combine(FWork, Project + '.sqlite')], FWork);
  FAll:= LintAll(RULE);
end;

procedure TDLTV300VisualOutsideTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ `uDialog.HitOnDialog uGrid.HitPanelLow`, sorted; a control that is reported twice stands there twice. }
class function TDLTV300VisualOutsideTest.Reported(const pJson: string): string;
begin
  var Doc:= TJSONObject.ParseJSONValue(pJson);
  var Names:= TList<string>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN));
    for var Item in TJSONArray(Doc) do
      if Item.GetValue<string>('rule', '') = RULE then
        Names.Add(TPath.GetFileNameWithoutExtension(Item.GetValue<string>('file_path', '')) + '.' + Item.GetValue<string>('message', '').Split([' '])[0]);
    Names.Sort;
    Result:= string.Join(' ', Names.ToArray);
  finally
    Names.Free;
    Doc.Free;
  end;
end;

procedure TDLTV300VisualOutsideTest.OutsideParent;
begin
  // positive-control: dfm-control-outside-parent
  Assert.AreEqual('uBase.HitInBase uDialog.HitClientFixed uDialog.HitOnDialog uGrid.HitPanelLow uGrid.HitPanelWide uGrid.HitUsual uHeir.InBase uHost.HitPart uPages.HitCalculated uPages.HitExact uPages.HitFlat uPages.HitNotWholly uPages.HitOneEdge uPages.HitPageLow uPages.HitPicture uPages.HitSibling uPages.HitTiedAlike uPages.HitTiedOnPage uPart.HitFrameLeft ' +
    'uSizeable.HitCheck uSizeable.HitCorner uSizeable.HitDown uSizeable.HitLeft uSizeable.HitText uSizeable.HitTiedRight uSizeable.HitWhollyBelow ' +
    'uSizeable.HitWhollyRight', Reported(FAll));
end;

procedure TDLTV300VisualOutsideTest.Messages(const pMessage: string);
begin
  var Doc:= TJSONObject.ParseJSONValue(FAll);
  try
    var Name:= pMessage.Split([' '])[0] + ' ';
    var Text:= '';
    for var Item in TJSONArray(Doc) do
      if (Item.GetValue<string>('rule', '') = RULE) and Item.GetValue<string>('message', '').StartsWith(Name) then
        Text:= Item.GetValue<string>('message', '');
    Assert.AreEqual(pMessage, Text);
  finally
    Doc.Free;
  end;
end;

procedure TDLTV300VisualOutsideTest.LineOfTheObject;
begin
  var Lines:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\app\uSizeable.dfm'));
  var Checked:= 0;
  var Doc:= TJSONObject.ParseJSONValue(FAll);
  try
    for var Item in TJSONArray(Doc) do
      if (Item.GetValue<string>('rule', '') = RULE) and SameText(ExtractFileName(Item.GetValue<string>('file_path', '')), 'uSizeable.dfm') then
      begin
        Assert.StartsWith('object ' + Item.GetValue<string>('message', '').Split([' '])[0] + ':', Lines[Item.GetValue<Integer>('start_line', 0) - 1].Trim);
        Inc(Checked);
      end;
  finally
    Doc.Free;
  end;
  Assert.IsTrue(Checked > 0, 'findings were compared');
end;

procedure TTrial.Visit(const pForm: TVisualForm);

  function Names(const pFindings: TArray<TVisualFinding>): string;
  begin
    Result:= '';
    for var Finding in pFindings do
      if Finding.Rule = RULE then
        Result:= (Result + ' ' + Finding.Key).Trim;
  end;

begin
  if not SameText(TPath.GetFileNameWithoutExtension(pForm.Path), FormName) then
    Exit;
  var Answer:= SimulateChange(pForm, [TVisualChange.Font('Tahoma', 'Segoe UI', 8, 18)], Checks);
  New:= Names(Answer.New);
  Kept:= Names(Answer.Kept);
end;

procedure TDLTV300VisualOutsideTest.WhatIfTheFontGrows;
begin
  TCompilerNeeds.Load(TDLPaths.Repo('rules'));
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(TPath.Combine(FWork, APP + '.sqlite'), True);
  var Lib: ISymbolStore:= TSQLiteSymbolStore.Create(TPath.Combine(FWork, LIBRARY_NAME + '.sqlite'), True);
  var Hold:= TVisualSharing.Take(TV151ProjectCtx.Make(Store, Lib, Default(TLintConfig), '', TDirectory.GetFiles(TPath.Combine(FWork, 'src\' + APP), '*.pas'), ''));
  var Trial:= TTrial.Create;
  try
    Trial.FormName:= 'uSizeable';
    Trial.Checks:= AllVisualChecks(Hold.Run);
    Hold.Run.ForEach(Trial.Visit);
    Assert.AreEqual('OkBlankEnd', Trial.New);
    Assert.Contains(Trial.Kept, 'HitText');
    Assert.Contains(Trial.Kept, 'HitDown');
  finally
    Trial.Free;
  end;
end;

procedure TDLTV300VisualOutsideTest.DefaultAndVisual;
begin
  Assert.AreNotEqual('', Reported(FAll));
  Assert.AreEqual(Reported(FAll), Reported(LintAll('')));
  var Doc:= TJSONObject.ParseJSONValue(TDLEngine.Run(['rules', '--json', '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut);
  try
    var Rows: TJSONArray:= if Doc is TJSONArray then TJSONArray(Doc) else (Doc as TJSONObject).GetValue<TJSONArray>('rules');
    var Category:= '';
    for var Row in Rows do
      if Row.GetValue<string>('id', '') = RULE then
        Category:= Row.GetValue<string>('category', '');
    Assert.AreEqual('visual', Category);
  finally
    Doc.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300VisualOutsideTest);

end.
