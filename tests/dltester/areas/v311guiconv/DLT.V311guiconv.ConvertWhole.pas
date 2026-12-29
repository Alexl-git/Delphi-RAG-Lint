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
  [Category('v311guiconv')]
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
    function NeedsModal: Boolean; override;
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
  DLT.V311guiconv.LostClick,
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
  TGuiStage.Slow('any', CALL_MS);
  FTab.Pick(pUnit);
  Result:= Holding(FEd);
end;

{ A click on Convert while the window of the engine holds the editor. The notice is written when the whole operation has ended and lives only when the
  click fell into its last engine call, so the click comes again in every one. }
procedure TV311GuiConvertWholeTest.LostClick(const pUnit: string);
const
  QUIET_MS = 3_000;
begin
  var Click: TLostClick;
  var Aimed: Boolean:= Click.Aim(FEd.Main, FTab.ConvertButton);
  var Window: HWND:= AddSlowly(pUnit);
  var Off: Boolean:= not IsWindowEnabled(FEd.Main);
  var Lands: Boolean:= Click.Lands;
  var Presses: Integer:= 0;
  var Last: UInt64:= GetTickCount64;
  FEd.Wait(SLOW_SEC,
    function: Boolean
    begin
      if FEd.WaitCls(CLS_WAIT, 0) <> 0 then
      begin
        Last:= GetTickCount64;
        if not Planted('noclick') and Click.Press then Inc(Presses);
      end
      else if FEd.Engines > 0 then Last:= GetTickCount64;
      Result:= GetTickCount64 - Last > QUIET_MS;
    end);
  TGuiStage.Slow('none', 0);
  FEd.Idle;
  Check('n1.click.under.progress', Aimed and (Window <> 0) and Off and Lands and (Presses > 0),
    Format('detour=%s window=%x editor off=%s lands=%s presses=%d', [BoolToStr(Aimed, True), Window, BoolToStr(Off, True), BoolToStr(Lands, True), Presses]));
  if Planted('clickruns') then FTab.Run;
  var Line: string:= FEd.WaitStatus('NOT started', ABSENT_SEC);
  Check('n1.lost.click.reported', Match(Line, 'Convert was NOT started: it was clicked while the editor was busy \(.+\)\. Click Convert again\.$'), Line);
  Check('n1.lost.click.no.run', not TConvertTab.InProgress(Line) and not Line.Contains('Convert refused') and not TFile.Exists(pUnit + '.BCK1'), Line);
end;

procedure TV311GuiConvertWholeTest.PostedCommands(const pUnit: string);
begin
  FTab.Clear;
  if not Planted('noadd') then TGuiWin.Click(FTab.AddButton);
  var Dialog: HWND:= FEd.WaitCls(CLS_DIALOG, STEP_SEC);
  Check('add.dialog', Dialog <> 0, FEd.Forms);
  { the same command again while its dialog is up }
  PostMessage(GetParent(FTab.AddButton), WM_COMMAND, 0, LPARAM(FTab.AddButton));
  TGuiWin.Pause(ABSENT_SEC * 500);
  if Planted('closed') then
  begin
    TGuiWin.Click(TGuiWin.Button(Dialog, 'Cancel'));
    FEd.WaitGone(Dialog, STEP_SEC);
  end;
  Check('add.reentrant.not.nested', OpenDialogs(FEd) = 1, Format('dialogs: %d', [OpenDialogs(FEd)]));
  { away with it: the editor reports that refusal too, and its report must not stand for the next one }
  if Dialog <> 0 then
  begin
    TGuiWin.Click(TGuiWin.Button(Dialog, 'Cancel'));
    FEd.WaitGone(Dialog, STEP_SEC);
    FEd.Idle;
    TGuiWin.Click(FTab.AddButton);
  end;
  TGuiStage.Slow('any', CALL_MS);
  FEd.OpenFrom(pUnit);
  if Planted('toolate') then FEd.Idle(SLOW_SEC);
  var Window: HWND:= Holding(FEd);
  if not Check('n7.posted.under.progress', (Window <> 0) and not IsWindowEnabled(FEd.Main), Format('window=%x editor off=%s %s', [Window, BoolToStr(not IsWindowEnabled(FEd.Main), True), FEd.Forms])) then
  begin
    { the steps after this one start from an idle editor }
    TGuiStage.Slow('none', 0);
    FEd.Idle;
    FTab.Clear;
    Exit;
  end;
  if not Planted('nopost') then
  begin
    PostMessage(GetParent(FTab.AddButton), WM_COMMAND, 0, LPARAM(FTab.AddButton));
    PostMessage(GetParent(FTab.ConvertButton), WM_COMMAND, 0, LPARAM(FTab.ConvertButton));
    TGuiWin.Click(FTab.DeleteButton);
  end;
  TGuiWin.Pause(ABSENT_SEC * 500);
  TGuiStage.Slow('none', 0);
  if Planted('laterun') then
  begin
    FEd.Idle;
    FTab.Run;
    FTab.Clear;
    TGuiWin.Click(FTab.AddButton);
    FEd.WaitCls(CLS_DIALOG, STEP_SEC);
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
  Check('n7.refusal.reported', Match(Line, 'Add was NOT run: it was clicked while the editor was busy \((?!a file or folder dialog).+\)\. Click it again\.$'), Line);
  { and the same button works now }
  if not Planted('nodelete') then FTab.DeleteFirst;
  Check('n7.idle.delete.runs', FTab.Listed = '', FTab.Listed);
  FTab.Clear;
end;

{ The path the file dialog gets; the planted fault is another way to write it, which the list does not show. }
function Named(const pUnit: string): string;
begin
  Result:= if TGuiWin.Planted('otherpath') then pUnit.Replace('\prj\', '\prj\..\prj\') else pUnit;
end;

procedure TV311GuiConvertWholeTest.Refused(const pUnit: string);
begin
  var Why: string:= FTab.Add(Named(pUnit));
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
  var Why: string:= FTab.Add(Named(pUnit));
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
  if Planted('binaryform') then TFile.WriteAllText(P('prj\FixUnit.dfm'), 'TPF0');
  Check('convert.dfm.still.text', Load(P('prj\FixUnit.dfm')).StartsWith('object '));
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

function TV311GuiConvertWholeTest.NeedsModal: Boolean;
begin
  Result:= True;
end;

procedure TV311GuiConvertWholeTest.Drive;
begin
  var Db: string:= TGuiStage.Project(P('prj'), FIX_PAS, FIX_DFM);
  Check('fixture.index', TFile.Exists(Db));
  var Loose: string:= Put('prj\Loose.pas', LOOSE);
  var Pas: string:= P('prj\FixUnit.pas');
  if Planted('twobooks') then Put('rules\Other.rules', BOOK);
  TGuiEditor.SharesAtoms:= True; // env.vcl.atoms looks for the names of the editor
  FEd:= TGuiEditor.Create([Put('rules\Fix.rules', BOOK), '--project-db', Db]);
  TGuiEditor.SharesAtoms:= False;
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
    Refused(if Planted('indexed') then Pas else Loose);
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