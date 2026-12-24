unit DLT.V240viewel24.DeadParent;

/// <summary>drag-lint-view.exe started with a --parent-hwnd that names no window (the parent frame closed, or was
/// recreated, before the host started) exits 0, "parent gone", at once (lane v240 VIEWEL24).</summary>
/// <remarks>Black-box on the built host src\tools\view-host\Win64\Debug\drag-lint-view.exe (build\build_view_host.bat),
/// copied with the x64 WebView2Loader.dll (env DRAGLINT_WEBVIEW2_LOADER or third_party\webview2\x64) into a temp folder,
/// so the run reaches the window code. Before the fix the host docked into the dead handle: VCL's CreateWnd raised
/// EOSError 1400 "Invalid window handle" at TViewHostForm.CreateHost (Visible := True) and the error dialog waited for
/// a click, so the run timed out. Positive control: a malformed --parent-hwnd exits 2 (usage) in the same harness.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The host never docks into a parent window that does not exist.</summary>
  [TestFixture]
  [Category('v240viewel24')]
  TDLTV240Viewel24Test = class
  private
    FDir: string;
    FExe: string;
  public
    /// <summary>Copies the built host and its WebView2 loader into a fresh temp folder; fails when either is missing.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the temp folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A --parent-hwnd naming no window exits 0 (parent gone) before the timeout, without a dialog.</summary>
    [Test] procedure DeadParentHwnd_ExitsZero;
    /// <summary>Positive control: a --parent-hwnd that is not a number exits 2 (usage).</summary>
    [Test] procedure MalformedParentHwnd_ExitsUsage;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.GuiDriver,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

const
  HOST_REL = 'src\tools\view-host\Win64\Debug\drag-lint-view.exe';
  LOADER_REL = 'third_party\webview2\x64\WebView2Loader.dll';
  HOST_EXE = 'drag-lint-view.exe';
  LOADER_DLL = 'WebView2Loader.dll';
  RUN_TIMEOUT_MS = 20000;
  { a handle value no window has: user handles are 32-bit indexes, this one is far above any live table entry }
  DEAD_HWND = '305419896';
  EXIT_OK = 0;
  EXIT_USAGE = 2;

procedure TDLTV240Viewel24Test.SetupFixture;
begin
  var Host: string := TDLPaths.Repo(HOST_REL);
  var Loader: string := GetEnvironmentVariable('DRAGLINT_WEBVIEW2_LOADER');
  if Loader = '' then
  begin
    Loader := TDLPaths.Repo(LOADER_REL);
  end;
  for var Need: string in [Host, Loader] do
  begin
    if not TFile.Exists(Need) then
    begin
      Assert.Fail('not found: ' + Need + ' (build build\build_view_host.bat first)');
    end;
  end;
  FDir := TDLTemp.NewTestDir('V240viewel24', 'dead-parent');
  TDirectory.CreateDirectory(FDir);
  FExe := TPath.Combine(FDir, HOST_EXE);
  TFile.Copy(Host, FExe, True);
  TFile.Copy(Loader, TPath.Combine(FDir, LOADER_DLL), True);
  TFile.WriteAllText(TPath.Combine(FDir, 'page.html'), '<html><body>v240viewel24</body></html>');
end;

procedure TDLTV240Viewel24Test.TearDownFixture;
begin
  if (FDir <> '') and TDirectory.Exists(FDir) then
  begin
    TDirectory.Delete(FDir, True);
  end;
end;

procedure TDLTV240Viewel24Test.DeadParentHwnd_ExitsZero;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var R: TDLProcResult := TDLProcess.Run(FExe, ['--parent-hwnd', DEAD_HWND, '--bundle',
        TPath.Combine(FDir, 'page.html')], FDir, RUN_TIMEOUT_MS);
      Assert.IsFalse(R.TimedOut, 'host did not exit within ' + IntToStr(RUN_TIMEOUT_MS) +
        ' ms (an error dialog is waiting: the dead parent handle was docked into)');
      Assert.AreEqual(EXIT_OK, R.ExitCode, 'exit code for a parent window that is gone');
    end);
end;

procedure TDLTV240Viewel24Test.MalformedParentHwnd_ExitsUsage;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var R: TDLProcResult := TDLProcess.Run(FExe, ['--parent-hwnd', '12ab', '--bundle',
        TPath.Combine(FDir, 'page.html')], FDir, RUN_TIMEOUT_MS);
      Assert.IsFalse(R.TimedOut, 'host did not exit within the timeout');
      Assert.AreEqual(EXIT_USAGE, R.ExitCode, 'exit code for a malformed --parent-hwnd');
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV240Viewel24Test);

end.