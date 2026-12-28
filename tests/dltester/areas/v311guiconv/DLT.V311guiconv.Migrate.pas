unit DLT.V311guiconv.Migrate;

/// <summary>The dialog Migrate for rows of the work list: it writes #migrate rules into the book that converted the row, and the next conversion follows them.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-migrate.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  Winapi.Windows,
  DUnitX.TestFramework,
  DLT.V311guiconv.Editor;

type
  /// <summary>The dialog Migrate for rows of the work list: it writes #migrate rules into the book that converted the row, and the next conversion follows them.</summary>
  [TestFixture]
  [Category('v311guiconv')]
  TV311GuiMigrateTest = class(TGuiFixture)
  strict private
    procedure Again(pEd: TGuiEditor; const pDir, pBook: string);
    procedure Rules(pEd: TGuiEditor; pGrid: HWND);
    procedure Several(pEd: TGuiEditor; pGrid: HWND);
  protected
    /// <summary>The steps of the driver.</summary>
    procedure Drive; override;
  public
    /// <summary>Reports one check of the run.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311MigrateCheck(const pId: string);
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.V311guiconv.ConvertTab,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  CHECKS: array[0..24] of string = (
    'fixture.index', 'engine.migrate_members', 'main.window', 'convert.controls', 'fixunit.added', 'convert.first', 'worklist.controls',
    'worklist.rows', 'migrate.button.visible', 'migrate.d6.other.open', 'migrate.dialog', 'migrate.d6.opened', 'migrate.layout.status',
    'migrate.layout.rule', 'migrate.wordwrap.status', 'migrate.d5.offer', 'migrate.d5.status', 'migrate.d5.rule', 'migrate.d5.restore',
    'migrate.saved.disk', 'convert.second', 'migrate.rerun.note', 'migrate.pas.break', 'migrate.pas.rename', 'migrate.worklist.after');

  COL_MEMBER = 3;
  COL_NOTE = 7;
  COL_RULE = 8;
  FORM_MIGRATE = 'TMigrateForm';
  BREAK_NAME = 'DL_NONE';

{ The rule cell of a member; '' = no such row. }
function RuleOf(pGrid: HWND; const pMember: string): string;
begin
  var Row: Integer:= IndexText(pMember, TGuiWin.Column(pGrid, COL_MEMBER));
  Result:= if Row < 0 then '' else TGuiWin.Column(pGrid, COL_RULE)[Row];
end;

{ Selects the rows of the members and opens the dialog; 0 = it did not come. }
function OpenDialog(pEd: TGuiEditor; pGrid: HWND; const pMembers: array of string): HWND;
begin
  TGuiWin.SelectRow(pGrid, -1);
  var Rows: TArray<string>:= TGuiWin.Column(pGrid, COL_MEMBER);
  for var I: Integer:= 0 to High(pMembers) do
  begin
    var Row: Integer:= IndexText(pMembers[I], Rows);
    if Row < 0 then Exit(0);
    if I = 0 then TGuiWin.SelectRow(pGrid, Row) else TGuiWin.AddSelected(pGrid, Row);
  end;
  pEd.Idle;
  TGuiWin.Click(TGuiWin.First(TGuiWin.Find(pEd.Main, 'TButton', 'Migrate...')));
  Result:= pEd.WaitCls(FORM_MIGRATE, STEP_SEC);
end;

{ Presses Apply; '' = the dialog closed. }
function Apply(pEd: TGuiEditor; pDialog: HWND): string;
begin
  TGuiWin.Txt(pDialog); // the click before is handled now
  TGuiWin.Click(TGuiWin.Button(pDialog, if TGuiWin.Planted('cancel') then 'Cancel' else 'Apply'));
  if pEd.WaitGone(pDialog, STEP_SEC) then Exit('');
  TGuiWin.Click(TGuiWin.Button(pDialog, 'Cancel'));
  pEd.WaitGone(pDialog, STEP_SEC);
  Result:= 'the dialog stayed open after Apply';
end;

{ Migrates one member to a new name; DL_NONE = the deliberate break. The answer is the new status line. }
function MigrateOne(pEd: TGuiEditor; pGrid: HWND; const pMember, pTo: string; out pWhy: string): string;
begin
  var Before: string:= pEd.Status;
  var Dialog: HWND:= OpenDialog(pEd, pGrid, [pMember]);
  if Dialog = 0 then
  begin
    pWhy:= Format('no dialog for %s: %s', [pMember, pEd.Forms]);
    Exit(Before);
  end;
  if pTo = BREAK_NAME then
  begin
    for var B: HWND in TGuiWin.Find(Dialog, 'TRadioButton') do
      if TGuiWin.Txt(B).StartsWith(BREAK_NAME) then TGuiWin.Click(B);
  end
  else
  begin
    var Edits: TWnds:= TGuiWin.ByTop(TGuiWin.Find(Dialog, 'TEdit'));
    TGuiWin.SetText(Edits[High(Edits)], pTo);
  end;
  pWhy:= Apply(pEd, Dialog);
  Result:= pEd.WaitNewStatus(Before, ABSENT_SEC * 10);
  pEd.Idle;
end;

procedure TV311GuiMigrateTest.Several(pEd: TGuiEditor; pGrid: HWND);
var
  Why: string;
begin
  var Before: string:= pEd.Status;
  var Dialog: HWND:= if Planted('onerow') then OpenDialog(pEd, pGrid, ['Layout']) else OpenDialog(pEd, pGrid, ['Layout', 'WordWrap']);
  var Box: HWND:= TGuiWin.First(TGuiWin.FindShown(Dialog, 'TCheckBox'));
  Check('migrate.d5.offer', TGuiWin.Txt(Box) = 'DL_NONE for all 2 selected rows', TGuiWin.Txt(Box) + ' ' + pEd.Forms);
  TGuiWin.Click(Box);
  Why:= Apply(pEd, Dialog);
  var Line: string:= pEd.WaitNewStatus(Before, ABSENT_SEC * 10);
  Check('migrate.d5.status', Line.StartsWith('DL_NONE for 2 member(s) in Fix.rules: 1 changed, 1 already DL_NONE -- not saved: File > Save, then Convert again'), Why + ' ' + Line);
  Check('migrate.d5.rule', Match(RuleOf(pGrid, 'WordWrap'), '^#migrate WordWrap -> DL_NONE \(line .*, unsaved\)$'), RuleOf(pGrid, 'WordWrap'));
  Line:= MigrateOne(pEd, pGrid, 'WordWrap', 'AutoSize', Why);
  Check('migrate.d5.restore', Line.StartsWith('Changed #migrate WordWrap -> AutoSize '), Why + ' ' + Line);
end;

procedure TV311GuiMigrateTest.Rules(pEd: TGuiEditor; pGrid: HWND);
var
  Why: string;
begin
  { another book is open: the rule must go into the one that converted the row }
  pEd.Menu('File|Open...');
  Why:= pEd.OpenFrom(Put(if Planted('otherbook') then 'Another.rules' else 'Other.rules', '#convert Vcl.StdCtrls.TButton -> Vcl.StdCtrls.TBitBtn, Vcl.StdCtrls'#13#10'#link Caption <- Caption'#13#10));
  var Line: string:= pEd.WaitStatus('^Loaded Other\.rules', STEP_SEC);
  Check('migrate.d6.other.open', (Why = '') and Line.StartsWith('Loaded Other.rules'), Why + ' ' + Line);
  pEd.Idle;

  Line:= MigrateOne(pEd, pGrid, if Planted('norow') then 'NoSuchMember' else 'Layout', BREAK_NAME, Why);
  Check('migrate.dialog', Why = '', Why);
  Check('migrate.d6.opened', Line.StartsWith('Opened Fix.rules (it converted the row) -- Wrote #migrate Layout'), Line);
  Check('migrate.layout.status', Match(Line, 'Wrote #migrate Layout -> DL_NONE into #convert .*\(line .* of Fix\.rules\) -- not saved: File > Save, then Convert again'), Line);
  Check('migrate.layout.rule', Match(RuleOf(pGrid, 'Layout'), '^#migrate Layout -> DL_NONE \(line .*, unsaved\)$'), RuleOf(pGrid, 'Layout'));
  Line:= MigrateOne(pEd, pGrid, 'WordWrap', 'AutoSize', Why);
  Check('migrate.wordwrap.status', Line.StartsWith('Wrote #migrate WordWrap -> AutoSize into #convert '), Why + ' ' + Line);
  Several(pEd, pGrid);
end;

procedure TV311GuiMigrateTest.Again(pEd: TGuiEditor; const pDir, pBook: string);
begin
  pEd.Menu('File|Save');
  pEd.WaitStatus('^Saved ', SLOW_SEC);
  pEd.Idle;
  var Disk: string:= Load(pBook);
  Check('migrate.saved.disk', Match(Disk, '^#migrate Layout -> DL_NONE\r?$') and Match(Disk, '^#migrate WordWrap -> AutoSize\r?$'), Flat(Disk));

  { the unit as it was, converted by the book with the new rules }
  Put('prj\FixUnit.pas', WORK_PAS);
  Put('prj\FixUnit.dfm', FIX_DFM);
  TGuiStage.Reindex(pDir);
  var Tab: TConvertTab:= TConvertTab.Open(pEd);
  if Planted('nosource') then Tab.DeleteFirst;
  var Line: string:= Tab.Run;
  Check('convert.second', Line.StartsWith('Converted 1 of 1 unit x book pair(s)'), Line + ' ' + pEd.Forms);
  pEd.Idle;
  Check('migrate.rerun.note', JoinedColumn(Tab.Grid, COL_NOTE).Contains('; migrate: 1 renamed, 1 deliberate break(s)'), JoinedColumn(Tab.Grid, COL_NOTE));
  var Code: string:= Load(TPath.Combine(pDir, 'FixUnit.pas'));
  Check('migrate.pas.break', Match(Code, 'DL_NONE\(Label1\.Layout\)'), Flat(Code));
  Check('migrate.pas.rename', Match(Code, 'Label1\.AutoSize'), Flat(Code));
  ShowWorkList(pEd);
  var Grid: HWND:= WorkGrid(pEd);
  Check('migrate.worklist.after', (Grid <> 0) and not MatchText('Layout', TGuiWin.Column(Grid, COL_MEMBER)), JoinedColumn(Grid, COL_MEMBER));
end;

procedure TV311GuiMigrateTest.Drive;
begin
  var Dir: string:= P('prj');
  var Db: string:= TGuiStage.Project(Dir, if Planted('othercode') then FIX_PAS else WORK_PAS, FIX_DFM);
  Check('fixture.index', TFile.Exists(Db));
  Check('engine.migrate_members', Match(TDLProcess.Run(TGuiStage.Engine, [if Planted('oldengine') then 'rules' else 'info', '--json']).StdOut, '"migrate_members"\s*:\s*true'));
  var Book: string:= Put('rules\Fix.rules', WORK_BOOK);
  var Ed: TGuiEditor:= TGuiEditor.Create([Book, '--project-db', Db]);
  try
    if not Check('main.window', Ed.Main <> 0) then Exit;
    Ed.Idle;
    var Tab: TConvertTab:= TConvertTab.Open(Ed);
    if not Check('convert.controls', Tab.Found, Tab.Text) then Exit;
    Tab.CheckAll;
    var Why: string:= Tab.Add(TPath.Combine(Dir, 'FixUnit.pas'));
    Check('fixunit.added', Why = '', Why);
    var Line: string:= Tab.Run;
    Check('convert.first', Line.StartsWith('Converted 1 of 1 unit x book pair(s)'), Line + ' ' + Ed.Forms);
    Ed.Idle;
    ShowWorkList(Ed);
    var Grid: HWND:= WorkGrid(Ed);
    if not Check('worklist.controls', Grid <> 0) then Exit;
    Check('worklist.rows', JoinedColumn(Grid, COL_MEMBER) = 'Layout,WordWrap', JoinedColumn(Grid, COL_MEMBER));
    var Buttons: TWnds:= TGuiWin.Find(Ed.Main, 'TButton', 'Migrate...');
    if Planted('hidebutton') and (Buttons <> nil) then ShowWindow(Buttons[0], SW_HIDE);
    Check('migrate.button.visible', (Length(Buttons) = 1) and TGuiWin.Shown(Buttons[0]), Format('buttons: %d', [Length(Buttons)]));
    Rules(Ed, Grid);
    Again(Ed, Dir, Book);
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiMigrateTest.V311MigrateCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311MigrateCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiMigrateTest);

end.