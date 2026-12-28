unit DLT.V311guiconv.RuleChains;

/// <summary>Rule chains: a book that converts A to B and B to C is marked and offered once on Save; Split and Merge write what they say; closing never asks.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-rule-chains.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V311guiconv.Editor;

type
  /// <summary>Rule chains: a book that converts A to B and B to C is marked and offered once on Save; Split and Merge write what they say; closing never asks.</summary>
  [TestFixture]
  [Category('v311guiconv')]
  TV311GuiRuleChainsTest = class(TGuiFixture)
  strict private
    procedure CloseDirty(pEd: TGuiEditor);
    procedure FirstSaves(pEd: TGuiEditor);
    procedure Merge(pEd: TGuiEditor);
    procedure NoChain(const pDb: string);
    procedure Split(pEd: TGuiEditor);
  protected
    /// <summary>The steps of the driver.</summary>
    procedure Drive; override;
    function NeedsModal: Boolean; override;
  public
    /// <summary>Reports one check of the run.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311RuleChainsCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  CHECKS: array[0..26] of string = (
    'main.window', 'save1.invoke', 'save1.status.chains', 'save1.dialog', 'save1.dialog.row', 'save1.dialog.buttons', 'save1.keep', 'save2.no.dialog',
    'double.one.dialog', 'double.refused', 'menu.invoke', 'menu.reopens', 'split.click', 'split.stage.file', 'split.source', 'split.status',
    'split.convert.tab', 'merge.open', 'merge.save.dialog', 'merge.click', 'merge.raw', 'merge.title.dirty', 'merge.save.no.dialog', 'close.no.dialog',
    'proof.status.chains.absent', 'proof.dialog.absent', 'proof.dialog.row.absent');

  CAPTION = 'Rule chains';
  PLAIN = '#depth 2'#13#10'#convert Bde.DBTables.TTable -> FireDAC.Comp.Client.TFDTable'#13#10'#link TableName <- TableName'#13#10;
  CHAIN = PLAIN + '#convert FireDAC.Comp.Client.TFDTable -> FireDAC.Comp.Client.TFDMemTable'#13#10'#link Name <- Name'#13#10;
  THREE = CHAIN + '#convert FireDAC.Comp.Client.TFDMemTable -> FireDAC.Comp.Client.TFDQuery'#13#10'#link Name <- Name'#13#10;
  STAGE2 = '#depth 2'#13#10'#convert FireDAC.Comp.Client.TFDTable -> FireDAC.Comp.Client.TFDMemTable'#13#10'#link Name <- Name'#13#10;
  CHAIN_ROW = 'chain Bde.DBTables.TTable -> FireDAC.Comp.Client.TFDTable -> FireDAC.Comp.Client.TFDMemTable';
  MERGED_HEAD = '#convert Bde\.DBTables\.TTable -> FireDAC\.Comp\.Client\.TFDMemTable\r?\n#note chain merge:[^\r\n]*1 dropped[^\r\n]*\r?\n' +
    '#note chain merge: dropped #link TableName <- TableName because [^\r\n]*\r?\n#ignore TableName\r?\n';
  MERGED_TAIL = '#convert FireDAC\.Comp\.Client\.TFDTable -> FireDAC\.Comp\.Client\.TFDMemTable\r?\n#link Name <- Name';

function Rows(pDialog: HWND): TArray<string>;
begin
  Result:= TGuiWin.Column(TGuiWin.First(TGuiWin.Find(pDialog, 'TListView')), 0);
end;

{ The dialog when it is up now, else 0. }
function Up(pEd: TGuiEditor): HWND;
begin
  Result:= 0;
  for var H: HWND in TGuiWin.Tops(pEd.Pid) do
    if TGuiWin.Txt(H) = CAPTION then Result:= H;
end;

{ Presses a button of the dialog; True = it closed. }
function Press(pEd: TGuiEditor; pDialog: HWND; const pButton: string): Boolean;
begin
  TGuiWin.Click(TGuiWin.Button(pDialog, pButton));
  Result:= (pDialog <> 0) and pEd.WaitGone(pDialog, STEP_SEC);
end;

{ File > Save until it has a status line or the dialog is up. }
function Save(pEd: TGuiEditor): Boolean;
begin
  var Since: UInt64:= GetTickCount64;
  Result:= pEd.Menu('File|Save');
  pEd.Wait(SLOW_SEC,
    function: Boolean
    begin
      Result:= (Up(pEd) <> 0) or ((TGuiStage.Calls(Since) <> nil) and pEd.StatusIs('^(\[!\] )?Saved ') and (pEd.WaitCls(CLS_WAIT, 0) = 0) and (pEd.Engines = 0));
    end);
end;

function OpenBook(pEd: TGuiEditor; const pPath: string): string;
begin
  pEd.Menu('File|Open...');
  Result:= pEd.OpenFrom(pPath);
  pEd.WaitStatus(ExtractFileName(pPath).Replace('.', '\.'), STEP_SEC);
  pEd.Idle;
end;

procedure TV311GuiRuleChainsTest.FirstSaves(pEd: TGuiEditor);
begin
  Check('save1.invoke', Save(pEd));
  var Dialog: HWND:= pEd.WaitCaption(CAPTION, STEP_SEC);
  Check('save1.status.chains', pEd.StatusIs('Rule chains: 1 chain -- see marked rules'), pEd.Status);
  Check('save1.dialog', Dialog <> 0, pEd.Forms);
  var List: TArray<string>:= Rows(Dialog);
  Check('save1.dialog.row', (Length(List) = 1) and List[0].StartsWith(CHAIN_ROW), string.Join(' | ', List));
  Check('save1.dialog.buttons', IsWindowEnabled(TGuiWin.Button(Dialog, 'Merge')) and IsWindowEnabled(TGuiWin.Button(Dialog, 'Split')) and (TGuiWin.Button(Dialog, 'Keep') <> 0), TGuiWin.Buttons(Dialog));
  Check('save1.keep', Press(pEd, Dialog, if Planted('nokeep') then 'NoButton' else 'Keep'), pEd.Forms);
  pEd.Idle;
  { it asks once for a book }
  if Planted('newbook') then OpenBook(pEd, Put('copy\Other.rules', CHAIN));
  Save(pEd);
  Dialog:= pEd.WaitCaption(CAPTION, ABSENT_SEC);
  Check('save2.no.dialog', pEd.StatusIs('^Saved ') and (Dialog = 0), pEd.Status + ' ' + pEd.Forms);
  if Dialog <> 0 then Press(pEd, Dialog, 'Keep');
  pEd.Idle;

  { two commands at once: the loop of the first dialog gets the second }
  pEd.Menu('Conversion|Rule chains...');
  var Again: Boolean:= not Planted('once') and pEd.Menu('Conversion|Rule chains...');
  Dialog:= pEd.WaitCaption(CAPTION, STEP_SEC);
  TGuiWin.Pause(ABSENT_SEC * 500);
  var Off: Boolean:= not IsWindowEnabled(pEd.Main);
  var Count: Integer:= 0;
  for var H: HWND in TGuiWin.Tops(pEd.Pid) do
    if (TGuiWin.Txt(H) = CAPTION) or MatchText(TGuiWin.Cls(H), [CLS_DIALOG, CLS_MESSAGE]) then Inc(Count);
  Check('double.one.dialog', (Dialog <> 0) and (Count = 1), pEd.Forms);
  Press(pEd, Dialog, 'Keep');
  var Line: string:= pEd.WaitStatus('NOT run', ABSENT_SEC * 5);
  TGuiWin.Pause(ABSENT_SEC * 300);
  Check('double.refused', Match(Line, 'NOT run: it was clicked while the editor was busy \(Rule chains\)') and (Up(pEd) = 0), Format('posted again=%s editor off=%s %s %s', [BoolToStr(Again, True), BoolToStr(Off, True), Line, pEd.Forms]));
  pEd.Idle;
end;

procedure TV311GuiRuleChainsTest.Split(pEd: TGuiEditor);
begin
  Check('menu.invoke', pEd.Menu('Conversion|Rule chains...'));
  var Dialog: HWND:= pEd.WaitCaption(CAPTION, STEP_SEC);
  Check('menu.reopens', (Dialog <> 0) and (Length(Rows(Dialog)) = 1), pEd.Forms);
  var Backups: Integer:= Length(TDirectory.GetFiles(P('books'), 'Chain.rules.bak*'));
  for var F: string in TDirectory.GetFiles(P('books'), 'Chain.rules.bak*') do TFile.Delete(F);
  Check('split.click', Press(pEd, Dialog, if Planted('nosplit') then 'Keep' else 'Split') and (Backups >= 0), pEd.Forms);
  pEd.WaitStatus('^(Split|Nothing to split|Wrote)', if Planted('nosplit') then ABSENT_SEC else SLOW_SEC);
  pEd.Idle;
  var Line: string:= pEd.Status;
  Check('split.stage.file', Load(P('books\Chain.stage2.rules')) = STAGE2, Flat(Load(P('books\Chain.stage2.rules'))));
  Backups:= Length(TDirectory.GetFiles(P('books'), 'Chain.rules.bak*'));
  Check('split.source', not Load(P('books\Chain.rules')).Contains('TFDMemTable') and (Backups > 0), Format('backups=%d ', [Backups]) + Flat(Load(P('books\Chain.rules'))));
  Check('split.status', Line.StartsWith('Split 1 block(s) into Chain.stage2.rules -- convert with Chain.rules first, then Chain.stage2.rules'), Line);

  pEd.ShowTab('Convert');
  pEd.Idle;
  var Books: string:= '';
  for var H: HWND in TGuiWin.FindShown(pEd.Main, 'TCheckListBox') do Books:= Books + string.Join(' | ', TGuiWin.ListTexts(H));
  Check('split.convert.tab', Match(Books, '(^|[\\\s])Chain\.rules\b.*Chain\.stage2\.rules'), Books);
end;

procedure TV311GuiRuleChainsTest.Merge(pEd: TGuiEditor);
begin
  var Why: string:= OpenBook(pEd, Put('merge\Merge.rules', if Planted('nochain') then PLAIN else CHAIN));
  Check('merge.open', (Why = '') and pEd.StatusIs('Merge\.rules'), Why + ' ' + pEd.Status);
  Save(pEd);
  var Dialog: HWND:= pEd.WaitCaption(CAPTION, STEP_SEC);
  Check('merge.save.dialog', (Dialog <> 0) and (Length(Rows(Dialog)) = 1), pEd.Forms);
  var Closed: Boolean:= Press(pEd, Dialog, 'Merge');
  var Line: string:= pEd.WaitStatus('^(Merged.*then Save|Nothing merged)', if Closed then SLOW_SEC else ABSENT_SEC);
  Check('merge.click', Closed and Line.StartsWith('Merged 1 chain') and Line.Contains('dropped 1 line(s) the later stage does not map: #link TableName <- TableName'), Line);
  pEd.Idle;
  var Raw: string:= pEd.Raw;
  Check('merge.raw', Match(Raw, MERGED_HEAD) and not Match(Raw, '^#link TableName') and (Matches(Raw, '#convert Bde\.DBTables\.TTable') = 1) and (Matches(Raw, '#link Name <- Name') = 1) and
    Match(Raw, MERGED_TAIL), Flat(Raw));
  { a changed book shows in the question of File > New }
  pEd.Menu('File|New');
  Why:= pEd.Answer('Cancel', ABSENT_SEC * 5);
  Check('merge.title.dirty', Why = '', Why);
  Save(pEd);
  Dialog:= pEd.WaitCaption(CAPTION, ABSENT_SEC);
  if Planted('savedialog') then
  begin
    pEd.Menu('Conversion|Rule chains...');
    Dialog:= pEd.WaitCls(CLS_MESSAGE, ABSENT_SEC);
  end;
  Check('merge.save.no.dialog', pEd.StatusIs('^Saved Merge\.rules') and not pEd.StatusIs('Rule chains:') and (Dialog = 0), pEd.Status + ' ' + pEd.Forms);
  if Dialog <> 0 then Press(pEd, Dialog, 'Keep');
  pEd.Idle;
end;

procedure TV311GuiRuleChainsTest.CloseDirty(pEd: TGuiEditor);
begin
  { three stages: one merge leaves a chain in a changed book }
  var Book: string:= Put('close\Close.rules', THREE);
  OpenBook(pEd, Book);
  pEd.Menu('Conversion|Rule chains...');
  Press(pEd, pEd.WaitCaption(CAPTION, STEP_SEC), if Planted('nomerge') then 'Keep' else 'Merge');
  pEd.WaitStatus('^(Merged|Nothing merged)', ABSENT_SEC * 10);
  pEd.Idle;
  pEd.Menu('File|Exit');
  var Why: string:= pEd.Answer('Yes', ABSENT_SEC * 10);
  var Seen: Boolean:= False;
  pEd.Wait(SLOW_SEC,
    function: Boolean
    begin
      Seen:= Seen or (Up(pEd) <> 0);
      Result:= Seen or (Why <> '') or pEd.Ended(0);
    end);
  Check('close.no.dialog', (Why = '') and not Seen and pEd.Ended(0) and Match(Load(Book), '#convert Bde\.DBTables\.TTable -> FireDAC\.Comp\.Client\.TFDQuery'), Why + ' ' + Flat(Load(Book)));
end;

procedure TV311GuiRuleChainsTest.NoChain(const pDb: string);
begin
  var Ed: TGuiEditor:= TGuiEditor.Create([Put('plain\Plain.rules', if Planted('chainthere') then CHAIN else PLAIN), '--project-db', pDb]);
  try
    Ed.Idle;
    Save(Ed);
    var Dialog: HWND:= Ed.WaitCaption(CAPTION, ABSENT_SEC);
    Check('proof.status.chains.absent', Ed.StatusIs('^Saved ') and not Ed.StatusIs('Rule chains: '), Ed.Status);
    Check('proof.dialog.absent', Dialog = 0, Ed.Forms);
    Check('proof.dialog.row.absent', Length(Rows(Dialog)) <> 1, string.Join(' | ', Rows(Dialog)));
  finally
    Ed.Free;
  end;
end;

function TV311GuiRuleChainsTest.NeedsModal: Boolean;
begin
  Result:= True;
end;

procedure TV311GuiRuleChainsTest.Drive;
begin
  var Db: string:= TGuiStage.Project(P('prj'), FIX_PAS, FIX_DFM);
  var Ed: TGuiEditor:= TGuiEditor.Create([Put('books\Chain.rules', CHAIN), '--project-db', Db]);
  try
    if Check('main.window', Ed.Main <> 0) then
    begin
      Ed.Idle;
      FirstSaves(Ed);
      Split(Ed);
      Merge(Ed);
      CloseDirty(Ed);
    end;
  finally
    Ed.Free;
  end;
  NoChain(Db);
end;

procedure TV311GuiRuleChainsTest.V311RuleChainsCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311RuleChainsCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiRuleChainsTest);

end.