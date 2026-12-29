unit DLT.V311guiconv.InheritedOffer;

/// <summary>Forms that inherit from forms: the editor offers the ancestor when a descendant is added, orders a run by ancestry, and refuses a chain it cannot see to its end.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-inherited-offer.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  Winapi.Windows,
  DUnitX.TestFramework,
  DLT.V311guiconv.ConvertTab,
  DLT.V311guiconv.Editor;

type
  /// <summary>Forms that inherit from forms: the editor offers the ancestor when a descendant is added, orders a run by ancestry, and refuses a chain it cannot see to its end.</summary>
  [TestFixture]
  [Category('v311guiconv')]
  TV311GuiInheritedOfferTest = class(TGuiFixture)
  strict private
    FEd: TGuiEditor;
    FTab: TConvertTab;
    procedure AskedAgain;
    procedure Chain;
    procedure Offer;
    procedure OldEngine(const pBook, pDb: string);
    function Question(out pStatus: string): HWND;
    function Quietly(const pUnit: string): Boolean;
    procedure Reply(pBox: HWND; const pButton: string);
    procedure Runs;
    procedure WriteUnits;
  protected
    /// <summary>The steps of the driver.</summary>
    procedure Drive; override;
  public
    /// <summary>Reports one check of the run.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311InheritedOfferCheck(const pId: string);
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  BOX_SEC = 60;
  CHECKS: array[0..29] of string = (
    'fixture.index', 'main.window', 'tab.controls', 'offer.prompt', 'offer.answer.no', 'offer.no.only.desc', 'note.unconverted', 'anc.no.prompt',
    'order.desc.above.anc', 'order.warning', 'order.no.runs.nothing', 'engine.refusal.note.absent', 'sources.cleared', 'offer.yes.inserts.above',
    'note.code.use', 'offer.no.to.all.once', 'chain.intermediate.offered', 'chain.yes.inserts.root.first', 'qb.library.root.not.blocked',
    'order.blocking.text', 'order.blocking.no.runs.nothing', 'qb.unindexed.blocks', 'qb.ok.only', 'qb.runs.nothing', 'order.yes.reordered',
    'order.yes.runs', 'c8.convert.block.asks', 'c8.convert.block.no.cancels', 'c8.convert.block.yes.inserts', 'engine.refusal.note');

  COL_NOTE = 7;
  BOOK = '#convert Vcl.StdCtrls.TLabel -> Vcl.StdCtrls.TStaticText, Vcl.StdCtrls'#13#10'#link Caption <- Caption'#13#10;
  { name of the unit, units it uses, class, ancestor, members }
  UNIT_TEXT = 'unit %s;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  %s;'#13#10#13#10'type'#13#10'  %s = class(%s)'#13#10'%s  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'%s'#13#10'end.'#13#10;
  CANCELLED = 'Convert cancelled: nothing was run.';
  INHERITS = 'inherits 1 TLabel instance(s) from Anc -- convert it first (recommended)';
  NAMES = 'Anc,Desc,Desc2,Mid,Leaf,Orphan,LibRoot';
  LABEL1 = '  %s Label1: TLabel'#13#10'    Caption = ''%s'''#13#10'  end'#13#10;

procedure TV311GuiInheritedOfferTest.WriteUnits;
begin
  Put('prj\Anc.pas', Format(UNIT_TEXT, ['Anc', 'Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, System.Classes', 'TAncForm', 'TForm', '    Label1: TLabel;'#13#10, '']));
  Put('prj\Anc.dfm', 'object AncForm: TAncForm'#13#10'  Caption = ''Anc'''#13#10 + Format(LABEL1, ['object', 'Hello']) + 'end'#13#10);
  if Planted('own') then
  begin
    Put('prj\Desc.pas', Format(UNIT_TEXT, ['Desc', 'Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, System.Classes, Anc', 'TDescForm', 'TAncForm', '    Label2: TLabel;'#13#10, '']));
    Put('prj\Desc.dfm', 'inherited DescForm: TDescForm'#13#10 + Format(LABEL1, ['object', 'Own']).Replace('Label1', 'Label2') + 'end'#13#10);
  end
  else
  begin
    Put('prj\Desc.pas', Format(UNIT_TEXT, ['Desc', 'Anc', 'TDescForm', 'TAncForm', '', '']));
    Put('prj\Desc.dfm', 'inherited DescForm: TDescForm'#13#10 + Format(LABEL1, ['inherited', 'Desc']) + 'end'#13#10);
  end;
  { its form file says nothing about the label, its code does }
  var Use: string:= if Planted('own') then 'Tag:= 2;' else 'Label1.Caption:= ''Two'';';
  Put('prj\Desc2.pas', Format(UNIT_TEXT, ['Desc2', 'System.Classes, Anc', 'TDesc2Form', 'TAncForm', '    procedure FormCreate(Sender: TObject);'#13#10,
    'procedure TDesc2Form.FormCreate(Sender: TObject);'#13#10'begin'#13#10'  ' + Use + #13#10'end;'#13#10]));
  Put('prj\Desc2.dfm', 'inherited Desc2Form: TDesc2Form'#13#10'  OnCreate = FormCreate'#13#10'end'#13#10);
  { no inherited block, but a label of its own }
  var Kind: string:= if Planted('midconverted') then 'TStaticText' else 'TLabel';
  Put('prj\Mid.pas', Format(UNIT_TEXT, ['Mid', 'Vcl.StdCtrls, Anc', 'TMidForm', 'TAncForm', '    Label9: ' + Kind + ';'#13#10, '']));
  Put('prj\Mid.dfm', 'inherited MidForm: TMidForm'#13#10'  object Label9: ' + Kind + #13#10'    Caption = ''Mid'''#13#10'  end'#13#10'end'#13#10);
  Put('prj\Leaf.pas', Format(UNIT_TEXT, ['Leaf', 'Mid', 'TLeafForm', 'TMidForm', '', '']));
  Put('prj\Leaf.dfm', 'inherited LeafForm: TLeafForm'#13#10 + Format(LABEL1, ['inherited', 'Leaf']) + 'end'#13#10);
  { an ancestor nobody declares, and one only the library declares }
  var Vendor: string:= if Planted('known') then 'TForm' else 'TJvVendorForm';
  Put('prj\Orphan.pas', Format(UNIT_TEXT, ['Orphan', 'Vcl.Forms', 'TOrphanForm', Vendor, '', '']));
  Put('prj\Orphan.dfm', 'object OrphanForm: TOrphanForm'#13#10'  Caption = ''Orphan'''#13#10'end'#13#10);
  Put('prj\LibRoot.pas', Format(UNIT_TEXT, ['LibRoot', 'Vcl.Forms', 'TLibRootBox', if Planted('strangeroot') then 'TNoLibraryClass' else 'TScrollingWinControl', '', '']));
  Put('prj\LibRoot.dfm', 'object LibRootBox: TLibRootBox'#13#10'end'#13#10);
end;

{ A listed unit that must not raise a question; a question that came is answered so that the run goes on. }
function TV311GuiInheritedOfferTest.Quietly(const pUnit: string): Boolean;
begin
  var Why: string:= FTab.Pick(P('prj\' + pUnit + '.pas'));
  { a question comes after the calls of the engine, which take their time on a loaded machine }
  FEd.Wait(BOX_SEC,
    function: Boolean
    begin
      Result:= (FEd.WaitCls(CLS_MESSAGE, 0) <> 0) or FTab.Listed.Contains(pUnit + '.pas');
    end);
  Result:= (Why = '') and (FEd.WaitCls(CLS_MESSAGE, ABSENT_SEC) = 0);
  if not Result and (Why = '') then FEd.Answer('No');
  FEd.Idle;
end;

{ Presses Convert and waits for the question; 0 = none came. }
function TV311GuiInheritedOfferTest.Question(out pStatus: string): HWND;
begin
  FEd.Idle;
  TGuiWin.Click(FTab.ConvertButton);
  Result:= FEd.WaitCls(CLS_MESSAGE, BOX_SEC);
  pStatus:= FEd.Status;
end;

{ Answers a question; one that is not there is no error here. }
procedure TV311GuiInheritedOfferTest.Reply(pBox: HWND; const pButton: string);
begin
  if pBox <> 0 then
    if FEd.Answer(pButton) <> '' then FEd.Answer('OK');
  FEd.WaitStatus('cancelled|refused|Converted', ABSENT_SEC);
  FEd.Idle;
end;

procedure TV311GuiInheritedOfferTest.Offer;
begin
  { the descendant first: the editor offers its ancestor }
  var Why: string:= FTab.Pick(P('prj\Desc.pas'));
  var Box: HWND:= FEd.WaitCls(CLS_MESSAGE, BOX_SEC);
  Check('offer.prompt', (Why = '') and (Box <> 0) and FEd.Status.StartsWith('Add Anc.pas ahead of Desc.pas?'), Why + ' ' + FEd.Status);
  Why:= if Box = 0 then 'no question' else FEd.Answer(if Planted('yes') then 'Yes' else 'No');
  Check('offer.answer.no', Why = '', Why);
  FEd.Idle;
  Check('offer.no.only.desc', FTab.Listed = 'Desc.pas', FTab.Listed);
  Check('note.unconverted', FEd.Status.Contains('Desc.pas: ' + INHERITS), FEd.Status);

  if Planted('askfirst') then
  begin
    FTab.Clear;
    FTab.Pick(P('prj\Desc.pas'));
    FEd.WaitCls(CLS_MESSAGE, BOX_SEC);
  end;
  Check('anc.no.prompt', Quietly('Anc'), FEd.Forms);
  Check('order.desc.above.anc', FTab.Listed = 'Desc.pas,Anc.pas', FTab.Listed);
  var Line: string;
  Box:= Question(Line);
  Check('order.warning', (Box <> 0) and Line.Contains('Convert runs ancestors first: Anc.pas, Desc.pas. Reorder the list and run?'), Line);
  Reply(Box, if Planted('runs') then 'Yes' else 'No');
  if Planted('runs') then FEd.WaitStatus('^Converted ', STEP_SEC);
  Check('order.no.runs.nothing', (FEd.Status = CANCELLED) and not TFile.Exists(P('prj\Desc.pas.BCK1')), FEd.Status);
  Check('engine.refusal.note.absent', not JoinedColumn(FTab.Grid, COL_NOTE).Contains('refuses such a unit'), JoinedColumn(FTab.Grid, COL_NOTE));

  if not Planted('noclear') then FTab.Clear;
  Check('sources.cleared', FTab.Listed = '', FTab.Listed);
  FTab.Clear;
  Why:= FTab.PickAnswer(P('prj\Desc.pas'), if Planted('cancel') then 'No' else 'Yes');
  Check('offer.yes.inserts.above', (Why = '') and (FTab.Listed = 'Anc.pas,Desc.pas'), Why + ' ' + FTab.Listed);
  Check('note.code.use', Quietly('Desc2') and FEd.Status.Contains('Desc2.pas: ' + INHERITS), FEd.Status);

  { two at once: one question for both }
  FTab.Clear;
  Why:= FTab.Pick(Format('"%s" "%s"', [P('prj\Desc.pas'), P('prj\Desc2.pas')]));
  if Why = '' then Why:= FEd.Answer(if Planted('noteach') then 'No' else 'No to All', BOX_SEC);
  var Second: Boolean:= FEd.WaitCls(CLS_MESSAGE, ABSENT_SEC) <> 0;
  if Second then FEd.Answer('No');
  FEd.Idle;
  Check('offer.no.to.all.once', (Why = '') and not Second and MatchText(FTab.Listed, ['Desc.pas,Desc2.pas', 'Desc2.pas,Desc.pas']), Format('%s %s second=%s', [Why, FTab.Listed, BoolToStr(Second, True)]));
end;

procedure TV311GuiInheritedOfferTest.Chain;
begin
  FTab.Clear;
  var Why: string:= FTab.Pick(P('prj\Leaf.pas'));
  var Box: HWND:= FEd.WaitCls(CLS_MESSAGE, BOX_SEC);
  Check('chain.intermediate.offered', (Why = '') and (Box <> 0) and FEd.Status.StartsWith('Add Anc.pas, Mid.pas ahead of Leaf.pas?'), Why + ' ' + FEd.Status);
  Reply(Box, 'Yes');
  Check('chain.yes.inserts.root.first', FTab.Listed = 'Anc.pas,Mid.pas,Leaf.pas', FTab.Listed);

  { the wrong order: a question that names the right one }
  FTab.Clear;
  FTab.PickAnswer(P('prj\Leaf.pas'), 'No');
  FTab.PickAnswer(P('prj\Mid.pas'), 'No');
  Quietly('Anc');
  Quietly('LibRoot');
  var Line: string;
  Box:= Question(Line);
  Check('qb.library.root.not.blocked', (Box <> 0) and not Line.Contains('Convert refused') and not Line.Contains('LibRoot.pas descends from'), Line);
  Check('order.blocking.text', (Box <> 0) and Line.Contains('Convert runs ancestors first: Anc.pas, Mid.pas, Leaf.pas, LibRoot.pas. Reorder the list and run?') and not Line.Contains('anyway'), Line);
  Reply(Box, 'No');
  Check('order.blocking.no.runs.nothing', (FEd.Status = CANCELLED) and not TFile.Exists(P('prj\Leaf.pas.BCK1')) and not TFile.Exists(P('prj\Mid.pas.BCK1')), FEd.Status);

  { an ancestor in no index: nothing to decide, only OK }
  FTab.Clear;
  Quietly('Orphan');
  Box:= Question(Line);
  Check('qb.unindexed.blocks', (Box <> 0) and Match(Line, 'Convert refused: an ancestor of a listed unit is not in the project index\..*Orphan\.pas descends from TJvVendorForm, whose unit is in no indexed project\..*\(\.dproj/\.dpr\), reindex') and
    not Line.Contains('anyway'), Line);
  Check('qb.ok.only', TGuiWin.Buttons(Box).Replace('&', '') = 'OK', TGuiWin.Buttons(Box));
  Reply(Box, 'OK');
  Check('qb.runs.nothing', not TFile.Exists(P('prj\Orphan.pas.BCK1')) and not Line.StartsWith('Converted') and (Box <> 0), FEd.Status);
end;

procedure TV311GuiInheritedOfferTest.Runs;
begin
  FTab.Clear;
  FTab.PickAnswer(P('prj\Desc.pas'), 'No');
  Quietly('Anc');
  var Line: string;
  var Box: HWND:= Question(Line);
  Reply(Box, if Planted('runno') then 'No' else 'Yes');
  if Box <> 0 then FEd.WaitStatus('^Converted |cancelled', SLOW_SEC);
  FEd.Idle;
  Check('order.yes.reordered', FTab.Listed = 'Anc.pas,Desc.pas', FTab.Listed);
  Check('order.yes.runs', FEd.Status.StartsWith('Converted ') and (TFile.Exists(P('prj\Anc.pas.BCK1')) or TFile.Exists(P('prj\Desc.pas.BCK1'))), FEd.Status);
end;

{ "No" when it was added does not free a unit from the question when it is converted. }
procedure TV311GuiInheritedOfferTest.AskedAgain;
begin
  FTab.Clear;
  FTab.PickAnswer(P('prj\Leaf.pas'), 'No');
  var Before: string:= Load(P('prj\Leaf.pas')) + Load(P('prj\Leaf.dfm'));
  var Line: string;
  var Box: HWND:= Question(Line);
  Check('c8.convert.block.asks', (Box <> 0) and Match(Line, 'Some units descend from an ancestor that is not converted yet and is not in the run:.*Leaf\.pas descends from.*which is not in the run.*Add .*Mid\.pas ahead of the units that need them and run\? No cancels the whole run\.'), Line);
  Reply(Box, if Planted('blockyes') then 'Yes' else 'No');
  if Planted('blockyes') then FEd.WaitStatus('^Converted ', STEP_SEC);
  Check('c8.convert.block.no.cancels', (FEd.Status = CANCELLED) and (Load(P('prj\Leaf.pas')) + Load(P('prj\Leaf.dfm')) = Before) and not TFile.Exists(P('prj\Leaf.pas.BCK1')) and
    not TFile.Exists(P('prj\Leaf.dfm.BCK1')) and (FTab.Listed = 'Leaf.pas'), FEd.Status + ' ' + FTab.Listed);
  Box:= Question(Line);
  Reply(Box, if Planted('blockno') then 'No' else 'Yes');
  if Box <> 0 then FEd.WaitStatus('^Converted |cancelled', SLOW_SEC);
  FEd.Idle;
  Check('c8.convert.block.yes.inserts', FTab.Listed.EndsWith('Mid.pas,Leaf.pas') and (Box <> 0), FTab.Listed);
end;

{ An engine that cannot convert inherited components: the note says so before the run. }
procedure TV311GuiInheritedOfferTest.OldEngine(const pBook, pDb: string);
begin
  if not Planted('newengine') then TGuiStage.Hide('inherited_instances');
  try
    FEd:= TGuiEditor.Create([pBook, '--project-db', pDb]);
    try
      FEd.Idle;
      FTab:= TConvertTab.Open(FEd);
      FTab.CheckAll;
      FTab.PickAnswer(P('prj\Desc.pas'), 'No');
      Quietly('Anc');
      var Line: string;
      Reply(Question(Line), 'No');
      var Notes: string:= JoinedColumn(FTab.Grid, COL_NOTE);
      Check('engine.refusal.note', Matches(Notes, 'Desc\.pas: 1 inherited instance\(s\) of a From type -- this engine refuses such a unit') = 1, Line + ' ' + Notes);
    finally
      FreeAndNil(FEd);
    end;
  finally
    TGuiStage.Hide('');
  end;
end;

procedure TV311GuiInheritedOfferTest.Drive;
begin
  WriteUnits;
  var Db: string:= TGuiStage.Project(P('prj'), FIX_PAS, FIX_DFM, NAMES);
  Check('fixture.index', TFile.Exists(Db));
  var Book: string:= Put('rules\Fix.rules', BOOK);
  OldEngine(Book, Db);
  if Planted('oldhere') then TGuiStage.Hide('inherited_instances');
  FEd:= TGuiEditor.Create([Book, '--project-db', Db]);
  try
    if not Check('main.window', FEd.Main <> 0) then Exit;
    FEd.Idle;
    FTab:= TConvertTab.Open(FEd);
    if not Check('tab.controls', FTab.Found, FTab.Text) then Exit;
    FTab.CheckAll;
    Offer;
    Chain;
    { the chain with Leaf first: after the run of Anc it would be another question }
    AskedAgain;
    { the units as they were }
    for var F: string in TDirectory.GetFiles(P('prj'), '*.BCK*') do TFile.Delete(F);
    WriteUnits;
    TGuiStage.Reindex(P('prj'));
    Runs;
  finally
    FreeAndNil(FEd);
  end;
end;

procedure TV311GuiInheritedOfferTest.V311InheritedOfferCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311InheritedOfferCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiInheritedOfferTest);

end.