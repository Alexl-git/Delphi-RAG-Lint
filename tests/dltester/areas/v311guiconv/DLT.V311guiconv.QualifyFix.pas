unit DLT.V311guiconv.QualifyFix;

/// <summary>A rule with a bare class name is refused; the dialog Qualify #convert offers the full names or a #use line, writes the choice into the book, and the unit converts.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-qualify-fix.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  Winapi.Windows,
  DUnitX.TestFramework,
  DLT.V311guiconv.ConvertTab,
  DLT.V311guiconv.Editor;

type
  /// <summary>A rule with a bare class name is refused; the dialog Qualify #convert offers the full names or a #use line, writes the choice into the book, and the unit converts.</summary>
  [TestFixture]
  [Category('v311guiconv')]
  TV311GuiQualifyFixTest = class(TGuiFixture)
  strict private
    FDir: string;
    procedure ByName(const pDb: string);
    procedure ByUse(const pDb: string);
    procedure Lists(pDialog: HWND; out pSides, pNames: HWND);
    function Refused(pEd: TGuiEditor; var pTab: TConvertTab; const pUnit: string): Integer;
    procedure SaveAndRun(pEd: TGuiEditor; var pTab: TConvertTab; const pPre: string);
  protected
    /// <summary>The steps of the driver.</summary>
    procedure Drive; override;
  public
    /// <summary>Reports one check of the run.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311QualifyFixCheck(const pId: string);
  end;

implementation

uses
  Winapi.Messages,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  CHECKS: array[0..29] of string = (
    'fixture.index', 'main.window', 'menu.convert', 'tab.controls', 'books.listed', 'fixunit.added', 'run1.refused', 'row.note.qualify',
    'qualify.button.enabled', 'qualifyall.button.enabled', 'qualify.dialog', 'dialog.two.fixes', 'dialog.inferred.preselected',
    'dialog.refused.unselected', 'status.qualified', 'book.unsaved', 'book.saved', 'file.line.qualified', 'run2.converted', 'run2.no.qualify.note',
    'report.qualify.lines', 'qualifyall.dialog', 'dialog.use.button', 'dialog.use.candidate.dropped', 'dialog.use.button.toggles',
    'dialog.use.from.disabled', 'qualifyall.one.dialog', 'use.status.qualified', 'use.file.lines', 'use.run2.converted');

  COL_UNIT = 1;
  COL_STATUS = 2;
  COL_NOTE = 7;
  FORM_QUALIFY = 'TQualifyForm';
  BOOK = '#convert TLabel -> TSolo'#13#10'#link Caption <- Caption'#13#10'#link Left <- Left'#13#10'#link Top <- Top'#13#10;
  FULL_BOOK = '#convert Vcl.StdCtrls.TLabel -> LibA.TSolo'#13#10'#link Caption <- Caption'#13#10'#link Left <- Left'#13#10'#link Top <- Top'#13#10;
  { the class stands in two units, so its bare name is not enough }
  LIB_PAS = 'unit %s;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Controls, System.Classes;'#13#10#13#10'type'#13#10'  TSolo = class(TGraphicControl)'#13#10'  private'#13#10'    FCaption: string;'#13#10 +
    '  published'#13#10'    property Left;'#13#10'    property Top;'#13#10'    property Caption: string read FCaption write FCaption;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  { no Vcl.StdCtrls in its uses }
  BARE_PAS = 'unit FixUnit;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, Vcl.Controls, System.Classes;'#13#10#13#10'type'#13#10'  TFixForm = class(TForm)'#13#10'    Label1: TLabel;'#13#10'  end;'#13#10#13#10 +
    'var'#13#10'  FixForm: TFixForm;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10;
  ONE_BOOK = 'Qualify all (1 of 1 book(s)): ';

function Joined(pList: HWND): string;
begin
  Result:= string.Join(' | ', TGuiWin.ListTexts(pList));
end;

function Chosen(pList: HWND): Integer;
begin
  Result:= SendMessage(pList, LB_GETCURSEL, 0, 0);
end;

{ The first lines of a file, joined. }
function Top(const pPath: string; pLines: Integer): string;
begin
  Result:= string.Join(' | ', Copy(TFile.ReadAllLines(pPath), 0, pLines));
end;

function TV311GuiQualifyFixTest.Refused(pEd: TGuiEditor; var pTab: TConvertTab; const pUnit: string): Integer;
begin
  pTab.CheckAll;
  var Why: string:= pTab.Add(pUnit);
  Check('fixunit.added', Why = '', Why);
  var Line: string:= pTab.Run;
  pEd.Idle;
  Result:= IndexText('FixUnit.pas', TGuiWin.Column(pTab.Grid, COL_UNIT));
  var State: string:= if Result < 0 then '' else TGuiWin.Column(pTab.Grid, COL_STATUS)[Result];
  var Note: string:= if Result < 0 then '' else TGuiWin.Column(pTab.Grid, COL_NOTE)[Result];
  Check('run1.refused', State.StartsWith('refused') and Line.Contains('refused by the engine'), State + ' ' + Line);
  Check('row.note.qualify', Note.EndsWith('; 2 #convert side(s) to qualify'), Note);
end;

{ The two lists of the dialog: the sides to name in full, and the names for the chosen side. }
procedure TV311GuiQualifyFixTest.Lists(pDialog: HWND; out pSides, pNames: HWND);
begin
  var All: TWnds:= TGuiWin.ByTop(TGuiWin.Find(pDialog, 'TListBox'));
  pSides:= if Length(All) = 2 then All[0] else 0;
  pNames:= if Length(All) = 2 then All[1] else 0;
end;

procedure TV311GuiQualifyFixTest.SaveAndRun(pEd: TGuiEditor; var pTab: TConvertTab; const pPre: string);
begin
  var Saved: Boolean:= pEd.Menu(if Planted('nosave') then 'File|No such item' else 'File|Save');
  pEd.WaitStatus('^Saved ', ABSENT_SEC * 10);
  pEd.Idle;
  if pPre = '' then Check('book.saved', Saved, pEd.Status);
  var Line: string:= pTab.Run;
  pEd.Idle;
  Check(pPre + 'run2.converted', MatchText('converted', TGuiWin.Column(pTab.Grid, COL_STATUS)) and TFile.Exists(P(FDir + '\FixUnit.pas.BCK1')) and TFile.Exists(P(FDir + '\FixUnit.dfm.BCK1')), Line);
end;

procedure TV311GuiQualifyFixTest.ByName(const pDb: string);
begin
  var Book: string:= Put('rules\Fix.rules', if Planted('fullname') then FULL_BOOK else if Planted('halfname') then BOOK.Replace('TLabel ->', 'Vcl.StdCtrls.TLabel ->') else BOOK);
  if Planted('twobooks') then Put('rules\Other.rules', BOOK);
  var Ed: TGuiEditor:= TGuiEditor.Create([Book, '--project-db', pDb]);
  try
    if not Check('main.window', Ed.Main <> 0) then Exit;
    Ed.Idle;
    var Tab: TConvertTab:= TConvertTab.Open(Ed);
    Check('menu.convert', Ed.TabUp('Convert'));
    var Button: HWND:= Tab.Extra('Qualify #convert...');
    if not Check('tab.controls', Tab.Found and (Button <> 0), Tab.Text) then Exit;
    Check('books.listed', Joined(Tab.Books).StartsWith('Fix.rules') and (TGuiWin.ListCount(Tab.Books) = 1), Joined(Tab.Books));
    var Row: Integer:= Refused(Ed, Tab, P(FDir + '\FixUnit.pas'));
    if Row >= 0 then TGuiWin.SelectRow(Tab.Grid, Row);
    Ed.Idle;
    Check('qualify.button.enabled', TGuiWin.Shown(Button) and IsWindowEnabled(Button));
    var All: HWND:= Tab.Extra('Qualify all...');
    Check('qualifyall.button.enabled', (All <> 0) and TGuiWin.Shown(All) and IsWindowEnabled(All));
    TGuiWin.Click(Button);
    var Dialog: HWND:= Ed.WaitCls(FORM_QUALIFY, ABSENT_SEC * 10);
    if not Check('qualify.dialog', Dialog <> 0, Ed.Forms) then Exit;
    var Sides, Names: HWND;
    Lists(Dialog, Sides, Names);
    Check('dialog.two.fixes', Joined(Sides) = 'line 1  from  TLabel  inferred -> Vcl.StdCtrls.TLabel | line 1  to  TSolo  refused', Joined(Sides));
    TGuiWin.Pick(Sides, 0);
    Check('dialog.inferred.preselected', (TGuiWin.ListCount(Names) = 2) and (Chosen(Names) = 0), Format('%s: %d', [Joined(Names), Chosen(Names)]));
    TGuiWin.Pick(Sides, 1);
    if Planted('preselect') then TGuiWin.Pick(Names, 0);
    Check('dialog.refused.unselected', (TGuiWin.ListCount(Names) = 2) and (Chosen(Names) = -1), Format('%s: %d', [Joined(Names), Chosen(Names)]));
    TGuiWin.Pick(Names, 0);
    var Before: string:= Ed.Status;
    TGuiWin.Click(TGuiWin.Button(Dialog, if Planted('nofix') then 'Cancel' else 'Apply'));
    Ed.WaitGone(Dialog, STEP_SEC);
    var Line: string:= Ed.WaitNewStatus(Before, ABSENT_SEC * 10);
    Check('status.qualified', Line = 'Qualified 2 #convert side(s) in Fix.rules (line 1) -- not saved: File > Save, then Convert again', Line);
    if Planted('nofix') then Check('book.unsaved', False, 'not asked: without the change the editor would close')
    else
    begin
      Ed.Menu('File|Exit');
      var Why: string:= Ed.Answer('Cancel', ABSENT_SEC * 10);
      Check('book.unsaved', Why = '', Why);
    end;
    SaveAndRun(Ed, Tab, '');
    Check('file.line.qualified', Top(Book, 1) = '#convert Vcl.StdCtrls.TLabel -> LibA.TSolo', Top(Book, 1));
    Check('run2.no.qualify.note', not JoinedColumn(Tab.Grid, COL_NOTE).Contains('#convert side(s)'), JoinedColumn(Tab.Grid, COL_NOTE));
    if Planted('noreport') then
      for var F: string in TDirectory.GetFiles(P('rules'), 'convert-run-*.txt') do TFile.Delete(F);
    var Reports: TArray<string>:= TDirectory.GetFiles(P('rules'), 'convert-run-*.txt');
    var First: string:= if Reports = nil then '' else Load(Reports[0]);
    Check('report.qualify.lines', Matches(First, '^[^\t\r\n]*\t[^\t\r\n]*\tqualify\t') = 2, Flat(First));
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiQualifyFixTest.ByUse(const pDb: string);
begin
  var Book: string:= Put('use\Fix.rules', BOOK);
  var Ed: TGuiEditor:= TGuiEditor.Create([Book, '--project-db', pDb]);
  try
    Ed.Idle;
    var Tab: TConvertTab:= TConvertTab.Open(Ed);
    Refused(Ed, Tab, P(FDir + '\FixUnit.pas'));
    { no row is chosen: this button takes every book }
    if not Planted('noall') then TGuiWin.Click(Tab.Extra('Qualify all...'));
    var Dialog: HWND:= Ed.WaitCls(FORM_QUALIFY, ABSENT_SEC * 10);
    if not Check('qualifyall.dialog', Dialog <> 0, Ed.Forms) then Exit;
    var Sides, Names: HWND;
    Lists(Dialog, Sides, Names);
    TGuiWin.Pick(Sides, if Planted('wrongside') then 0 else 1);
    TGuiWin.Pick(Names, 0);
    var Use: HWND:= TGuiWin.Button(Dialog, 'Add #use LibA');
    Check('dialog.use.button', (Use <> 0) and IsWindowEnabled(Use), TGuiWin.Buttons(Dialog));
    if not Planted('nouse') then TGuiWin.Click(Use);
    Ed.Wait(ABSENT_SEC,
      function: Boolean
      begin
        Result:= TGuiWin.Button(Dialog, 'Remove #use LibA') <> 0;
      end);
    Check('dialog.use.candidate.dropped', Chosen(Names) = -1, Chosen(Names).ToString);
    Check('dialog.use.button.toggles', TGuiWin.Button(Dialog, 'Remove #use LibA') <> 0, TGuiWin.Buttons(Dialog));
    if not Planted('sameside') then TGuiWin.Pick(Sides, 0);
    var Other: HWND:= TGuiWin.Button(Dialog, 'Add #use');
    Check('dialog.use.from.disabled', (Other <> 0) and not IsWindowEnabled(Other), TGuiWin.Buttons(Dialog));
    var Before: string:= Ed.Status;
    TGuiWin.Click(TGuiWin.Button(Dialog, 'Apply'));
    Ed.WaitGone(Dialog, STEP_SEC);
    var Line: string:= Ed.WaitNewStatus(Before, ABSENT_SEC * 10);
    if Planted('second') then TGuiWin.Click(Tab.Extra('Qualify all...'));
    Check('qualifyall.one.dialog', Ed.WaitCls(FORM_QUALIFY, ABSENT_SEC) = 0, Ed.Forms);
    Check('use.status.qualified', Line = ONE_BOOK + 'Qualified 1 #convert side(s) in Fix.rules (line 2) -- not saved: File > Save, then Convert again; added #use LibA', Line);
    SaveAndRun(Ed, Tab, 'use.');
    Check('use.file.lines', Top(Book, 2) = '#use LibA | #convert Vcl.StdCtrls.TLabel -> TSolo', Top(Book, 2));
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiQualifyFixTest.Drive;
begin
  for var Name: string in ['prj', 'prj2'] do
    for var U: string in ['LibA', 'LibB'] do Put(Format('%s\%s.pas', [Name, U]), Format(LIB_PAS, [U]));
  FDir:= 'prj';
  var Db: string:= TGuiStage.Project(P(FDir), BARE_PAS, FIX_DFM, 'LibA,LibB');
  Check('fixture.index', TFile.Exists(Db));
  ByName(Db);
  FDir:= 'prj2';
  ByUse(TGuiStage.Project(P(FDir), BARE_PAS, FIX_DFM, 'LibA,LibB'));
end;

procedure TV311GuiQualifyFixTest.V311QualifyFixCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311QualifyFixCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiQualifyFixTest);

end.