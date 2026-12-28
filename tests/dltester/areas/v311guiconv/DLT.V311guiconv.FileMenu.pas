unit DLT.V311guiconv.FileMenu;

/// <summary>File > New, Save, Save As and Exit: the question before changes are lost, and no command that runs under an open file dialog.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-file-menu.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V311guiconv.Editor;

type
  /// <summary>File > New, Save, Save As and Exit: the question before changes are lost, and no command that runs under an open file dialog.</summary>
  [TestFixture]
  [Category('v311guiconv')]
  TV311GuiFileMenuTest = class(TGuiFixture)
  strict private
    procedure SaveAs(pEd: TGuiEditor; const pSaved: string);
    procedure UnderDialog(pEd: TGuiEditor; const pSaved: string);
  protected
    /// <summary>The steps of the driver.</summary>
    procedure Drive; override;
  public
    /// <summary>Reports one check of the run.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311FileMenuCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DLT.GuiStop,
  DLT.T2c4.Common,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  CHECKS: array[0..24] of string = (
    'main.window', 'env.vcl.atoms', 'file.items', 'new.clean.invoke', 'new.clean.no.prompt', 'new.clean.empty', 'use.invoke', 'use.picker',
    'new.dirty.invoke', 'new.dirty.prompt.cancel', 'new.cancel.keeps.book', 'saveas.invoke', 'saveas.reentrant.not.nested', 'save.after.cancel.invoke',
    'saveas.cancel.keeps.path', 'saveas.invoke2', 'saveas.dialog', 'saveas.wrote', 'new.after.delete.prompts', 'dlggap.saveas.invoke',
    'dlggap.saveas.dialog', 'dlggap.save.not.run', 'dlggap.save.reported', 'exit.invoke', 'exit.clean.closes');

  UNDER_MS = 2_000; // a command that would run under a dialog has run by then

{ The two atoms a VCL program needs to find its controls by their windows: without them every button is dead. }
function Atoms(pEd: TGuiEditor): string;
begin
  Result:= '';
  var Pid: string:= Format('Delphi%.8X', [pEd.Pid]);
  { with the module: an editor that was killed leaves a name with the same thread number }
  var Control: string:= Format('ControlOfs%.8X%.8X', [GetWindowLongPtr(pEd.Main, GWLP_HINSTANCE), GetWindowThreadProcessId(pEd.Main, nil)]);
  for var S: string in TDLGuiStop.AtomNames do
    if SameText(S, Pid) or SameText(S, Control) then Result:= Result + S + ' ';
end;

{ Presses Cancel in every dialog and message box, the topmost first. }
procedure CancelAll(pEd: TGuiEditor);
begin
  TGuiEditor.Wait(STEP_SEC,
    function: Boolean
    begin
      var H: HWND:= pEd.WaitCls(CLS_MESSAGE, 0);
      if H = 0 then H:= pEd.WaitCls(CLS_DIALOG, 0);
      Result:= H = 0;
      if not Result then
      begin
        TGuiWin.Click(TGuiWin.Button(H, 'Cancel'));
        pEd.WaitGone(H, 1);
      end;
    end);
end;

function Dialogs(pEd: TGuiEditor): Integer;
begin
  Result:= 0;
  for var H: HWND in TGuiWin.Tops(pEd.Pid) do
    if MatchText(TGuiWin.Cls(H), [CLS_DIALOG, CLS_MESSAGE]) then Inc(Result);
end;

{ Deletes the rule of a unit on the tab Unit Rules and starts a new book; '' = it asked. }
function DeleteThenNew(pEd: TGuiEditor; const pUnit: string): string;
begin
  var List: HWND:= pEd.UnitList('#use');
  if List = 0 then Exit('no list of units with a #use row');
  var Row: Integer:= IndexText(pUnit, TGuiWin.Column(List, 1));
  if Row < 0 then Row:= IndexText(pUnit, TGuiWin.Column(List, 2));
  if Row < 0 then Exit(pUnit + ' is not listed');
  TGuiWin.SelectRow(List, Row);
  if not pEd.Menu('Uses Units|Delete unit rule') then Exit('no menu item to delete it');
  pEd.Idle;
  if pEd.Raw.Contains('#use ' + pUnit) then Exit('the rule is still there');
  if not pEd.Menu('File|New') then Exit('no File > New');
  Result:= pEd.Answer('Cancel');
end;

procedure TV311GuiFileMenuTest.UnderDialog(pEd: TGuiEditor; const pSaved: string);
begin
  { the book has a file and one deletion that is not saved: Save would write without a dialog of its own }
  Check('dlggap.saveas.invoke', pEd.Menu('File|Save As...'));
  var Dialog: HWND:= pEd.WaitCls(CLS_DIALOG, STEP_SEC);
  Check('dlggap.saveas.dialog', Dialog <> 0, pEd.Forms);
  if Planted('nogate') then CancelAll(pEd); // the Save below then runs, as it would without the gate
  pEd.Menu('File|Save');
  TGuiWin.Pause(UNDER_MS);
  if Planted('nogate') then pEd.Idle;
  Check('dlggap.save.not.run', Load(pSaved).Contains('#use GuardUnitX'), 'the book was written while the dialog was up');
  CancelAll(pEd);
  var Line: string:= pEd.WaitStatus('Save was NOT run.*file or folder dialog', ABSENT_SEC * 10);
  Check('dlggap.save.reported', Match(Line, 'Save was NOT run') and Match(Line, 'file or folder dialog'), Line);
  pEd.Idle;
  pEd.Menu('File|Save');
  TGuiEditor.Wait(STEP_SEC,
    function: Boolean
    begin
      Result:= not Load(pSaved).Contains('GuardUnitX');
    end);
  pEd.Idle;
end;

procedure TV311GuiFileMenuTest.SaveAs(pEd: TGuiEditor; const pSaved: string);
begin
  Check('saveas.invoke', pEd.Menu('File|Save As...'));
  if pEd.WaitCls(CLS_DIALOG, STEP_SEC) <> 0 then
  begin
    pEd.Menu('File|Save As...');
    pEd.Menu('File|Open...');
    if Planted('nested') then CancelAll(pEd);
    TGuiWin.Pause(UNDER_MS);
    Check('saveas.reentrant.not.nested', Dialogs(pEd) = 1, Format('%d dialogs: %s', [Dialogs(pEd), pEd.Forms]));
  end;
  CancelAll(pEd);
  pEd.Idle;
  { the book has no file since File > New; had the cancelled dialog kept its name, Save would not ask now }
  Check('save.after.cancel.invoke', pEd.Menu('File|Save'));
  Check('saveas.cancel.keeps.path', pEd.WaitCls(CLS_DIALOG, STEP_SEC) <> 0, pEd.Forms);
  CancelAll(pEd);
  pEd.Idle;
  Check('saveas.invoke2', pEd.Menu('File|Save As...'));
  var Why: string:= pEd.SaveTo(pSaved);
  Check('saveas.dialog', Why = '', Why);
  TGuiEditor.Wait(STEP_SEC,
    function: Boolean
    begin
      Result:= TFile.Exists(pSaved);
    end);
  pEd.Idle;
  Check('saveas.wrote', Load(pSaved).Contains('#use GuardUnitX'), Flat(Load(pSaved)));
end;

procedure TV311GuiFileMenuTest.Drive;
begin
  var Db: string:= TGuiStage.Project(P('prj'), FIX_PAS, FIX_DFM);
  TGuiEditor.SharesAtoms:= True; // env.vcl.atoms looks for the names of the editor
  var Ed: TGuiEditor:= TGuiEditor.Create([Put('Start.rules', '#unuse OldUnitZ'#13#10), '--project-db', Db]);
  TGuiEditor.SharesAtoms:= False;
  try
    if not Check('main.window', Ed.Main <> 0) then Exit;
    Ed.Idle;
    Check('env.vcl.atoms', Length(Trim(Atoms(Ed)).Split([' '])) = 2, Atoms(Ed));
    var Items: string:= TGuiWin.MenuCaptions(Ed.Main);
    Check('file.items', Items.Contains('File|New') and Items.Contains('File|Save As...') and Items.Contains('File|Exit'), Items);

    if Planted('dirty') then
    begin
      Ed.Menu('Uses Units|Add unit...');
      Ed.PickTyped('Add unit (#use)', 'EarlyUnit');
      Ed.Idle;
    end;
    Check('new.clean.invoke', Ed.Menu('File|New'));
    Check('new.clean.no.prompt', Ed.WaitCls(CLS_MESSAGE, ABSENT_SEC) = 0, Ed.Forms);
    CancelAll(Ed);
    var Raw: string:= Ed.Raw;
    Check('new.clean.empty', not Raw.Contains('OldUnitZ'), Flat(Raw));

    Check('use.invoke', Ed.Menu('Uses Units|Add unit...'));
    var Why: string:= Ed.PickTyped('Add unit (#use)', 'GuardUnitX');
    Check('use.picker', Why = '', Why);
    Ed.Idle;
    Check('new.dirty.invoke', Ed.Menu('File|New'));
    Why:= Ed.Answer(if Planted('dirty') then 'No' else 'Cancel');
    Check('new.dirty.prompt.cancel', Why = '', Why);
    Ed.Idle;
    Raw:= Ed.Raw;
    Check('new.cancel.keeps.book', Match(Raw, '^#use GuardUnitX\s*$'), Flat(Raw));

    var Saved: string:= P('Saved.rules');
    SaveAs(Ed, Saved);
    Why:= DeleteThenNew(Ed, 'GuardUnitX');
    Check('new.after.delete.prompts', Why = '', Why);
    Ed.Idle;
    UnderDialog(Ed, Saved);

    if Planted('exit') then
    begin
      Ed.Menu('Uses Units|Add unit...');
      Ed.PickTyped('Add unit (#use)', 'LateUnit');
      Ed.Idle;
    end;
    Check('exit.invoke', Ed.Menu('File|Exit'));
    Check('exit.clean.closes', Ed.Ended(ABSENT_SEC * 10), Ed.Forms);
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiFileMenuTest.V311FileMenuCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311FileMenuCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiFileMenuTest);

end.