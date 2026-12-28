unit DLT.V311guiconv.StartupResponsive;

/// <summary>The main window answers within seconds while the engine works: at the start with a convert request, on the tab Unit Rules, and for the list of classes.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-startup-responsive.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V311guiconv.Editor;

type
  /// <summary>The main window answers within seconds while the engine works: at the start with a convert request, on the tab Unit Rules, and for the list of classes.</summary>
  [TestFixture]
  [Category('v311guiconv')]
  TV311GuiStartupResponsiveTest = class(TGuiFixture)
  strict private
    procedure Classes(pEd: TGuiEditor);
  protected
    /// <summary>The steps of the driver.</summary>
    procedure Drive; override;
  public
    /// <summary>Reports one check of the run.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311StartupResponsiveCheck(const pId: string);
  end;

implementation

uses
  System.Classes,
  Winapi.Messages,
  Winapi.Windows,
  System.IOUtils,
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  CHECKS: array[0..11] of string = (
    'fixture.index', 'main.window', 'startup.settled', 'startup.no.library.list', 'startup.form.answers', 'unitrules.harvest.fed',
    'unitrules.classified', 'unitrules.show.answers', 'classes.combo.found', 'classes.engine.ran', 'classes.load.answers', 'classes.loaded');

  LOAD_MS = 15_000; // every read of a list costs this much, so a read on the main thread shows
  LIMIT_MS = 8_000;
  STABLE_MS = 3_000;
  SHORT_MS = 300;
  COL_KIND = 0;
  COL_OLD = 1;
  COL_STATE = 4;

type
  { What was seen until the editor had nothing to do. }
  TWatched = record
    Settled: Boolean;
    Blocked: Int64; // the longest time in ms without any answer
    Calls: Integer;
    LibraryList: Boolean;
    During: string; // the engine calls that ran in that time
    function Text: string;
  end;

function TWatched.Text: string;
begin
  Result:= Format('settled=%s, longest time without an answer %d ms, engine calls %d, unit list of the library read=%s, during: %s',
    [BoolToStr(Settled, True), Blocked, Calls, BoolToStr(LibraryList, True), During]);
end;

function Watch(pEd: TGuiEditor; pSince: UInt64): TWatched;
begin
  Result:= Default(TWatched);
  var Longest: UInt64:= 0;
  var Answered: UInt64:= GetTickCount64;
  var Quiet: UInt64:= 0;
  var From: UInt64:= 0;
  Result.Settled:= pEd.Wait(SLOW_SEC,
    function: Boolean
    begin
      var State: NativeInt:= TGuiWin.Ask(pEd.Main, 'ConvRulesEditor.Busy');
      if State >= 0 then Answered:= GetTickCount64
      else if GetTickCount64 - Answered > Longest then
      begin
        Longest:= GetTickCount64 - Answered;
        From:= Answered;
      end;
      if (State <> 1) or (TGuiWin.Ask(pEd.Main, 'ConvRulesEditor.MainMenuHandle') <= 0) or (pEd.Engines > 0) then Quiet:= 0
      else if Quiet = 0 then Quiet:= GetTickCount64;
      Result:= (Quiet <> 0) and (GetTickCount64 - Quiet >= STABLE_MS);
    end);
  Result.Blocked:= Longest;
  for var C: TEngineCall in TGuiStage.Calls(pSince) do
  begin
    Inc(Result.Calls);
    if (C.Start < From + Longest) and (C.Finish > From) then Result.During:= Result.During + '[' + C.Args + '] ';
    if C.Args.Contains('kind=''unit''') and C.Args.Contains('library-Win') then Result.LibraryList:= True;
  end;
end;

function StateOf(pMain: HWND; const pUnit: string): string;
begin
  Result:= '';
  for var List: HWND in TGuiWin.FindShown(pMain, 'TListView') do
  begin
    var Old: TArray<string>:= TGuiWin.Column(List, COL_OLD);
    for var I: Integer:= 0 to High(Old) do
      if (Old[I] = pUnit) and (TGuiWin.Column(List, COL_KIND)[I] = '(used)') then Exit(TGuiWin.Column(List, COL_STATE)[I]);
  end;
end;

const
  THREAD_SUSPEND_RIGHT = $0002; // THREAD_SUSPEND_RESUME of winnt.h

function OpenThread(pAccess: DWORD; pInherit: BOOL; pId: DWORD): THandle; stdcall; external kernel32;

{ The planted fault frozen: the thread of the main window stands still for longer than the limit. }
procedure Freeze(pMain: HWND);
begin
  var Id: DWORD:= GetWindowThreadProcessId(pMain, nil);
  TThread.CreateAnonymousThread(
    procedure
    begin
      Sleep(SHORT_MS);
      var Thread: THandle:= OpenThread(THREAD_SUSPEND_RIGHT, False, Id);
      if Thread = 0 then Exit;
      SuspendThread(Thread);
      Sleep(2 * LIMIT_MS);
      ResumeThread(Thread);
      CloseHandle(Thread);
    end).Start;
end;

{ What the IDE plugin writes for one selected label. }
function Request(const pDir, pDb, pRules: string): string;
begin
  Result:= Format('{"schema":"convert-request/1","written":"2026-12-28T08:00:00","source":"gui-driver","ide_pid":%d,"scope":"selected",' +
    '"project_file":"%s\Fix.dproj","project_db":"%s","platform":"Win64","rules_folder":"%s","units":[{"pas":"%1:s\FixUnit.pas","dfm":"%1:s\FixUnit.dfm",' +
    '"form_class":"TFixForm","components":[{"name":"Label1","type":"TLabel"}]}]}', [GetCurrentProcessId, pDir, pDb, pRules]).Replace('\', '\\');
end;

procedure TV311GuiStartupResponsiveTest.Classes(pEd: TGuiEditor);
begin
  var Boxes: TWnds:= pEd.ClassBoxes;
  if not Check('classes.combo.found', Boxes <> nil, pEd.Forms) then Exit;
  var Since: UInt64:= GetTickCount64;
  if not Planted('nodrop') then PostMessage(Boxes[0], CB_SHOWDROPDOWN, 1, 0);
  TGuiWin.Pause(SHORT_MS);
  var Seen: TWatched:= Watch(pEd, Since);
  Check('classes.engine.ran', Seen.Calls > 0, Seen.Text);
  Check('classes.load.answers', (Seen.Calls > 0) and (Seen.Blocked < LIMIT_MS), Seen.Text);
  Check('classes.loaded', pEd.Status.Contains('classes available'), pEd.Status);
end;

procedure TV311GuiStartupResponsiveTest.Drive;
begin
  var Dir: string:= P('prj');
  var Db: string:= TGuiStage.Project(Dir, FIX_PAS, FIX_DFM);
  Check('fixture.index', TFile.Exists(Db));
  Put('rules\Fix.rules', '#convert Vcl.StdCtrls.TLabel -> Vcl.StdCtrls.TStaticText, Vcl.StdCtrls'#13#10'#link Caption <- Caption'#13#10);
  var Req: string:= P('req.json');
  TFile.WriteAllText(Req, Request(Dir, Db, P('rules')), TEncoding.ASCII);
  { the library is the index that takes long; the small project index answers at once }
  TGuiStage.Slow(if Planted('slowproject') then 'any' else 'any*library-Win', if Planted('unsettled') then 100 * LOAD_MS else LOAD_MS);
  var Since: UInt64:= GetTickCount64;
  var Ed: TGuiEditor:= TGuiEditor.Create(['--convert-request', Req, '--form', TPath.Combine(Dir, 'FixUnit.pas'), '--project-db', Db]);
  try
    if not Check('main.window', Ed.Main <> 0) then Exit;
    if Planted('tabfirst') then
    begin
      Watch(Ed, Since);
      Ed.ShowTab('Unit Rules');
    end;
    if Planted('frozen') then Freeze(Ed.Main);
    var Seen: TWatched:= Watch(Ed, Since);
    Check('startup.settled', Seen.Settled, Seen.Text);
    Check('startup.no.library.list', not Seen.LibraryList, Seen.Text);
    Check('startup.form.answers', Seen.Blocked < LIMIT_MS, Seen.Text);

    Since:= GetTickCount64;
    TGuiWin.ClickTab(Ed.Main, 'Unit Rules');
    TGuiWin.Pause(SHORT_MS);
    Seen:= Watch(Ed, Since);
    { the filter "Find missing" hides rows the library answers }
    for var Box: HWND in TGuiWin.Find(Ed.Main, 'TCheckBox', 'Find missing') do
      if SendMessage(Box, BM_GETCHECK, 0, 0) = BST_CHECKED then TGuiWin.Click(Box);
    Ed.Wait(STEP_SEC,
      function: Boolean
      begin
        Result:= StateOf(Ed.Main, 'Vcl.StdCtrls') <> '';
      end);
    var State: string:= StateOf(Ed.Main, if Planted('otherunit') then 'NoSuchUnit' else 'Vcl.StdCtrls');
    Check('unitrules.harvest.fed', State <> '', Ed.Status);
    Check('unitrules.classified', Match(State, '^(library|project|via scope.*)$'), State + ' ' + Ed.Status);
    Check('unitrules.show.answers', Seen.LibraryList and (Seen.Blocked < LIMIT_MS), Seen.Text);
    Classes(Ed);
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiStartupResponsiveTest.V311StartupResponsiveCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311StartupResponsiveCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiStartupResponsiveTest);

end.