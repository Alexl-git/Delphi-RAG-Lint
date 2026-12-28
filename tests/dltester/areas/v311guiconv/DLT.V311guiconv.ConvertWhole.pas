unit DLT.V311guiconv.ConvertWhole;

/// <summary>One conversion on the tab Convert from the first click to the report: a click or a command while the engine works is refused and named, a unit outside the project is refused, and the project can be indexed again.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-convert-tab.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  Winapi.Windows,
  DUnitX.TestFramework,
  DLT.V311guiconv.ConvertTab,
  DLT.V311guiconv.Editor;

type
  /// <summary>One conversion on the tab Convert from the first click to the report: a click or a command while the engine works is refused and named, a unit outside the project is refused, and the project can be indexed again.</summary>
  [TestFixture]
  TV311GuiConvertWholeTest = class(TGuiFixture)
  strict private
    FEd: TGuiEditor;
    FTab: TConvertTab;
    function AddSlowly(const pUnit: string): HWND;
    procedure Convert(const pUnit: string);
    procedure LostClick(const pUnit: string);
    procedure PostedCommands(const pUnit: string);
    procedure Refused(const pUnit: string);
    procedure Reindex(const pProject, pDb: string);
  protected
    /// <summary>The steps of the driver.</summary>
    procedure Drive; override;
  public
    /// <summary>Reports one check of the run.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311ConvertWholeCheck(const pId: string);
  end;

implementation

uses
  Winapi.Messages,
  System.IOUtils,
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  CHECKS: array[0..34] of string = (
    'fixture.index', 'main.window', 'env.vcl.atoms', 'menu.convert', 'tab.controls', 'books.listed', 'add.dialog', 'n1.click.under.progress',
    'n1.lost.click.reported', 'n1.lost.click.no.run', 'add.reentrant.not.nested', 'n7.posted.under.progress', 'n7.add.not.run', 'n7.convert.not.run',
    'n7.delete.not.run', 'n7.refusal.reported', 'n7.idle.delete.runs', 'loose.added', 'unindexed.refused', 'unindexed.no.backup', 'sources.deleted',
    'fixunit.added', 'run.locks.file.menu', 'run.progress.status', 'run.unlocks.file.menu', 'convert.converted', 'convert.summary',
    'convert.grid.dfm.backup', 'convert.pas.changed', 'convert.bck1', 'convert.dfm.still.text', 'convert.report', 'convert.report.content',
    'reindex.status', 'reindex.refused.no.project.file');

const
  COL_STATUS = 2;
  COL_BACKUP = 5;
  COL_BACKUP_DFM = 6;
  BOOK = '#convert Vcl.StdCtrls.TLabel -> Vcl.StdCtrls.TStaticText, Vcl.StdCtrls'#13#10'#link Caption <- Caption'#13#10'#link Left <- Left'#13#10'#link Top <- Top'#13#10;
  LOOSE = 'unit Loose;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  CALL_MS = 8_000; // each engine call lasts long enough for the window of the engine and a click under it
  LOCKED: array[0..4] of string = ('File|Save', 'File|Save As...', 'File|Curate...', 'File|Open...', 'Conversion|Reindex project');

{ Which of the menu items can be used, as digits. }
function MenuState(pEd: TGuiEditor): string;
begin
  Result:= '';
  for var Item: string in LOCKED do Result:= Result + (if TGuiWin.MenuEnabled(pEd.Main, Item) then '1' else '0');
end;

{ The Open dialogs that are up. }
function OpenDialogs(pEd: TGuiEditor): Integer;
begin
  Result:= 0;
  for var H: HWND in TGuiWin.Tops(pEd.Pid) do
    if (TGuiWin.Cls(H) = CLS_DIALOG) and (TGuiWin.Find(H, 'Edit') <> nil) then Inc(Result);
end;

{ The window of the engine, once it is up and holds the editor; 0 = it did not come. }
function Holding(pEd: TGuiEditor): HWND;
begin
  Result:= pEd.WaitCls(CLS_WAIT, STEP_SEC);
  pEd.Wait(ABSENT_SEC,
    function: Boolean
    begin
      Result:= not IsWindowEnabled(pEd.Main);
    end);
end;

{ Adds the unit with slow engine calls. }
function TV311GuiConvertWholeTest.AddSlowly(const pUnit: string): HWND;
begin
  if not Planted('fast') then TGuiStage.Slow('any', CALL_MS);
  FTab.Pick(pUnit);
  Result:= Holding(FEd);
end;

procedure TV311GuiConvertWholeTest.LostClick(const pUnit: string);
begin
  { Windows drops a click on a window that is switched off and tells its form; the mouse stands on the button }
  var Window: HWND:= AddSlowly(pUnit);
  { the mouse of a hidden desktop cannot be moved, so the editor is moved until its button lies under the mouse }
  var Mouse: TPoint;
  var Known: Boolean:= GetCursorPos(Mouse);
  var Why: DWORD:= GetLastError;
  var R: TRect:= TGuiWin.Rect(FTab.ConvertButton);
  var Whole: TRect:= TGuiWin.Rect(FEd.Main);
  if Known then SetWindowPos(FEd.Main, 0, Whole.Left + Mouse.X - R.CenterPoint.X, Whole.Top + Mouse.Y - R.CenterPoint.Y, 0, 0, SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE or SWP_ASYNCWINDOWPOS);
  Known:= Known and FEd.Wait(ABSENT_SEC,
    function: Boolean
    begin
      Result:= TGuiWin.Rect(FTab.ConvertButton).Contains(Mouse);
    end);
  Check('n1.click.under.progress', (Window <> 0) and not IsWindowEnabled(FEd.Main) and Known,
    Format('window=%x mouse on the button=%s mouse=%d,%d error=%d', [Window, BoolToStr(Known, True), Mouse.X, Mouse.Y, Why]));
  if (Window <> 0) and not Planted('noclick') then
    while FEd.WaitCls(CLS_WAIT, 1) <> 0 do
    begin
      { every call until the end of the work: the message counts when the last one ends }
      PostMessage(FEd.Main, WM_SETCURSOR, FTab.ConvertButton, MakeLParam(HTERROR and $FFFF, WM_LBUTTONDOWN));
      Sleep(ABSENT_SEC * 100);
    end;
  TGuiStage.Slow('none', 0);
  FEd.Idle;
  var Line: string:= FEd.WaitStatus('NOT started', ABSENT_SEC);
  Check('n1.lost.click.reported', Match(Line, 'Convert was NOT started: it was clicked while the editor was busy \(.+\)\. Click Convert again\.$'), Line);
  if Planted('realclick') then FTab.Run;
  Check('n1.lost.click.no.run', not TConvertTab.InProgress(FEd.Status) and not FEd.Status.Contains('Convert refused') and not FEd.Status.StartsWith('Converted') and not TFile.Exists(pUnit + '.BCK1'), FEd.Status);
end;

procedure TV311GuiConvertWholeTest.PostedCommands(const pUnit: string);
begin
  FTab.Clear;
  TGuiWin.Click(FTab.AddButton);
  var Dialog: HWND:= FEd.WaitCls(CLS_DIALOG, STEP_SEC);
  Check('add.dialog', Dialog <> 0, FEd.Forms);
  { the same command again while its dialog is up }
  PostMessage(GetParent(FTab.AddButton), WM_COMMAND, 0, LPARAM(FTab.AddButton));
  Sleep(ABSENT_SEC * 500);
  Check('add.reentrant.not.nested', OpenDialogs(FEd) = 1, Format('dialogs: %d', [OpenDialogs(FEd)]));
  if not Planted('fast') then TGuiStage.Slow('any', CALL_MS);
  FEd.OpenFrom(pUnit);
  var Window: HWND:= Holding(FEd);
  if not Check('n7.posted.under.progress', (Window <> 0) and not IsWindowEnabled(FEd.Main), FEd.Forms) then Exit;
  if not Planted('nopost') then
  begin
    PostMessage(GetParent(FTab.AddButton), WM_COMMAND, 0, LPARAM(FTab.AddButton));
    PostMessage(GetParent(FTab.ConvertButton), WM_COMMAND, 0, LPARAM(FTab.ConvertButton));
    TGuiWin.Click(FTab.DeleteButton);
  end;
  Sleep(ABSENT_SEC * 500);
  TGuiStage.Slow('none', 0);
  if Planted('laterun') then
  begin
    FEd.Idle;
    FTab.Run;
    FTab.Clear;
    TGuiWin.Click(FTab.AddButton);
  end;
  var Opened: string:= '';
  FEd.Wait(STEP_SEC,
    function: Boolean
    begin
      if (FEd.WaitCls(CLS_DIALOG, 0) <> 0) or (FEd.WaitCls(CLS_MESSAGE, 0) <> 0) then Opened:= FEd.Forms;
      Result:= (Opened <> '') or (FEd.WaitCls(CLS_WAIT, 0) = 0);
    end);
  Check('n7.add.not.run', Opened = '', Opened);
  if Opened <> '' then TGuiWin.Click(TGuiWin.Button(FEd.WaitCls(CLS_DIALOG, ABSENT_SEC), 'Cancel'));
  FEd.Idle;
  var Line: string:= FEd.WaitStatus('NOT run', ABSENT_SEC);
  Check('n7.convert.not.run', not Line.Contains('Convert refused') and not Line.StartsWith('Converted') and not TFile.Exists(pUnit + '.BCK1'), Line);
  Check('n7.delete.not.run', FTab.Listed = 'FixUnit.pas', FTab.Listed);
  Check('n7.refusal.reported', Match(Line, 'Add was NOT run: it was clicked while the editor was busy \(.+\)\. Click it again\.$'), Line);
  { and the same button works now }
  if not Planted('nodelete') then FTab.DeleteFirst;
  Check('n7.idle.delete.runs', FTab.Listed = '', FTab.Listed);
  FTab.Clear;
end;

procedure TV311GuiConvertWholeTest.Refused(const pUnit: string);
begin
  var Why: string:= FTab.Add(pUnit);
  Check('loose.added', Why = '', Why);
  if Planted('nodelete') then FTab.Add(P('prj\FixUnit.pas'));
  var Line: string:= FTab.Run;
  FEd.Idle;
  Check('unindexed.refused', Line.StartsWith('[!] Convert refused') and Line.Contains('Loose.pas'), Line);
  Check('unindexed.no.backup', not TFile.Exists(pUnit + '.BCK1'));
  FTab.DeleteFirst;
  Check('sources.deleted', FTab.Listed = '', FTab.Listed);
  FTab.Clear;
end;

procedure TV311GuiConvertWholeTest.Convert(const pUnit: string);
begin
  var Why: string:= FTab.Add(pUnit);
  Check('fixunit.added', Why = '', Why);
  if Planted('notext') then FTab.Clear;
  TGuiStage.Slow('convert-apply', CALL_MS);
  TGuiWin.Click(FTab.ConvertButton);
  var Line: string:= FEd.WaitStatus('^Unit 1 of 1: ', if Planted('notext') then ABSENT_SEC else STEP_SEC);
  Check('run.locks.file.menu', TConvertTab.InProgress(Line) and (MenuState(FEd) = '00010'), MenuState(FEd) + ' ' + Line);
  Line:= FEd.WaitStatus('^Unit 1 of 1: .*: applying \(', if Planted('notext') then ABSENT_SEC else STEP_SEC);
  Check('run.progress.status', Match(Line, '^Unit 1 of 1: FixUnit -- book 1 of 1 Fix: applying \(\d+:\d\d, total \d+:\d\d\)$'), Line);
  if Planted('early') then Line:= MenuState(FEd);
  FEd.WaitStatus('^(Converted|\[!\]) ', SLOW_SEC);
  FEd.Idle;
  TGuiStage.Slow('none', 0);
  Check('run.unlocks.file.menu', (if Planted('early') then Line else MenuState(FEd)) = '11111', MenuState(FEd));
  Check('convert.converted', JoinedColumn(FTab.Grid, COL_STATUS).Contains('converted'), JoinedColumn(FTab.Grid, COL_STATUS));
  Check('convert.summary', Match(FEd.Status, '^Converted 1 of 1 unit x book pair\(s\); 0 failed and were restored\..*Report: '), FEd.Status);
  Check('convert.grid.dfm.backup', (JoinedColumn(FTab.Grid, COL_BACKUP) = 'FixUnit.pas.BCK1') and (JoinedColumn(FTab.Grid, COL_BACKUP_DFM) = 'FixUnit.dfm.BCK1'), JoinedColumn(FTab.Grid, COL_BACKUP) + ' ' + JoinedColumn(FTab.Grid, COL_BACKUP_DFM));
  Check('convert.pas.changed', Load(pUnit).Contains('TStaticText'), Flat(Load(pUnit)));
  Check('convert.bck1', TFile.Exists(P('prj\FixUnit.dfm.BCK1')) and Load(pUnit + '.BCK1').Contains('TLabel'));
  { a form file of the binary kind converts without a word and fails when the form is loaded }
  Check('convert.dfm.still.text', Load(P('prj\FixUnit.dfm')).StartsWith('object ') and not Planted('notext'));
  var Reports: TArray<string>:= TDirectory.GetFiles(P('rules'), 'convert-run-*.txt');
  Check('convert.report', Length(Reports) = 1, string.Join(' ', Reports));
  var Text: string:= if Reports = nil then '' else Load(Reports[0]);
  Check('convert.report.content', not Text.StartsWith(#$EF#$BB#$BF) and not Text.StartsWith(#$FEFF) and Text.Contains('FixUnit.dfm.BCK1') and Text.Contains('Final reindex'#9'ok') and Text.Contains('Run'#9'completed'), Flat(Text));
end;

procedure TV311GuiConvertWholeTest.Reindex(const pProject, pDb: string);
const
  OUTCOME = '^(Reindexed |Reindex of |\[!\] )';
begin
  var Gone: string:= pProject + '.off';
  if Planted('swapped') then TFile.Move(pProject, Gone);
  var Invoked: Boolean:= FEd.Menu('Conversion|Reindex project');
  FEd.WaitStatus(OUTCOME, STEP_SEC);
  FEd.Idle;
  Check('reindex.status', Invoked and Match(FEd.Status, '^Reindexed Fix\.dproj \(Fix\.sqlite\): \d+ file\(s\) in the index, compile closure \d+ \(\d+:\d\d\)$'), FEd.Status);
  if Planted('swapped') then TFile.Move(Gone, pProject) else TFile.Move(pProject, Gone);
  FEd.Menu('Conversion|Reindex project');
  FEd.WaitStatus('^\[!\] ', if Planted('swapped') then ABSENT_SEC else STEP_SEC);
  FEd.Idle;
  Check('reindex.refused.no.project.file', FEd.Status = Format('[!] Reindex refused: the project index %s has no project file on disk -- expected %s.', [pDb, pProject]), FEd.Status);
end;

procedure TV311GuiConvertWholeTest.Drive;
begin
  var Db: string:= TGuiStage.Project(P('prj'), FIX_PAS, FIX_DFM);
  Check('fixture.index', TFile.Exists(Db));
  var Loose: string:= Put('prj\Loose.pas', LOOSE);
  var Pas: string:= P('prj\FixUnit.pas');
  FEd:= TGuiEditor.Create([Put('rules\Fix.rules', BOOK), '--project-db', Db]);
  try
    if not Check('main.window', FEd.Main <> 0) then Exit;
    { without its two atoms no control finds itself and every button is dead }
    var Suffix: string:= if Planted('atom') then 'X' else '';
    var Control: ATOM:= GlobalFindAtom(PChar(Format('ControlOfs%.8X%.8X%s', [GetWindowLongPtr(FEd.Main, GWLP_HINSTANCE), GetWindowThreadProcessId(FEd.Main, nil), Suffix])));
    var Window: ATOM:= GlobalFindAtom(PChar(Format('Delphi%.8X%s', [FEd.Pid, Suffix])));
    Check('env.vcl.atoms', (Control <> 0) and (Window <> 0), Format('control=%d window=%d', [Control, Window]));
    FEd.Idle;
    FTab:= TConvertTab.Open(FEd);
    if Planted('othertab') then FEd.ShowTab('Classes');
    Check('menu.convert', FEd.TabUp('Convert'));
    if not Check('tab.controls', FTab.Found, FTab.Text) then Exit;
    Check('books.listed', string.Join('|', TGuiWin.ListTexts(FTab.Books)).StartsWith('Fix.rules'), string.Join('|', TGuiWin.ListTexts(FTab.Books)));
    FTab.CheckAll;
    LostClick(Pas);
    PostedCommands(Pas);
    Refused(Loose);
    Convert(Pas);
    Reindex(P('prj\Fix.dproj'), Db);
  finally
    FreeAndNil(FEd);
  end;
end;

procedure TV311GuiConvertWholeTest.V311ConvertWholeCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311ConvertWholeCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiConvertWholeTest);

end.