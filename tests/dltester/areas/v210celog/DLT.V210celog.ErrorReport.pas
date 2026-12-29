unit DLT.V210celog.ErrorReport;

/// <summary>Error reports of dl-console.exe (EurekaLog, lane v210 CELOG): the console is built by
/// build\build_dl_console.bat (msbuild + the ecc32 post-process), LAUNCHED, and its bug report file is read.</summary>
/// <remarks>Category v170console, not v210celog: the fixture builds the same exe as DLT.V170console.Gui, and two shards
/// building one exe at once would race; one category runs the two fixtures one after the other in one process.
/// The console runs with <c>--test-names</c> (no dialog: report written, exit code 3) and <c>--error-log-dir</c> (a
/// private folder, never the owner's %LOCALAPPDATA%\drag-lint\logs). White-box on the raise line: the source line
/// marked CELOG-RAISE in DRagLint.Console.ErrorReport.pas.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The launched console writes a bug report with unit and line, and only when something was raised.</summary>
  [TestFixture]
  [Category('v170console')]
  TDLTV210CelogErrorReportTest = class
  strict private
    FExe: string;
  public
    /// <summary>Builds the console (msbuild + EurekaLog post-process) and asserts the post-process ran (build output and the
    /// ELDATA resource) BEFORE any launch: an exe built by
    /// msbuild alone carries EurekaLog's code without its options and does not start.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary><c>--test-raise</c> under <c>--test-names</c>: no dialog, exit code 3, and dl-console-&lt;yyyymmdd&gt;.el
    /// names the exception class, the unit file and the line of the raise.</summary>
    [Test] procedure Raise_WritesReportWithUnitAndLine;
    /// <summary>Positive control: the same run without <c>--test-raise</c> closes with exit code 0 and writes no
    /// report.</summary>
    [Test] procedure NoRaise_WritesNoReport;
    /// <summary>Every program of the repository with EurekaLog names DRagLint.Core.EurekaLogStart directly before ExceptionLog7 and
    /// DRagLint.Core.EurekaLogStarted directly behind it; without them EurekaLog 7.17 can hang the start for ever. Controls: a planted program without
    /// them is found, and the scan sees the engine, the console, the viewer and this tester.</summary>
    [Test] procedure EveryProgramWithEurekaLogStartsWithoutItsThread;
    /// <summary>On a full machine a thread can need seconds for its first step. A thread of the program that is held for three seconds at the start
    /// is still there afterwards, and the program then runs to its end. EurekaLog 7.17 ended such threads by force; one that held the lock for loading
    /// DLLs took it along, and the program hung for ever. Program: this tester with --status, its own start units are the ones of the other
    /// programs. Control: the thread was really held.</summary>
    [Test]
    [TestCase('First thread', '1')]
    [TestCase('Second thread', '2')]
    procedure SlowThreadsAtTheStartAreNotEnded(pNo: Integer);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.Temp,
  DLT.GuiDriver,
  DLT.T4e.BuiltExes;

const
  REPORT_WAIT_MS = 30000;
  POLL_MS = 100;
  CLOSE_MS = 15000;
  { longer than the console's 500 ms --test-raise delay, so a missing raise is not a timing accident }
  QUIET_MS = 2000;
  EXIT_ERROR_LOGGED = 3;
  RAISE_MARK = 'CELOG-RAISE';
  RAISE_UNIT = 'DRagLint.Console.ErrorReport.pas';
  RAISE_CLASS = 'EDLConsoleTestRaise';
  REPORT_MASK = 'dl-console-*.el';
  EL_DATA_RES = 'ELDATA';

{ ecc32 --el_alter_exe writes the options as RT_RCDATA 'ELDATA'; an exe built by msbuild alone has none }
function HasEurekaLogData(const pExe: string): Boolean;
var
  Module: HMODULE;
begin
  Module := LoadLibraryEx(PChar(pExe), 0, LOAD_LIBRARY_AS_DATAFILE);
  if Module = 0 then
    Exit(False);
  try
    Result := FindResource(Module, EL_DATA_RES, RT_RCDATA) <> 0;
  finally
    FreeLibrary(Module);
  end;
end;

procedure TDLTV210CelogErrorReportTest.SetupFixture;
begin
  FExe := DlConsoleExe;
  { never launch an exe without its EurekaLog options: it shows a modal 'no options on board' box }
  Assert.IsTrue(HasEurekaLogData(FExe), 'no ' + EL_DATA_RES + ' resource (EurekaLog options) in ' + FExe + ': not launched');
end;

{ True = the program has no EurekaLog, or the two units stand around it. }
function StartsSafely(const pSource: string): Boolean;
begin
  Result := not TRegEx.IsMatch(pSource, '(?m)^\s*ExceptionLog7\s*,') or
    TRegEx.IsMatch(pSource, '(?m)^\s*DRagLint\.Core\.EurekaLogStart in [^\r\n]*\r?\n\s*ExceptionLog7\s*,\s*\r?\n\s*DRagLint\.Core\.EurekaLogStarted in ');
end;

procedure TDLTV210CelogErrorReportTest.EveryProgramWithEurekaLogStartsWithoutItsThread;
begin
  Assert.IsFalse(StartsSafely('uses'#13#10'  EMemLeaks,'#13#10'  ExceptionLog7,'#13#10'  Vcl.Forms;'), 'control: a program without the two units');
  var Seen: TArray<string> := [];
  for var Root: string in ['src', 'tests'] do
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo(Root), '*.dpr', TSearchOption.soAllDirectories) do
    begin
      if F.ToLower.Contains('\fixtures\') then
        Continue;
      var Source: string := TFile.ReadAllText(F, TEncoding.ANSI);
      if not Source.Contains('ExceptionLog7') then
        Continue;
      Seen := Seen + [TPath.GetFileName(F)];
      Assert.IsTrue(StartsSafely(Source), F + ' starts EurekaLog without DRagLint.Core.EurekaLogStart before and DRagLint.Core.EurekaLogStarted behind it');
    end;
  for var Name: string in ['drag-lint.dpr', 'dl-console.dpr', 'drag-lint-view.dpr', 'DLTester1.dpr'] do
    Assert.IsTrue(MatchText(Name, Seen), 'control: the scan has not seen ' + Name + '; ' + string.Join(' ', Seen));
end;

type
  { What became of the thread that was held }
  THeldThread = record
    Held, EndedWhileHeld, ProgramEnded: Boolean;
    ExitCode: DWORD;
  end;

{ Starts pExe under a debugger and holds the pNo-th thread that begins in the program's own code. }
function HoldThreadAtStart(const pExe, pArgs: string; pNo: Integer): THeldThread;
const
  HOLD_MS = 3000;
  LIMIT_MS = 60000;
  EVENT_MS = 50;
  THREAD_NAME = $406D1388; { the exception that only names a thread }
begin
  Result := Default(THeldThread);
  var Si: TStartupInfo := Default(TStartupInfo);
  var Pi: TProcessInformation;
  Si.cb := SizeOf(Si);
  var Cmd: string := '"' + pExe + '" ' + pArgs;
  UniqueString(Cmd);
  Win32Check(CreateProcess(nil, PChar(Cmd), nil, nil, False, DEBUG_ONLY_THIS_PROCESS or CREATE_NO_WINDOW, nil, nil, Si, Pi));
  try
    var Base: NativeUInt := 0;
    var Size: NativeUInt := 0;
    var Seen: Integer := 0;
    var HeldId: DWORD := 0;
    var HeldThread: THandle := 0;
    var HeldAt: UInt64 := 0;
    var Start: UInt64 := GetTickCount64;
    while not Result.ProgramEnded and (GetTickCount64 - Start < LIMIT_MS) do
    begin
      if (HeldThread <> 0) and (GetTickCount64 - HeldAt >= HOLD_MS) then
      begin
        ResumeThread(HeldThread);
        HeldThread := 0;
      end;
      var E: TDebugEvent;
      if not WaitForDebugEvent(E, EVENT_MS) then
        Continue;
      var Answer: DWORD := DBG_CONTINUE;
      case E.dwDebugEventCode of
        CREATE_PROCESS_DEBUG_EVENT:
          begin
            Base := NativeUInt(E.CreateProcessInfo.lpBaseOfImage);
            var Dos: TImageDosHeader;
            var Nt: TImageNtHeaders;
            var Got: NativeUInt;
            Win32Check(ReadProcessMemory(Pi.hProcess, Pointer(Base), @Dos, SizeOf(Dos), Got));
            Win32Check(ReadProcessMemory(Pi.hProcess, Pointer(Base + NativeUInt(Dos._lfanew)), @Nt, SizeOf(Nt), Got));
            Size := Nt.OptionalHeader.SizeOfImage;
            CloseHandle(E.CreateProcessInfo.hFile);
          end;
        CREATE_THREAD_DEBUG_EVENT:
          begin
            var Entry: NativeUInt := NativeUInt(E.CreateThread.lpStartAddress);
            if (Entry >= Base) and (Entry < Base + Size) then
            begin
              Inc(Seen);
              if Seen = pNo then
              begin
                HeldThread := E.CreateThread.hThread;
                HeldId := E.dwThreadId;
                HeldAt := GetTickCount64;
                Result.Held := SuspendThread(HeldThread) <> DWORD(-1);
              end;
            end;
          end;
        EXIT_THREAD_DEBUG_EVENT:
          if (E.dwThreadId = HeldId) and (HeldThread <> 0) then
          begin
            { the end of the program ends it too, with the exit code of the program }
            Result.EndedWhileHeld := E.ExitThread.dwExitCode = 0;
            HeldThread := 0;
          end;
        LOAD_DLL_DEBUG_EVENT:
          CloseHandle(E.LoadDll.hFile);
        EXCEPTION_DEBUG_EVENT:
          if (E.Exception.ExceptionRecord.ExceptionCode <> STATUS_BREAKPOINT) and (E.Exception.ExceptionRecord.ExceptionCode <> THREAD_NAME) then
            Answer := DBG_EXCEPTION_NOT_HANDLED;
        EXIT_PROCESS_DEBUG_EVENT:
          begin
            Result.ProgramEnded := True;
            Result.ExitCode := E.ExitProcess.dwExitCode;
          end;
      end;
      ContinueDebugEvent(E.dwProcessId, E.dwThreadId, Answer);
    end;
    if not Result.ProgramEnded then
      TerminateProcess(Pi.hProcess, 1);
  finally
    CloseHandle(Pi.hThread);
    CloseHandle(Pi.hProcess);
  end;
end;

procedure TDLTV210CelogErrorReportTest.SlowThreadsAtTheStartAreNotEnded(pNo: Integer);
begin
  var Got: THeldThread := HoldThreadAtStart(ParamStr(0), '--status --pid 1', pNo); { no such tester: exit code 1 }
  Assert.IsTrue(Got.Held, 'control: the program started no such thread');
  Assert.IsFalse(Got.EndedWhileHeld, 'the thread was ended by force while it was held');
  Assert.IsTrue(Got.ProgramEnded, 'the program did not come to its end');
  Assert.AreEqual(1, Integer(Got.ExitCode), 'control: only with this exit code the two ends of a thread can be told apart');
end;

function NewLogDir(const pTest: string): string;
begin
  Result := TPath.Combine(TDLTemp.NewTestDir('V210CelogErrorReport', pTest), 'logs');
end;

{ The report file in pDir, '' when there is none }
function Report(const pDir: string): string;
var
  Files: TArray<string>;
begin
  Result := '';
  if not TDirectory.Exists(pDir) then
    Exit;
  Files := TDirectory.GetFiles(pDir, REPORT_MASK);
  if Length(Files) > 0 then
    Result := Files[0];
end;

function RaiseLine: Integer;
var
  Lines: TArray<string>;
begin
  Lines := TFile.ReadAllLines(TDLPaths.Repo('src\tools\dl-console\' + RAISE_UNIT));
  for var I := 0 to High(Lines) do
    if Lines[I].Contains(RAISE_MARK) then
      Exit(I + 1);
  Result := 0;
end;

procedure TDLTV210CelogErrorReportTest.Raise_WritesReportWithUnitAndLine;
var
  Dir, Log, Text: string;
  Line, Code: Integer;
  App: TDLGuiApp;
  Waited: Cardinal;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      Line := RaiseLine;
      Assert.IsTrue(Line > 0, 'no ' + RAISE_MARK + ' line in ' + RAISE_UNIT);
      Dir := NewLogDir('raise');
      App := TDLGuiApp.Create(FExe, ['--test-names', '--test-raise', '--error-log-dir', Dir, '--engine', TDLPaths.EngineExe]);
      try
        Waited := 0;
        while (Report(Dir) = '') and (Waited < REPORT_WAIT_MS) do
        begin
          Sleep(POLL_MS);
          Inc(Waited, POLL_MS);
        end;
        Code := App.Close(CLOSE_MS);
      finally
        App.Free;
      end;
      Log := Report(Dir);
      Assert.IsTrue(Log <> '', 'no ' + REPORT_MASK + ' in ' + Dir);
      Assert.AreEqual(EXIT_ERROR_LOGGED, Code, 'a test run must end after writing the report (no dialog)');
      Assert.AreEqual('dl-console-' + FormatDateTime('yyyymmdd', Date) + '.el', TPath.GetFileName(Log));
      Text := TFile.ReadAllText(Log);
      Assert.IsTrue(Text.Contains(RAISE_CLASS), 'no ' + RAISE_CLASS + ' in the report');
      { the call stack row of the raise: |<unit file>|<unit>|<class>|<routine>|<line>[<offset>]| }
      Assert.IsTrue(Text.Contains('|' + RAISE_UNIT + '|'), 'no ' + RAISE_UNIT + ' in the call stack');
      Assert.IsTrue(Text.Contains('|TimerFired'), 'no TimerFired in the call stack');
      Assert.IsTrue(Text.Contains('|' + IntToStr(Line) + '['), Format('no line %d in the call stack', [Line]));
    end);
end;

procedure TDLTV210CelogErrorReportTest.NoRaise_WritesNoReport;
var
  Dir: string;
  Code: Integer;
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      Dir := NewLogDir('noraise');
      App := TDLGuiApp.Create(FExe, ['--test-names', '--error-log-dir', Dir, '--engine', TDLPaths.EngineExe]);
      try
        Sleep(QUIET_MS);
        Code := App.Close(CLOSE_MS);
      finally
        App.Free;
      end;
      Assert.AreEqual(0, Code);
      Assert.AreEqual('', Report(Dir), 'a run without an exception wrote a report');
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV210CelogErrorReportTest);

end.
