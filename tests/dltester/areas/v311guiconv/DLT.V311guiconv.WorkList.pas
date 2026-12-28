unit DLT.V311guiconv.WorkList;

/// <summary>The tab Work list: what a conversion left to do by hand, and a double-click that copies the place of a row.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-work-list.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V311guiconv.Editor;

type
  /// <summary>The tab Work list: what a conversion left to do by hand, and a double-click that copies the place of a row.</summary>
  [TestFixture]
  [Category('v311guiconv')]
  TV311GuiWorkListTest = class(TGuiFixture)
  strict private
    procedure Rows(pEd: TGuiEditor; const pPas: string);
  protected
    /// <summary>The steps of the driver.</summary>
    procedure Drive; override;
    /// <summary>It copies and pastes.</summary>
    /// <returns>True.</returns>
    function NeedsClipboard: Boolean; override;
  public
    /// <summary>Reports one check of the run.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311WorkListCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.V311guiconv.Clip,
  DLT.V311guiconv.ConvertTab,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  CHECKS: array[0..13] of string = (
    'fixture.index', 'main.window', 'worklist.menu', 'worklist.before.run', 'convert.controls', 'fixunit.added', 'convert.converted',
    'worklist.summary', 'worklist.controls', 'worklist.filter.statuses', 'worklist.grid.unmapped', 'worklist.dblclick.status',
    'worklist.dblclick.clipboard', 'worklist.dblclick.missing.file');

function TV311GuiWorkListTest.NeedsClipboard: Boolean;
begin
  Result:= True;
end;

const
  COL_MEMBER = 3;
  COL_STATE = 5;
  COL_LINES = 6;

procedure TV311GuiWorkListTest.Rows(pEd: TGuiEditor; const pPas: string);
begin
  var Filter: HWND:= WorkFilter(pEd);
  var List: HWND:= WorkGrid(pEd);
  if not Check('worklist.controls', List <> 0) then Exit;
  var States: string:= string.Join(',', TGuiWin.ListTexts(if Planted('otherbox') then List else Filter));
  Check('worklist.filter.statuses', States = 'unmapped,global-dangling,cast-refused,not-rewritten,same-name,mapped,(other)', States);
  Check('worklist.grid.unmapped', (JoinedColumn(List, COL_MEMBER) = 'Layout,WordWrap') and (JoinedColumn(List, COL_STATE) = 'unmapped,unmapped'),
    JoinedColumn(List, COL_MEMBER) + ' ' + JoinedColumn(List, COL_STATE));

  var Lines: TArray<string>:= TGuiWin.Column(List, COL_LINES);
  var Line: string:= if Lines = nil then '?' else Lines[0];
  TGuiClip.SetText('before-double-click');
  TGuiWin.SelectRow(List, 0);
  TGuiWin.DoubleClickRow(List, 0);
  var Said: string:= pEd.WaitStatus('^Copied ', ABSENT_SEC * 10);
  Check('worklist.dblclick.status', Said = Format('Copied FixUnit.pas(%s) to the clipboard -- line %0:s', [Line]), Said);
  Check('worklist.dblclick.clipboard', TGuiClip.Text = Format('%s(%s)', [pPas, Line]), TGuiClip.Text);

  if not Planted('filestays') then TFile.Move(pPas, pPas + '.off');
  TGuiWin.SelectRow(List, 0);
  TGuiWin.DoubleClickRow(List, 0);
  Said:= pEd.WaitStatus('^\[!\] ', ABSENT_SEC * 10);
  Check('worklist.dblclick.missing.file', (Said = Format('[!] %s not found', [pPas])) and (pEd.WaitCls(CLS_MESSAGE, 0) = 0) and (pEd.WaitCls(CLS_DIALOG, 0) = 0), Said + ' ' + pEd.Forms);
end;

procedure TV311GuiWorkListTest.Drive;
begin
  var Dir: string:= P('prj');
  var Pas: string:= TPath.Combine(Dir, 'FixUnit.pas');
  var Db: string:= TGuiStage.Project(Dir, if Planted('othercode') then FIX_PAS else WORK_PAS, FIX_DFM);
  Check('fixture.index', TFile.Exists(Db));
  var Ed: TGuiEditor:= TGuiEditor.Create([Put('rules\Fix.rules', WORK_BOOK), '--project-db', Db]);
  try
    if not Check('main.window', Ed.Main <> 0) then Exit;
    Ed.Idle;
    var Line: string:= ShowWorkList(Ed);
    Check('worklist.menu', Ed.TabUp('Work list'), Ed.Forms);
    Check('worklist.before.run', Line = 'Work list: no work list yet -- run Convert first', Line);

    var Tab: TConvertTab:= TConvertTab.Open(Ed);
    if not Check('convert.controls', Tab.Found, Ed.Forms) then Exit;
    Tab.CheckAll;
    var Why: string:= Tab.Add(Pas);
    Check('fixunit.added', Why = '', Why + ' ' + Ed.Status);
    Line:= Tab.Run;
    Check('convert.converted', Line.StartsWith('Converted 1 of 1 unit x book pair(s)'), Line + ' ' + Ed.Forms);
    Line:= ShowWorkList(Ed);
    Check('worklist.summary', Line = 'Work list: 2 to work on (2 unmapped, 0 global, 0 cast-refused, 0 not-rewritten), 1 mapped / same-name; 2 shown', Line);
    Rows(Ed, Pas);
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiWorkListTest.V311WorkListCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311WorkListCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiWorkListTest);

end.