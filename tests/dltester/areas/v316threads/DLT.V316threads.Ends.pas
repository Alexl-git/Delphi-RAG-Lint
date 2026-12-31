unit DLT.V316threads.Ends;

/// <summary>2.16 THREADS316: the settings program, the rule editor, the chart viewer and lint-all end cleanly while a thread of theirs runs.</summary>
/// <remarks>Category v316threads. ...Held: one thread is held before its first step (DLT.HeldThread) and the program is closed: it must neither leave
/// the thread alone nor wait for it without a limit. ...Often: the program is closed at another moment of its work each time, without a debugger;
/// DLTESTER_THREAD_RUNS = how often, 3 without it; DLTESTER_THREAD_REPORT = file for one line per program. Each program gets a folder of its own with a stand-in for the engine; no program of Windows is
/// started.</remarks>

interface

uses
  System.SysUtils,
  Winapi.Windows,
  DUnitX.TestFramework,
  DLT.HeldThread,
  DLT.T2c4.Common;

type
  /// <summary>Programs that end while their threads run.</summary>
  [TestFixture]
  [Category('v316threads')]
  TDLTV316threadsEndsTest = class
  strict private
    FFx: TC4Fx;
    class procedure HoldEach(const AExe, AArgs, AFolder: string; AMin: Integer; const AMakeStep: TFunc<Integer, TDLHeldStep>; AMayWait: Boolean = False); static;
    class procedure Often(const AExe, AArgs, AFolder: string; const AMakeStep: TFunc<Integer, TDLHeldStep>); static;
    function StageConfig: string;
    function StageViewer: string;
    class procedure WithEditor(const ABody: TProc); static;
  public
    /// <summary>Makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>WaitForThread runs what the thread hands to the main thread, lets its messages through and keeps its limit.</summary>
    [Test] procedure Wait_ServesTheThread;
    /// <summary>lint-all: every thread that starts, one after the other; the one that looks for endless rules is waited for with a limit and named.</summary>
    [Test] procedure LintAll_Held;
    /// <summary>lint-all, started and ended.</summary>
    [Test] procedure LintAll_Often;
    /// <summary>drag-lint-config: closed after Build All.</summary>
    [Test] procedure Config_Held;
    /// <summary>drag-lint-config: closed while the engine writes its log.</summary>
    [Test] procedure Config_Often;
    /// <summary>drag-lint-view: closed while it removes old folders.</summary>
    [Test] procedure Viewer_Held;
    /// <summary>drag-lint-view: closed at any moment after its window is there.</summary>
    [Test] procedure Viewer_Often;
    /// <summary>ConvRulesEditor: told to quit in a conversion whose worker has not taken a step.</summary>
    [Test] procedure Editor_Held;
    /// <summary>ConvRulesEditor: told to quit in a conversion.</summary>
    [Test] procedure Editor_Often;
    /// <summary>lsp --proxy: the client closes the session while a re-index the merge engine has started still runs; its watcher is waited for.</summary>
    [Test] procedure Proxy_ReindexWatcher;
    /// <summary>lsp --proxy: the relay ends with an error (no memory for a large message); the threads of the merge engine are waited for all the same.</summary>
    [Test] procedure Proxy_RelayError;
  end;

implementation

uses
  Winapi.CommCtrl,
  Winapi.Messages,
  System.IOUtils,
  DLT.Companions,
  DLT.GuiDriver,
  DLT.LspProxy,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4e.BuiltExes,
  DLT.T4e7.Common,
  DLT.T4f.Common,
  DLT.V311guiconv.ConvertTab,
  DLT.V311guiconv.Editor,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win,
  DLT.WorkDir;

const
  MOST        = 6;     { so many threads of a lint are held; it starts about 20 }
  ALL_THREADS = 20;    { more than any other of these programs starts }
  RUNS        = 3;
  REPORT_ENV  = 'DLTESTER_THREAD_REPORT';
  RUNS_ENV    = 'DLTESTER_THREAD_RUNS';
  SETTLE_MS   = 500;   { from the start of the thread to the order to close }
  END_LIMIT   = 30000; { closing takes at most some seconds; the rest is for a full machine }
  SPREAD_MS   = 137;   { each run is closed so much later than the one before }
  SPREAD_STEPS = 20;
  BUILD_LOG   = 2;     { page "Build log" of the settings program }
  APPLY_MS    = 20000;
  LOADER      = 'third_party\webview2\x64\WebView2Loader.dll';
  USER_DATA   = 'DRAGLINT_VIEW_USER_DATA';
  LINT_FAILED = 2;     { exit code of a lint that could not run; 0 and 1 = no findings, findings }
  MEMORY_LIMIT = 700 * 1024 * 1024; { the relay asks for 512 MB more in the middle of the message }
  UNHANDLED   = $0EEDFADE; { exit code of a program that an exception has ended on the spot }
  REINDEX_NOTE = 're-index started';
  WATCH_NOTE  = 'the thread that looks for rules that never end did not stop';

function InternalGetWindowText(AWnd: HWND; AText: PChar; ACount: Integer): Integer; stdcall; external user32 name 'InternalGetWindowText';

{ The caption as Windows keeps it, without asking the program. }
function Caption(AWnd: HWND): string;
var
  Buffer: array[0..MAX_PATH] of Char;
begin
  SetString(Result, Buffer, InternalGetWindowText(AWnd, Buffer, Length(Buffer)));
end;

function MainWindow(APid: DWORD; const AClass: string): HWND;
begin
  for var H: HWND in TGuiWin.Tops(APid) do
    if (TGuiWin.Cls(H) = AClass) and TGuiWin.Shown(H) then Exit(H);
  Result:= 0;
end;

{ Every message is posted at intervals until it has had its effect: one that comes while a window is being made is lost. }
function ConfigStep(ARun: Integer; AOften: Boolean): TDLHeldStep;
begin
  var Clicked: UInt64:= 0;
  var Asked  : UInt64:= 0;
  Result:=
    function(const AState: TDLHeldRun): Boolean
    begin
      Result:= False;
      var Now64: UInt64:= GetTickCount64;
      var Main: HWND:= MainWindow(AState.Pid, 'TMainForm');
      if Main = 0 then Exit;
      if Clicked > 0 then
      begin
        var Wait: UInt64:= if AOften then UInt64(ARun mod SPREAD_STEPS) * SPREAD_MS else SETTLE_MS;
        Result:= (AOften or (AState.Seen > 0)) and (Now64 - Clicked >= Wait);
        if Result then PostMessage(Main, WM_CLOSE, 0, 0);
        Exit;
      end;
      if Now64 - Asked < SETTLE_MS then Exit;
      Asked:= Now64;
      for var H: HWND in TGuiWin.Kids(Main) do
        if (TGuiWin.Cls(H) = 'TButton') and (Caption(H) = 'Build All') then
        begin
          PostMessage(H, BM_CLICK, 0, 0);
          Clicked:= Now64;
          Exit;
        end;
      for var H: HWND in TGuiWin.Kids(Main) do
        if (TGuiWin.Cls(H) = 'TPageControl') and (GetParent(H) <> Main) then PostMessage(H, TCM_SETCURFOCUS, BUILD_LOG, 0);
    end;
end;

function ViewerStep(ARun: Integer; AOften: Boolean): TDLHeldStep;
begin
  var Ready: UInt64:= 0;
  Result:=
    function(const AState: TDLHeldRun): Boolean
    begin
      var Main: HWND:= MainWindow(AState.Pid, 'TViewHostForm');
      if (Ready = 0) and (Main <> 0) and (AOften or (AState.Seen > 0)) then Ready:= GetTickCount64;
      Result:= (Ready > 0) and (GetTickCount64 - Ready >= (if AOften then UInt64(ARun mod SPREAD_STEPS) * SPREAD_MS else SETTLE_MS));
      if Result then PostMessage(Main, WM_CLOSE, 0, 0);
    end;
end;

{ One line for the file DLTESTER_THREAD_REPORT names; nothing without it. }
procedure Report(const ALine: string);
begin
  var Name: string:= GetEnvironmentVariable(REPORT_ENV);
  if Name <> '' then TFile.AppendAllText(Name, ALine + #13#10, TEncoding.ASCII);
end;

procedure TDLTV316threadsEndsTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v316threads');
end;

procedure TDLTV316threadsEndsTest.TearDownFixture;
begin
  FFx.Free;
end;

{ Holds one thread after the other, each in a run of its own; AMin = so many there are at least. AMayWait: some of them do work the program needs
  (a pump, a worker of a pool), so a wait for them without a limit is no fault. }
class procedure TDLTV316threadsEndsTest.HoldEach(const AExe, AArgs, AFolder: string; AMin: Integer; const AMakeStep: TFunc<Integer, TDLHeldStep>; AMayWait: Boolean);
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var Red: string:= '';
      var Lines: TArray<string>:= nil;
      var Count: Integer:= 0;
      var Plain: TDLHeldRun:= RunHeld(AExe, AArgs, AFolder, 0, AMakeStep(0));
      Assert.IsFalse(Plain.Hung or Plain.Held, 'without a held thread: ' + Plain.Text);
      for var N: Integer:= 1 to ALL_THREADS do
      begin
        var Run: TDLHeldRun:= RunHeld(AExe, AArgs, AFolder, N, AMakeStep(N));
        Insert(Format('%d: %s', [N, Run.Text]), Lines, Length(Lines));
        if not Run.Held then Break;
        Inc(Count);
        var BadEnd: Boolean:= Run.LeftAlone or Run.Crashed or Run.Hung or (Run.ExitCode <> Plain.ExitCode);
        if BadEnd or (Run.Released and not AMayWait) then Red:= Red + Format('%d ', [N]);
      end;
      var All: string:= string.Join(#13#10, Lines);
      Assert.IsTrue(Count >= AMin, 'the test held too few threads: ' + All);
      Assert.AreEqual('', Red, Format('threads left alone, waited for without a limit, or another exit code than %d:'#13#10'%s', [Plain.ExitCode, All]));
    end);
end;

function RunCount: Integer;
begin
  Result:= StrToIntDef(GetEnvironmentVariable(RUNS_ENV), RUNS);
end;

{ Starts and ends the program RunCount times. }
class procedure TDLTV316threadsEndsTest.Often(const AExe, AArgs, AFolder: string; const AMakeStep: TFunc<Integer, TDLHeldStep>);
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var Red: string:= '';
      var Longest: UInt64:= 0;
      var Code: Cardinal:= 0;
      for var N: Integer:= 1 to RunCount do
      begin
        var Run: TDLHeldRun:= RunFree(AExe, AArgs, AFolder, AMakeStep(N));
        if N = 1 then Code:= Run.ExitCode;
        if Run.EndMs > Longest then Longest:= Run.EndMs;
        { an exit code of 3 bits: an exception that ends a program has a large one }
        if Run.Hung or (Run.ExitCode > 7) or (Run.ExitCode <> Code) or (Run.EndMs > END_LIMIT) then Red:= Red + Format('%d: %s'#13#10, [N, Run.Text]);
      end;
      Report(Format('%s: %d starts and ends, exit code %d, longest end %d ms', [ExtractFileName(AExe), RunCount, Code, Longest]));
      Assert.AreEqual('', Red);
    end);
end;

procedure TDLTV316threadsEndsTest.Wait_ServesTheThread;
begin
  var OutDir: string:= FFx.P('wait');
  var Build: TDLProcResult:= TT4e7.HarnessBuild(TDLPaths.Repo('tests\threadends'), 'ThreadWait.dpr', '-NSSystem;Winapi', OutDir);
  var Exe: string:= OutDir + '\ThreadWait.exe';
  Assert.IsTrue(TFile.Exists(Exe), TT4e7.Tail(Build.StdOut, 6));
  var Run: TDLProcResult:= TDLProcess.Run(Exe, [], OutDir, END_LIMIT * 2);
  Assert.IsFalse(Run.TimedOut, 'the main thread and the thread wait for each other: ' + Run.Both);
  Assert.AreEqual('plain=ok synchronize=ok sendmessage=ok limit=ok left=ok', Run.StdOut.Trim.Replace(#13#10, ' '));
  Assert.AreEqual(0, Run.ExitCode);
end;

function EditorProject(AFx: TC4Fx): string;
begin
  Result:= AFx.P('editor');
  if TDirectory.Exists(Result) then Exit;
  TDirectory.CreateDirectory(Result + '\rules');
  TDLWorkDir.WriteAsciiCrlf(Result + '\rules\Fix.rules', WORK_BOOK);
  TDirectory.CreateDirectory(Result + '\prj');
  TGuiStage.Project(Result + '\prj', FIX_PAS, FIX_DFM);
end;

{ These watch the engine itself through the debugger of DLT.HeldThread, which writes into a 64-bit process only (kernel32 of a 32-bit one is elsewhere). }
procedure SkipOn32Bit;
begin
  if TDLCompanions.EngineIs32Bit then Assert.Pass('SKIP: this debugger stops a 64-bit engine only, kernel32 of a 32-bit process is at another address');
end;

{ A real index of one unit. }
function LintArgs(AFx: TC4Fx): string;
begin
  Result:= 'lint-all --jobs 1 --db "' + TT4fDb.Guard(EditorProject(AFx) + '\prj\_D-RAG\Fix.sqlite') + '"';
  var Plain: TDLHeldRun:= RunHeld(TT3.Exe, Result, AFx.Work, 0);
  var Text: string:= TDLWorkDir.ReadShared(AFx.Work + '\held.txt');
  Assert.IsTrue(Plain.ExitCode < LINT_FAILED, Plain.Text + #13#10 + Text);
  Assert.IsTrue(Text.Contains('file(s) scanned'), 'nothing was linted: ' + Text);
end;

{ Most threads of a lint are workers of the thread pool of the RTL: the run needs their results, so it waits for them without a limit, and that is
  right. The thread that looks for endless rules is known by the line about it. }
procedure TDLTV316threadsEndsTest.LintAll_Held;
begin
  SkipOn32Bit;
  var Args: string:= LintArgs(FFx);
  var Plain: TDLHeldRun:= RunHeld(TT3.Exe, Args, FFx.Work, 0);
  var Red: string:= '';
  var Lines: TArray<string>:= nil;
  var Named: Integer:= 0;
  for var N: Integer:= 1 to MOST do
  begin
    var Run: TDLHeldRun:= RunHeld(TT3.Exe, Args, FFx.Work, N);
    if not Run.Held then Break;
    var IsWatcher: Boolean:= TDLWorkDir.ReadShared(FFx.Work + '\held.txt').Contains(WATCH_NOTE);
    if IsWatcher then Inc(Named);
    Insert(Format('%d%s: %s', [N, (if IsWatcher then ' (named)' else ''), Run.Text]), Lines, Length(Lines));
    var BadEnd: Boolean:= Run.LeftAlone or Run.Crashed or Run.Hung or (Run.ExitCode <> Plain.ExitCode);
    if BadEnd or (IsWatcher and Run.Released) then Red:= Red + Format('%d ', [N]);
  end;
  var All: string:= string.Join(#13#10, Lines);
  Report('lint-all, one thread held:'#13#10 + All);
  Assert.AreEqual('', Red, All);
  Assert.AreEqual(1, Named, 'runs with the line about the thread that looks for endless rules:'#13#10 + All);
end;

procedure TDLTV316threadsEndsTest.LintAll_Often;
begin
  SkipOn32Bit;
  Often(TT3.Exe, LintArgs(FFx), FFx.Work, function(ARun: Integer): TDLHeldStep begin Result:= nil; end);
end;

{ A folder with the program, a stand-in for the engine and settings of its own. }
function TDLTV316threadsEndsTest.StageConfig: string;
begin
  Result:= FFx.P('config');
  if TDirectory.Exists(Result) then Exit; { a stand-in of the test before can still run }
  TDirectory.CreateDirectory(Result);
  var Built: string:= TDLPaths.Repo('src\config\Win64\Debug\drag-lint-config.exe');
  Assert.IsTrue(TFile.Exists(Built), 'not built: ' + Built);
  var Engine: string:= TC4Fx.CheckerExe('SlowEngine', 'System;Winapi');
  Assert.AreNotEqual('', Engine, 'SlowEngine did not compile');
  TDLCompanions.CopyShared(Built, Result + '\drag-lint-config.exe');
  TDLCompanions.CopyShared(Engine, Result + '\drag-lint.exe'); { just compiled: a virus scanner can have it open }
  TDLWorkDir.WriteAsciiCrlf(Result + '\drag-lint.json', Format('{"isolated": true, "settings": {"defaultPlatform": "Win64"}, "indexes": {"outDir": "%s", "sections": []}}',
    [Result.Replace('\', '\\')]));
end;

procedure TDLTV316threadsEndsTest.Config_Held;
begin
  var Dir: string:= StageConfig;
  HoldEach(Dir + '\drag-lint-config.exe', '--config "' + Dir + '\drag-lint.json"', Dir, 1, function(ARun: Integer): TDLHeldStep begin Result:= ConfigStep(ARun, False); end);
end;

procedure TDLTV316threadsEndsTest.Config_Often;
begin
  var Dir: string:= StageConfig;
  Often(Dir + '\drag-lint-config.exe', '--config "' + Dir + '\drag-lint.json"', Dir, function(ARun: Integer): TDLHeldStep begin Result:= ConfigStep(ARun, True); end);
end;

{ A folder with the program, its loader, a page and the folders of its browser. }
function TDLTV316threadsEndsTest.StageViewer: string;
begin
  Result:= FFx.P('viewer');
  SetEnvironmentVariable(USER_DATA, PChar(Result + '\data'));
  if TDirectory.Exists(Result) then Exit;
  TDirectory.CreateDirectory(Result);
  TDLCompanions.CopyShared(ViewHostExe, Result + '\drag-lint-view.exe');
  TDLCompanions.CopyShared(TDLPaths.Repo(LOADER), Result + '\WebView2Loader.dll');
  TDLWorkDir.WriteAsciiCrlf(Result + '\page.html', '<html><body>v316threads</body></html>');
end;

procedure TDLTV316threadsEndsTest.Viewer_Held;
begin
  var Dir: string:= StageViewer;
  try
    HoldEach(Dir + '\drag-lint-view.exe', '--bundle "' + Dir + '\page.html"', Dir, 1, function(ARun: Integer): TDLHeldStep begin Result:= ViewerStep(ARun, False); end);
  finally
    SetEnvironmentVariable(USER_DATA, nil);
  end;
end;

procedure TDLTV316threadsEndsTest.Viewer_Often;
begin
  var Dir: string:= StageViewer;
  try
    Often(Dir + '\drag-lint-view.exe', '--bundle "' + Dir + '\page.html"', Dir, function(ARun: Integer): TDLHeldStep begin Result:= ViewerStep(ARun, True); end);
  finally
    SetEnvironmentVariable(USER_DATA, nil);
  end;
end;

{ The editor's engine is slow in the call that writes, so the program is told to quit before a unit is changed, and the stand-in ends with the editor. }
class procedure TDLTV316threadsEndsTest.WithEditor(const ABody: TProc);
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      TGuiStage.Slow('convert-apply', APPLY_MS);
      try
        ABody();
      finally
        TGuiStage.Slow('none', 0);
      end;
    end);
end;

type
  { One editor with a unit, a book and the button Convert ready. }
  TReadyEditor = record
    Ed    : TGuiEditor;
    Tab   : TConvertTab;
    Cancel: HWND; { enabled exactly while a conversion runs }
    procedure Open(const AFolder: string);
    function StepAfter(AWaitMs: Cardinal; ANeedsThread: Boolean): TDLHeldStep;
  end;

procedure TReadyEditor.Open(const AFolder: string);
begin
  Ed:= TGuiEditor.Create([AFolder + '\rules\Fix.rules', '--project-db', AFolder + '\prj\_D-RAG\Fix.sqlite']);
  Assert.IsTrue(Ed.Main <> 0, 'no main window');
  Ed.Idle;
  Tab:= TConvertTab.Open(Ed);
  Assert.IsTrue(Tab.Found, Tab.Text);
  Tab.CheckAll;
  var Why: string:= Tab.Add(AFolder + '\prj\FixUnit.pas');
  Assert.AreEqual('', Why);
  Cancel:= Tab.Extra('Cancel');
  Assert.IsTrue(Cancel <> 0, 'no button Cancel');
  Assert.IsFalse(IsWindowEnabled(Cancel), 'Cancel is enabled before the run');
end;

{ Presses Convert and, so long after the run has begun, tells the program to quit, as nothing that asks first does. }
function TReadyEditor.StepAfter(AWaitMs: Cardinal; ANeedsThread: Boolean): TDLHeldStep;
begin
  var Button: HWND:= Tab.ConvertButton;
  var Stop: HWND:= Cancel;
  var MainThread: DWORD:= GetWindowThreadProcessId(Ed.Main);
  var Clicked: Boolean:= False;
  var Began: UInt64:= 0;
  Result:=
    function(const AState: TDLHeldRun): Boolean
    begin
      if not Clicked then PostMessage(Button, BM_CLICK, 0, 0);
      Clicked:= True;
      if (Began = 0) and IsWindowEnabled(Stop) and (AState.Held or not ANeedsThread) then Began:= GetTickCount64;
      Result:= (Began > 0) and (GetTickCount64 - Began >= AWaitMs);
      if Result then PostThreadMessage(MainThread, WM_QUIT, 0, 0);
    end;
end;

procedure TDLTV316threadsEndsTest.Editor_Held;
begin
  WithEditor(
    procedure
    var
      Ready: TReadyEditor;
    begin
      Ready:= Default(TReadyEditor);
      try
        Ready.Open(EditorProject(FFx));
        var Cancel: HWND:= Ready.Cancel;
        var Run: TDLHeldRun:= HoldIn(Ready.Ed.Pid, function: Boolean begin Result:= IsWindowEnabled(Cancel); end, Ready.StepAfter(SETTLE_MS, True));
        Assert.IsTrue(Run.Held, 'no worker was held: ' + Run.Text);
        Assert.IsFalse(Run.LeftAlone or Run.Crashed or Run.Released or Run.Hung, Run.Text);
        Assert.AreEqual<Cardinal>(0, Run.ExitCode, Run.Text);
      finally
        Ready.Ed.Free;
      end;
    end);
end;

procedure TDLTV316threadsEndsTest.Editor_Often;
begin
  WithEditor(
    procedure
    begin
      var Red: string:= '';
      var Longest: UInt64:= 0;
      for var N: Integer:= 1 to RunCount do
      begin
        var Ready: TReadyEditor:= Default(TReadyEditor);
        try
          Ready.Open(EditorProject(FFx));
          var Process: THandle:= OpenProcess(PROCESS_QUERY_INFORMATION or SYNCHRONIZE, False, Ready.Ed.Pid);
          try
            var Step: TDLHeldStep:= Ready.StepAfter(Cardinal(N mod SPREAD_STEPS) * SPREAD_MS, False);
            var Told: Boolean:= TGuiEditor.Wait(STEP_SEC, function: Boolean begin Result:= Step(Default(TDLHeldRun)); end);
            var Start: UInt64:= GetTickCount64;
            var Ended: Boolean:= WaitForSingleObject(Process, END_LIMIT) = WAIT_OBJECT_0;
            var Ms: UInt64:= GetTickCount64 - Start;
            var Code: DWORD;
            GetExitCodeProcess(Process, Code);
            if Ms > Longest then Longest:= Ms;
            if not Told or not Ended or (Code <> 0) then Red:= Red + Format('%d: told %s, ended %s, exit 0x%x, %d ms'#13#10, [N, BoolToStr(Told, True), BoolToStr(Ended, True), Code, Ms]);
          finally
            CloseHandle(Process);
          end;
        finally
          Ready.Ed.Free;
        end;
      end;
      Report(Format('ConvRulesEditor.exe: %d starts and ends, longest end %d ms', [RunCount, Longest]));
      Assert.AreEqual('', Red);
    end);
end;

procedure SendText(const ARun: TDLHeldRun; const AText: TBytes);
begin
  var Done: DWORD;
  WriteFile(ARun.Input, AText[0], Length(AText), Done, nil);
end;

{ Opens AFile, asks a hover, and tells the session to end once the re-index has started, or after REINDEX_MS when the held thread is in the way. }
function ReindexStep(const AFile, AOutput: string): TDLHeldStep;
const
  REINDEX_MS = 15000;
  OPEN_ASK = '{"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":"%s","languageId":"pascal","version":1,"text":%s}}}';
  HOVER_ASK = '{"jsonrpc":"2.0","id":7,"method":"textDocument/hover","params":{"textDocument":{"uri":"%s"},"position":{"line":0,"character":6}}}';
begin
  var Asked: UInt64:= 0;
  var Begun: UInt64:= 0;
  Result:=
    function(const AState: TDLHeldRun): Boolean
    begin
      if Asked = 0 then
      begin
        SendText(AState, TDLProxyWire.Frame(Format(OPEN_ASK, [TDLProxyWire.Uri(AFile), TDLProxyWire.JStr(TFile.ReadAllText(AFile))])));
        SendText(AState, TDLProxyWire.Frame(Format(HOVER_ASK, [TDLProxyWire.Uri(AFile)])));
        Asked:= GetTickCount64;
      end;
      if (Begun = 0) and TDLWorkDir.ReadShared(AOutput).Contains(REINDEX_NOTE) then Begun:= GetTickCount64;
      Result:= ((Begun > 0) and (GetTickCount64 - Begun >= SETTLE_MS)) or (GetTickCount64 - Asked >= REINDEX_MS);
    end;
end;

procedure TDLTV316threadsEndsTest.Proxy_ReindexWatcher;
begin
  SkipOn32Bit;
  var Stub: string:= FFx.P('stub') + '\LspStubServer.exe';
  var Build: TDLProcResult:= TT4e7.HarnessBuild(TDLPaths.Repo('tests\autotest\fixtures\lspproxy'), 'LspStubServer.dpr', '', FFx.P('stub'));
  Assert.IsTrue(TFile.Exists(Stub), TT4e7.Tail(Build.StdOut, 6));
  var Dir: string:= EditorProject(FFx) + '\prj';
  var Db: string:= TT4fDb.Guard(Dir + '\_D-RAG\Fix.sqlite');
  var Args: string:= Format('lsp --proxy --merge-hover --db "%s" --delphi-lsp "%s"', [Db, Stub]);
  var Output: string:= FFx.Work + '\held.txt';
  SetEnvironmentVariable('DRAGLINT_LSP_TEST_MARK_INCOMPLETE', PChar(Db));
  SetEnvironmentVariable('DRAGLINT_LSP_REINDEX_EXE', PChar(TC4Fx.CheckerExe('SlowEngine', 'System;Winapi')));
  try
    RunHeld(TT3.Exe, Args, FFx.Work, 0, ReindexStep(Dir + '\FixUnit.pas', Output));
    Assert.Contains(TDLWorkDir.ReadShared(Output), REINDEX_NOTE, 'control: no re-index, so no watcher');
    HoldEach(TT3.Exe, Args, FFx.Work, 6, function(ARun: Integer): TDLHeldStep begin Result:= ReindexStep(Dir + '\FixUnit.pas', Output); end, True);
  finally
    SetEnvironmentVariable('DRAGLINT_LSP_TEST_MARK_INCOMPLETE', nil);
    SetEnvironmentVariable('DRAGLINT_LSP_REINDEX_EXE', nil);
  end;
end;

{ The program may commit MEMORY_LIMIT in all from here on. }
procedure LimitMemory(APid: Cardinal);
begin
  var Job: THandle:= CreateJobObject(nil, nil);
  Win32Check(Job <> 0);
  var Process: THandle:= OpenProcess(PROCESS_SET_QUOTA or PROCESS_TERMINATE, False, APid);
  try
    Win32Check(Process <> 0);
    var Limits: TJobObjectExtendedLimitInformation:= Default(TJobObjectExtendedLimitInformation);
    Limits.BasicLimitInformation.LimitFlags:= JOB_OBJECT_LIMIT_PROCESS_MEMORY;
    Limits.ProcessMemoryLimit:= MEMORY_LIMIT;
    Win32Check(SetInformationJobObject(Job, JobObjectExtendedLimitInformation, @Limits, SizeOf(Limits)));
    Win32Check(AssignProcessToJobObject(Job, Process));
  finally
    CloseHandle(Process);
    CloseHandle(Job); { the limit stays as long as the program runs }
  end;
end;

procedure TDLTV316threadsEndsTest.Proxy_RelayError;
begin
  SkipOn32Bit;
  var Mark: string:= FFx.P('flood.done');
  var Args: string:= 'lsp --proxy --merge-diagnostics --delphi-lsp "' + TC4Fx.CheckerExe('FloodServer', 'System;Winapi') + '"';
  SetEnvironmentVariable('FLOOD_DONE', PChar(Mark));
  try
    var MakeStep: TFunc<Integer, TDLHeldStep>:=
      function(ARun: Integer): TDLHeldStep
      begin
        DeleteFile(PChar(Mark)); { of the run before; none in the first }  // dl:ok stat-gated-destructive@b8eb -- THREADS316: the check is in the step of the next run, it does not gate the delete
        var Limited: Boolean:= False;
        Result:=
          function(const AState: TDLHeldRun): Boolean
          begin
            if not Limited then LimitMemory(AState.Pid);
            Limited:= True;
            Result:= TFile.Exists(Mark);
          end;
      end;
    var Plain: TDLHeldRun:= RunHeld(TT3.Exe, Args, FFx.Work, 0, MakeStep(0));
    if Plain.ExitCode = UNHANDLED then Assert.Pass('SKIP: an engine with EurekaLog (a test build) ends on the spot; the released one ends through the RTL');
    HoldEach(TT3.Exe, Args, FFx.Work, 5, MakeStep, True);
    Assert.Contains(TDLWorkDir.ReadShared(FFx.Work + '\held.txt').ToLower, 'memory', 'control: the relay did not end with an error');
  finally
    SetEnvironmentVariable('FLOOD_DONE', nil);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV316threadsEndsTest);

end.
