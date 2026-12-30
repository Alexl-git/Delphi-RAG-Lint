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
    /// <summary>A program with EurekaLog starts no thread before its first line, so none can be ended by force (hang at the start) and none can take
    /// its first step after the RTL has freed its memory (exit code 0xC0000005, seen once in about 30,000 starts of a full machine). Program: this
    /// tester with --status, its start units are the ones of the other programs. Control: the same count sees the thread of an index run.</summary>
    [Test] procedure EurekaLogStartsNoThread;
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

{ Runs pExe under a debugger. The number of threads that begin in the program's own code, the main thread not counted. }
function ThreadsOf(const pExe, pArgs: string; out pExitCode: Integer): Integer;
const
  LIMIT_MS = 60000;
  EVENT_MS = 50;
  THREAD_NAME = $406D1388; { the exception that only names a thread }
begin
  Result := 0;
  pExitCode := -1; { not ended }
  var Si: TStartupInfo := Default(TStartupInfo);
  var Pi: TProcessInformation;
  Si.cb := SizeOf(Si);
  var Cmd: string := '"' + pExe + '" ' + pArgs;
  UniqueString(Cmd);
  Win32Check(CreateProcess(PChar(pExe), PChar(Cmd), nil, nil, False, DEBUG_ONLY_THIS_PROCESS or CREATE_NO_WINDOW, nil, nil, Si, Pi));
  try
    var Base: NativeUInt := 0;
    var Size: NativeUInt := 0;
    var Ended: Boolean := False;
    var Start: UInt64 := GetTickCount64;
    while not Ended and (GetTickCount64 - Start < LIMIT_MS) do
    begin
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
              Inc(Result);
          end;
        LOAD_DLL_DEBUG_EVENT:
          CloseHandle(E.LoadDll.hFile);
        EXCEPTION_DEBUG_EVENT:
          if (E.Exception.ExceptionRecord.ExceptionCode <> STATUS_BREAKPOINT) and (E.Exception.ExceptionRecord.ExceptionCode <> THREAD_NAME) then
            Answer := DBG_EXCEPTION_NOT_HANDLED;
        EXIT_PROCESS_DEBUG_EVENT:
          begin
            Ended := True;
            pExitCode := Integer(E.ExitProcess.dwExitCode);
          end;
      end;
      ContinueDebugEvent(E.dwProcessId, E.dwThreadId, Answer);
    end;
    if not Ended then
    begin
      TerminateProcess(Pi.hProcess, 1);
      Assert.Fail('the program did not come to its end: ' + Cmd);
    end;
  finally
    CloseHandle(Pi.hThread);
    CloseHandle(Pi.hProcess);
  end;
end;

procedure TDLTV210CelogErrorReportTest.EurekaLogStartsNoThread;
var
  Code: Integer;
begin
  var Dir: string := TDLTemp.NewTestDir('V210CelogErrorReport', 'threads');
  TFile.WriteAllText(TPath.Combine(Dir, 'U1.pas'), 'unit U1;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
  Assert.IsTrue(ThreadsOf(TDLPaths.EngineExe, Format('index "%s" --db "%s"', [Dir, TPath.Combine(Dir, 'u.sqlite')]), Code) > 0,
    'control: the count has not seen the thread of an index run');
  Assert.AreEqual(0, ThreadsOf(ParamStr(0), '--status --pid 1', Code), 'EurekaLog started a thread of its own');
  Assert.AreEqual(1, Code, 'control: no such tester, so exit code 1');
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
