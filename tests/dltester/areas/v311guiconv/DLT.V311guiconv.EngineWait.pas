unit DLT.V311guiconv.EngineWait;

/// <summary>The progress window of a slow engine call: Cancel ends the whole load, a fast load shows none, and a Save made under it is refused.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-engine-wait.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V311guiconv.Editor;

type
  /// <summary>The progress window of a slow engine call: Cancel ends the whole load, a fast load shows none, and a Save made under it is refused.</summary>
  [TestFixture]
  [Category('v311guiconv')]
  TV311GuiEngineWaitTest = class(TGuiFixture)
  strict private
    procedure Reload(const pDb, pForm: string);
    procedure SaveUnder(const pDb, pForm, pHow: string);
    procedure SlowLoad(const pDb, pForm: string);
  protected
    /// <summary>The steps of the driver.</summary>
    procedure Drive; override;
    function NeedsModal: Boolean; override;
  public
    /// <summary>Reports one check of the run.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311EngineWaitCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.DateUtils,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  CHECKS: array[0..15] of string = (
    'wait.main', 'wait.window.appears', 'wait.cancel.button', 'wait.cancel.closes', 'wait.cancel.stops.to.tree', 'wait.cancel.status',
    'wait.retry.after.cancel', 'wait.reload.no.window', 'wait.reload.query.cached', 'save.menu.under.progress', 'save.menu.not.run',
    'save.menu.refusal.reported', 'save.menu.idle.runs', 'save.key.under.progress', 'save.key.not.run', 'save.key.idle.runs');

  SLOW_MS = 45_000;
  SHOW_DELAY_MS = 400; // ConvRules.EngineWait.SHOW_DELAY_MS
  SLACK_MS = 50;
  EXCUSE_MS = 300; // an engine call this long may show the window
  WATCH_MS = 5_000;
  TRIES = 3;
  OLD_HOURS = -2;
  SLOW_BOOK = '#convert TcxButton -> TcxButton'#13#10'#link Caption <- Caption'#13#10;
  FAST_BOOK = '#convert TNoSuchClassXyz -> , NoSuchUnitXyz'#13#10'#link Caption <- Caption'#13#10'#convert TOtherXyz -> , NoSuchUnitXyz'#13#10'#link Caption <- Caption'#13#10;
  FORM_TEXT = 'object Fx: TFx'#13#10'  object B1: TcxButton'#13#10'  end'#13#10'  object N1: TNoSuchClassXyz'#13#10'  end'#13#10'  object N2: TOtherXyz'#13#10'  end'#13#10'end'#13#10;

procedure TV311GuiEngineWaitTest.SlowLoad(const pDb, pForm: string);
begin
  TGuiStage.Slow('none', 0);
  var Ed: TGuiEditor:= TGuiEditor.Create([Put('slow\Slow.rules', SLOW_BOOK), '--form', pForm, '--project-db', pDb]);
  try
    if not Check('wait.main', Ed.Main <> 0) then Exit;
    Ed.Idle;
    TGuiStage.Slow('proptree', SLOW_MS);
    var Why: string:= if Planted('noopen') then 'nothing opened' else Ed.OpenClass('TcxButton');
    var Window: HWND:= Ed.WaitCls(CLS_WAIT, STEP_SEC);
    Check('wait.window.appears', Window <> 0, Why);
    var Cancel: HWND:= TGuiWin.Button(Window, 'Cancel');
    Check('wait.cancel.button', Cancel <> 0, TGuiWin.Buttons(Window));
    if not Planted('nocancel') then TGuiWin.Click(Cancel);
    Check('wait.cancel.closes', (Window <> 0) and Ed.WaitGone(Window, SLOW_MS / MSecsPerSec / 2), Ed.Forms);
    if Planted('again') then Ed.OpenClass('TcxButton');
    Check('wait.cancel.stops.to.tree', (Window <> 0) and (Ed.WaitCls(CLS_WAIT, ABSENT_SEC) = 0), Ed.Forms);
    Check('wait.cancel.status', Ed.StatusIs('load cancelled'), Ed.Status);
    { a cancelled block counts as not loaded: the same double-click starts the engine again }
    Why:= Ed.OpenClass(if Planted('otherclass') then 'TNone' else 'TcxButton');
    Window:= Ed.WaitCls(CLS_WAIT, ABSENT_SEC * 10);
    Check('wait.retry.after.cancel', Window <> 0, Why);
    TGuiWin.Click(TGuiWin.Button(Window, 'Cancel'));
    Ed.WaitGone(Window, STEP_SEC);
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiEngineWaitTest.Reload(const pDb, pForm: string);
begin
  TGuiStage.Slow('none', 0);
  var Ed: TGuiEditor:= TGuiEditor.Create([Put('fast\Fast.rules', FAST_BOOK), '--form', pForm, '--project-db', pDb]);
  try
    Ed.Idle;
    var Quiet: Boolean:= False;
    var Excused: Boolean:= False;
    var Early: Boolean:= False;
    var Cached: Boolean:= True;
    var Trail: string:= '';
    Ed.OpenClass('TNoSuchClassXyz');
    Ed.WaitStatus('Loaded TNoSuchClassXyz', STEP_SEC);
    Ed.Idle;
    for var I: Integer:= 1 to TRIES do
    begin
      if Planted('slowreload') or Planted('longdelay') then TGuiStage.Slow('proptree', ABSENT_SEC * 1_000);
      var Start: UInt64:= GetTickCount64;
      Ed.OpenClass('TOtherXyz');
      Ed.WaitStatus('Loaded TOtherXyz', STEP_SEC);
      Ed.Idle;
      Ed.ShowTab('Classes');
      if not Planted('slowreload') then Start:= GetTickCount64;
      Ed.OpenClass(if Planted('longdelay') then 'TcxButton' else 'TNoSuchClassXyz');
      var SeenAt: Int64:= -1;
      while GetTickCount64 - Start < WATCH_MS do
      begin
        if (SeenAt < 0) and (Ed.WaitCls(CLS_WAIT, 0) <> 0) then SeenAt:= GetTickCount64 - Start;
        TGuiWin.Pause(10);
      end;
      Ed.WaitStatus('Loaded TNoSuchClassXyz', STEP_SEC);
      Ed.Idle;
      var Calls: TArray<TEngineCall>:= TGuiStage.Calls(Start);
      var Life: Int64:= if Length(Calls) = 1 then Int64(Calls[0].Finish - Calls[0].Start) else -1;
      Trail:= Trail + Format('[try %d: calls %d, %d ms, window at %d ms, %s] ', [I, Length(Calls), Life, SeenAt, Ed.Status]);
      Cached:= Cached and (Length(Calls) = 1);
      Early:= Early or ((SeenAt >= 0) and (SeenAt < (if Planted('longdelay') then WATCH_MS else SHOW_DELAY_MS) - SLACK_MS));
      Excused:= Excused or ((SeenAt >= 0) and (Life >= EXCUSE_MS));
      if (SeenAt < 0) and (Length(Calls) > 0) and Ed.StatusIs('Loaded TNoSuchClassXyz') then
      begin
        Quiet:= True;
        Break;
      end;
    end;
    { on a full machine the one call alone can take longer than the delay of the window }
    Check('wait.reload.no.window', not Early and (Quiet or (Excused and Cached)), Trail);
    Check('wait.reload.query.cached', Cached, Trail);
  finally
    Ed.Free;
  end;
end;

{ Name, size and time of every file beside the book. }
function Files(const pDir: string): string;
begin
  Result:= '';
  for var F: string in TDirectory.GetFiles(pDir) do Result:= Result + Format('%s %s %d; ', [ExtractFileName(F), DateToISO8601(TFile.GetLastWriteTimeUtc(F)), TFile.GetSize(F)]);
end;

{ Whether the engine reads a class tree now. }
function TreeRuns(pSince: UInt64): Boolean;
begin
  Result:= False;
  for var C: TEngineCall in TGuiStage.Calls(pSince) do Result:= Result or ((C.Finish = 0) and C.Args.Contains('proptree'));
end;

procedure TV311GuiEngineWaitTest.SaveUnder(const pDb, pForm, pHow: string);
begin
  TGuiStage.Slow('none', 0);
  { a folder of its own: with a second book of the class the editor would ask which one }
  var Book: string:= Put('save-' + pHow + '\Save.rules', SLOW_BOOK);
  TFile.SetLastWriteTime(Book, IncHour(Now, OLD_HOURS));
  var Dir: string:= ExtractFileDir(Book);
  var ByKey: Boolean:= pHow = 'key';
  var Ed: TGuiEditor:= TGuiEditor.Create([Book, '--form', pForm, '--project-db', pDb]);
  try
    Ed.Idle;
    var Before: string:= Files(Dir);
    TGuiStage.Slow('proptree', SLOW_MS);
    var Since: UInt64:= GetTickCount64;
    if not Planted('noload') then Ed.OpenClass('TcxButton');
    { a short call before the slow one can show a window of its own }
    var Window: HWND:= 0;
    Ed.Wait(STEP_SEC,
      function: Boolean
      begin
        Window:= Ed.WaitCls(CLS_WAIT, 0);
        Result:= (Window <> 0) and not IsWindowEnabled(Ed.Main) and TreeRuns(Since);
      end);
    { a key goes to the window in front, and that is the progress window }
    var Issued: Boolean:= if ByKey then TGuiWin.CtrlKey(Window, 'S') else Ed.Menu('File|Save');
    if not Check(Format('save.%s.under.progress', [pHow]), Issued and (Window <> 0) and not IsWindowEnabled(Ed.Main), Format('issued=%s enabled=%s %s', [BoolToStr(Issued, True), BoolToStr(IsWindowEnabled(Ed.Main), True), Ed.Forms])) then Exit;
    var Opened: string:= '';
    Ed.Wait(ABSENT_SEC,
      function: Boolean
      begin
        if (Ed.WaitCls(CLS_DIALOG, 0) <> 0) or (Ed.WaitCls(CLS_MESSAGE, 0) <> 0) then Opened:= Ed.Forms;
        Result:= Opened <> '';
      end);
    TGuiWin.Click(TGuiWin.Button(Window, 'Cancel'));
    Ed.WaitGone(Window, STEP_SEC);
    if Planted('saveafter') then
    begin
      Ed.Idle;
      Ed.Menu('File|Save');
      TGuiStage.Slow('none', 0);
    end;
    Ed.Idle;
    Check(Format('save.%s.not.run', [pHow]), (Files(Dir) = Before) and (Opened = ''), Files(Dir) + Opened);
    if not ByKey then
      Check('save.menu.refusal.reported', Ed.StatusIs('Save was NOT run: it was clicked while the editor was busy \(.+\)\. Click it again\.$'), Ed.Status);
    TGuiStage.Slow('none', 0);
    Before:= Files(Dir);
    if not Planted('nosave') then
      if ByKey then TGuiWin.CtrlKey(Ed.Main, 'S') else Ed.Menu('File|Save');
    var Ran: Boolean:= Ed.Wait(STEP_SEC,
      function: Boolean
      begin
        Result:= Files(Dir) <> Before;
      end);
    Check(Format('save.%s.idle.runs', [pHow]), Ran, Ed.Status);
  finally
    Ed.Free;
  end;
end;

function TV311GuiEngineWaitTest.NeedsModal: Boolean;
begin
  Result:= True;
end;

procedure TV311GuiEngineWaitTest.Drive;
begin
  var Db: string:= TGuiStage.Project(P('prj'), FIX_PAS, FIX_DFM);
  var Form: string:= Put('form\Fx.dfm', FORM_TEXT);
  SlowLoad(Db, Form);
  Reload(Db, Form);
  SaveUnder(Db, Form, 'menu');
  SaveUnder(Db, Form, 'key');
end;

procedure TV311GuiEngineWaitTest.V311EngineWaitCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311EngineWaitCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiEngineWaitTest);

end.