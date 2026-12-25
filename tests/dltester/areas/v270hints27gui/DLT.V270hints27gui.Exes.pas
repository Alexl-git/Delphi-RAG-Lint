unit DLT.V270hints27gui.Exes;

/// <summary>The command line of the shipped GUI tools: help, version and unknown switches, answered with no window.</summary>
/// <remarks>Every run is on a desktop of its own, with redirected output and a time limit: an exe that opens a window or a
/// file dialog instead of answering is killed (only the process started here) and nothing shows on the user's screen.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One test per built exe; an exe that is not built fails.</summary>
  [TestFixture]
  [Category('v270hints27gui')]
  TDLTV270Hints27GuiTest = class
  strict private
    class procedure CheckTool(const pRelExe, pKnownSwitch, pKnownValue: string); static;
  public
    [Test] procedure FieldRepo;
    [Test] procedure FieldRepoStd;
    [Test] procedure Console;
    [Test] procedure ConvRulesEditor;
    [Test] procedure ViewHost;
    [Test] procedure ConfigTool;
    [Test] procedure ProjectSetup;
    [Test] procedure UriHandler;
    /// <summary>Started with no console and no redirected output, the help is a message box.</summary>
    [Test] procedure NoConsole_ShowsMessageBox;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.GuiDriver,
  DRagLint.Core.Model;

const
  RUN_MS = 15000;
  BOX_MS = 15000;
  POLL_MS = 100;
  EXIT_USAGE = 2;
  CONSOLE_EXE = 'src\tools\dl-console\Win64\Debug\dl-console.exe';
  { DRagLint.UI.CmdHelp's test seam, spelled out so the test compiles against a tree without that unit }
  ENV_FORCE_BOX = 'DRAGLINT_CMDHELP_BOX';

{ A shown dialog of class #32770 with this title, owned by the process, on this thread's desktop }
function HasBox(pPid: DWORD; const pTitle: string): Boolean;
var
  Pid: DWORD;
begin
  Result := False;
  var Wnd: HWND := FindWindowEx(0, 0, '#32770', PChar(pTitle));
  while (Wnd <> 0) and not Result do
  begin
    GetWindowThreadProcessId(Wnd, Pid);
    Result := Pid = pPid;
    Wnd := FindWindowEx(0, Wnd, '#32770', PChar(pTitle));
  end;
end;

class procedure TDLTV270Hints27GuiTest.CheckTool(const pRelExe, pKnownSwitch, pKnownValue: string);
var
  Exe: string;
begin
  Exe := TDLPaths.Repo(pRelExe);
  Assert.IsTrue(TFile.Exists(Exe), 'not built: ' + Exe);
  TDLGuiApp.OnOwnDesktop(
    procedure
    var
      Name: string;
      R: TDLProcResult;
    begin
      Name := ChangeFileExt(ExtractFileName(Exe), '');
      for var Switch: string in ['--help', '-h', '/?'] do
      begin
        R := TDLProcess.Run(Exe, [Switch], '', RUN_MS);
        Assert.IsFalse(R.TimedOut, Switch + ': did not end (a window or dialog is open)');
        Assert.AreEqual(0, R.ExitCode, Switch + ': exit code; ' + R.Both);
        Assert.Contains(R.StdOut, 'Usage:', Switch);
        Assert.Contains(R.StdOut, Name, Switch);
      end;
      R := TDLProcess.Run(Exe, ['--version'], '', RUN_MS);
      Assert.IsFalse(R.TimedOut, '--version: did not end');
      Assert.AreEqual(0, R.ExitCode, '--version: exit code; ' + R.Both);
      Assert.AreEqual(Name + ' ' + DRAGLINT_VERSION, Trim(R.StdOut));
      { a switch the tool already takes stays accepted, its value is not read as a switch }
      if pKnownSwitch <> '' then
      begin
        R := TDLProcess.Run(Exe, [pKnownSwitch, pKnownValue, '--version'], '', RUN_MS);
        Assert.AreEqual(0, R.ExitCode, pKnownSwitch + ' refused: ' + R.Both);
      end;
      R := TDLProcess.Run(Exe, ['--no-such-switch'], '', RUN_MS);
      Assert.IsFalse(R.TimedOut, 'unknown switch: did not end (a window or dialog is open)');
      Assert.AreEqual(EXIT_USAGE, R.ExitCode, 'unknown switch: exit code; ' + R.Both);
      Assert.Contains(R.StdErr, 'unknown switch: --no-such-switch');
      Assert.Contains(R.StdErr, 'Usage:');
    end);
end;

procedure TDLTV270Hints27GuiTest.FieldRepo;
begin
  CheckTool('src\tools\field-repo\dl-field-repo.exe', '--repo', 'x.dlrepo');
end;

procedure TDLTV270Hints27GuiTest.FieldRepoStd;
begin
  CheckTool('src\tools\field-repo\dl-field-repo-std.exe', '--db', 'x.sqlite');
end;

procedure TDLTV270Hints27GuiTest.Console;
begin
  CheckTool(CONSOLE_EXE, '--show', '--help');
end;

procedure TDLTV270Hints27GuiTest.ConvRulesEditor;
begin
  CheckTool('src\tools\convrules-editor\ConvRulesEditor.exe', '--from-platform', 'win32');
end;

procedure TDLTV270Hints27GuiTest.ViewHost;
begin
  CheckTool('src\tools\view-host\Win64\Debug\drag-lint-view.exe', '--theme', 'dark');
end;

procedure TDLTV270Hints27GuiTest.ConfigTool;
begin
  CheckTool('src\config\Win64\Debug\drag-lint-config.exe', '--config', 'x.json');
end;

procedure TDLTV270Hints27GuiTest.ProjectSetup;
begin
  CheckTool('src\tools\project-setup\dl-project-setup.exe', '--theme', 'dark');
end;

procedure TDLTV270Hints27GuiTest.UriHandler;
begin
  CheckTool('src\tools\uri-handler\Win64\Debug\drag-lint-open.exe', '', '');
end;

procedure TDLTV270Hints27GuiTest.NoConsole_ShowsMessageBox;
var
  Exe: string;
begin
  Exe := TDLPaths.Repo(CONSOLE_EXE);
  Assert.IsTrue(TFile.Exists(Exe), 'not built: ' + Exe);
  TDLGuiApp.OnOwnDesktop(
    procedure
    var
      Child: TDLAsyncProcess;
      Found: Boolean;
      Start: UInt64;
    begin
      SetEnvironmentVariable(ENV_FORCE_BOX, '1');
      Child := nil;
      try
        Child := TDLAsyncProcess.Start(Exe, ['--help']);
        Start := GetTickCount64;
        repeat
          Sleep(POLL_MS);
          Found := HasBox(Child.ProcessId, 'dl-console');
        until Found or not Child.Running or (GetTickCount64 - Start > BOX_MS);
        Assert.IsTrue(Found, 'no message box; the child ' + (if Child.Running then 'runs' else 'ended'));
      finally
        SetEnvironmentVariable(ENV_FORCE_BOX, nil);
        Child.Free;
      end;
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV270Hints27GuiTest);

end.
