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
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.Temp,
  DLT.GuiDriver;

const
  BUILD_MS = 300000;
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
var
  R: TDLProcResult;
begin
  FExe := TDLPaths.Repo('src\tools\dl-console\Win64\Debug\dl-console.exe');
  R := TDLProcess.Run(GetEnvironmentVariable('ComSpec'), ['/c', TDLPaths.Repo('build\build_dl_console.bat')], '', BUILD_MS);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.IsTrue(R.Both.Contains('OK: EurekaLog options injected'), 'build did not run the EurekaLog post-process: ' + R.Both);
  { never launch an exe without its EurekaLog options: it shows a modal 'no options on board' box }
  Assert.IsTrue(HasEurekaLogData(FExe), 'no ' + EL_DATA_RES + ' resource (EurekaLog options) in ' + FExe + ': not launched');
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
