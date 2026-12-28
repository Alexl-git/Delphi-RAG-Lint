unit DLT.V311guiconv.BookDepth;

/// <summary>The box for the depth of a rule book: it shows the line #depth, a pick writes one such line, a broken line shows no choice.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-book-depth.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V311guiconv.Editor;

type
  /// <summary>The box for the depth of a rule book: it shows the line #depth, a pick writes one such line, a broken line shows no choice.</summary>
  [TestFixture]
  [Category('v311guiconv')]
  TV311GuiBookDepthTest = class(TGuiFixture)
  strict private
    procedure Broken(const pDb, pName, pText: string);
    procedure NewFile(const pDb: string);
    procedure WithoutDepth(const pDb: string);
  protected
    /// <summary>The steps of the driver.</summary>
    procedure Drive; override;
  public
    /// <summary>Reports one check of the run.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311BookDepthCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.DateUtils,
  System.IOUtils,
  System.SysUtils,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  CHECKS: array[0..20] of string = (
    'depth.nobook.enabled.matches.capability', 'depth.combo.found', 'depth.load.shows.book.value', 'depth.enabled.matches.capability',
    'depth.change.invoke.save', 'depth.change.saved', 'depth.change.one.line', 'depth.absent.shows.default', 'depth.absent.saved',
    'depth.absent.not.added', 'depth.absent.exit.no.prompt', 'depth.newfile.prompts', 'depth.newfile.shows.default', 'depth.invalid.no.selection',
    'depth.invalid.pick.five.selected', 'depth.invalid.pick.five.saved', 'depth.invalid.pick.five.repairs', 'depth.duplicate.no.selection',
    'depth.duplicate.pick.five.selected', 'depth.duplicate.pick.five.saved', 'depth.duplicate.pick.five.repairs');

  DEPTHS = 10;
  DEFAULT_AT = 4; // depth 5
  DEPTH3_AT = 2;
  DEPTH7_AT = 6;
  OLD_HOURS = -2;
  BOOK3 = '#depth 3'#13#10'#unuse OldUnitZ'#13#10;

{ The box with the lines 1 to 10. }
function DepthBox(pMain: HWND): HWND;
begin
  for var H: HWND in TGuiWin.Find(pMain, 'TComboBox') do
  begin
    var Lines: TArray<string>:= TGuiWin.ComboTexts(H);
    if (Length(Lines) = DEPTHS) and (Lines[0] = '1') and (Lines[DEPTHS - 1] = '10') then Exit(H);
  end;
  Result:= 0;
end;

function Chosen(pBox: HWND): string;
begin
  Result:= Format('box=%x selected=%d enabled=%s', [pBox, TGuiWin.ComboIndex(pBox), BoolToStr(IsWindowEnabled(pBox), True)]);
end;

{ Leaves the program the way the drivers do; the answer tells whether it asked. }
function Leave(pEd: TGuiEditor): Boolean;
begin
  pEd.Menu('File|Exit');
  Result:= pEd.WaitCls(CLS_MESSAGE, ABSENT_SEC) <> 0;
end;

procedure WaitText(const pPath, pText: string);
begin
  TGuiEditor.Wait(STEP_SEC,
    function: Boolean
    begin
      Result:= TFile.ReadAllText(pPath).Contains(pText);
    end);
end;

procedure TV311GuiBookDepthTest.WithoutDepth(const pDb: string);
begin
  var Book: string:= Put('NoDepth.rules', '#unuse OldUnitZ'#13#10);
  var Before: string:= Load(Book);
  { an old time shows that the save below did write }
  var Old: TDateTime:= IncHour(Now, OLD_HOURS);
  TFile.SetLastWriteTime(Book, Old);
  Old:= TFile.GetLastWriteTime(Book);
  var Ed: TGuiEditor:= TGuiEditor.Create([Book, '--project-db', pDb]);
  try
    Ed.Idle;
    var Box: HWND:= DepthBox(Ed.Main);
    Check('depth.absent.shows.default', (Box <> 0) and (TGuiWin.ComboIndex(Box) = DEFAULT_AT), Chosen(Box));
    if Planted('absent') then
    begin
      TGuiWin.ChooseCombo(Box, DEPTH7_AT);
      Ed.Idle;
    end;
    var Invoked: Boolean:= Ed.Menu('File|Save');
    var Wrote: Boolean:= TGuiEditor.Wait(STEP_SEC,
      function: Boolean
      begin
        Result:= TFile.GetLastWriteTime(Book) <> Old;
      end);
    Check('depth.absent.saved', Invoked and Wrote, Format('invoked=%s wrote=%s', [BoolToStr(Invoked, True), BoolToStr(Wrote, True)]));
    Ed.Idle;
    Check('depth.absent.not.added', Wrote and (Load(Book) = Before), Flat(Load(Book)));
    if Planted('dirty') then
    begin
      TGuiWin.ChooseCombo(Box, DEPTH3_AT);
      Ed.Idle;
    end;
    Check('depth.absent.exit.no.prompt', not Leave(Ed) and Ed.Ended(STEP_SEC), Ed.Forms);
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiBookDepthTest.NewFile(const pDb: string);
begin
  var Ed: TGuiEditor:= TGuiEditor.Create([Put('Depth3.rules', BOOK3), '--project-db', pDb]);
  try
    Ed.Idle;
    var Box: HWND:= DepthBox(Ed.Main);
    var Classes: TWnds:= Ed.ClassBoxes;
    if Length(Classes) < 2 then Exit;
    { a changed book: the editor asks before it leaves one }
    TGuiWin.ChooseCombo(Box, DEPTH7_AT);
    Ed.Idle;
    TGuiWin.SetText(Classes[0], 'Vcl.ExtCtrls.TBevel');
    TGuiWin.SetText(Classes[1], 'Vcl.ExtCtrls.TShape');
    Ed.Menu('Conversion|New Conversion');
    { where the rule goes: No = into a new file; then whether to keep the open book: No }
    var Where: string:= Ed.Answer(if Planted('newfile') then 'Yes' else 'No', SLOW_SEC);
    var Start: string:= Ed.Answer('No', STEP_SEC);
    Check('depth.newfile.prompts', (Where = '') and (Start = ''), Where + ' ' + Start);
    Ed.Idle;
    Check('depth.newfile.shows.default', TGuiWin.ComboIndex(Box) = DEFAULT_AT, Chosen(Box));
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiBookDepthTest.Broken(const pDb, pName, pText: string);
begin
  var Book: string:= Put(pName + '.rules', if Planted('broken') then BOOK3 else pText);
  var Ed: TGuiEditor:= TGuiEditor.Create([Book, '--project-db', pDb]);
  try
    Ed.Idle;
    var Box: HWND:= DepthBox(Ed.Main);
    Check(Format('depth.%s.no.selection', [pName]), (Box <> 0) and (TGuiWin.ComboIndex(Box) = -1), Chosen(Box));
    { the depth the engine falls back to }
    if not Planted('nopick') then TGuiWin.ChooseCombo(Box, DEFAULT_AT);
    Ed.Idle;
    Check(Format('depth.%s.pick.five.selected', [pName]), TGuiWin.ComboIndex(Box) = DEFAULT_AT, Chosen(Box));
    Check(Format('depth.%s.pick.five.saved', [pName]), Ed.Menu('File|Save'));
    WaitText(Book, '#depth 5'#13#10);
    Check(Format('depth.%s.pick.five.repairs', [pName]), Match(Load(Book), '^#depth 5\r$') and (Matches(Load(Book), '#depth') = 1), Flat(Load(Book)));
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiBookDepthTest.Drive;
begin
  var Db: string:= TGuiStage.Project(P('prj'), FIX_PAS, FIX_DFM);
  var Can: Boolean:= Match(TDLProcess.Run(TGuiStage.Engine, ['info', '--json']).StdOut, '"book_depth"\s*:\s*true');
  if Planted('capability') then Can:= not Can;
  var Ed: TGuiEditor:= TGuiEditor.Create(['--project-db', Db]);
  try
    Ed.Idle;
    var Box: HWND:= DepthBox(Ed.Main);
    Check('depth.nobook.enabled.matches.capability', (Box <> 0) and (IsWindowEnabled(Box) = Can) and (TGuiWin.ComboIndex(Box) = DEFAULT_AT), Chosen(Box));
  finally
    Ed.Free;
  end;

  var Book: string:= Put('Depth3.rules', BOOK3);
  Ed:= TGuiEditor.Create([Book, '--project-db', Db]);
  try
    Ed.Idle;
    var Box: HWND:= DepthBox(Ed.Main);
    Check('depth.combo.found', Box <> 0);
    Check('depth.load.shows.book.value', TGuiWin.ComboIndex(Box) = DEPTH3_AT, Chosen(Box));
    Check('depth.enabled.matches.capability', (Box <> 0) and (IsWindowEnabled(Box) = Can), Chosen(Box));
    if not Planted('nopick') then TGuiWin.ChooseCombo(Box, DEPTH7_AT);
    Ed.Idle;
    Check('depth.change.invoke.save', Ed.Menu('File|Save'));
    WaitText(Book, '#depth 7'#13#10);
    if Planted('twolines') then TFile.AppendAllText(Book, '#depth 7'#13#10, TEncoding.ASCII);
    Check('depth.change.saved', Match(Load(Book), '^#depth 7\r$') and not Load(Book).Contains('#depth 3'), Flat(Load(Book)));
    Check('depth.change.one.line', Matches(Load(Book), '#depth') = 1, Flat(Load(Book)));
  finally
    Ed.Free;
  end;
  WithoutDepth(Db);
  NewFile(Db);
  Broken(Db, 'invalid', '#depth deep'#13#10'#unuse OldUnitZ'#13#10);
  Broken(Db, 'duplicate', '#depth 2'#13#10'#depth 9'#13#10'#unuse OldUnitZ'#13#10);
end;

procedure TV311GuiBookDepthTest.V311BookDepthCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311BookDepthCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiBookDepthTest);

end.