unit DLT.V270viewer27.Viewers;

/// <summary>Several chart viewers at once: DRagLint.ViewHost.UserData gives each a WebView2 folder of its own; and exit 4 with one line
/// of reason when the installed runtime refuses to start.</summary>
/// <remarks>The viewers run on desktops of their own, in a user data folder of the test (DRAGLINT_VIEW_USER_DATA). With one folder for
/// all, as in 2.6.0, a second viewer on another desktop ended with exit 3 every time.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The folder rules and the text, no window.</summary>
  [TestFixture]
  [Category('v270viewer27')]
  TDLTV270Viewer27SlotTest = class
  public
    /// <summary>Two owners get two folders; the plain one stays and is used again, the extra one is removed.</summary>
    [Test] procedure Slot_OneFolderPerViewer;
    /// <summary>A folder whose browser process still runs is passed over; a lock file nobody holds does not count.</summary>
    [Test] procedure Slot_BusyBrowserIsPassedOver;
    /// <summary>RemoveLeftovers removes what a killed viewer left, never the plain folder nor one in use.</summary>
    [Test] procedure Leftovers_AreRemoved;
    /// <summary>The reason names the version, the HRESULT and Windows' text, in one line.</summary>
    [Test] procedure Reason_IsOneLine;
  end;

  /// <summary>The built drag-lint-view.exe.</summary>
  [TestFixture]
  [Category('v270viewer27')]
  TDLTV270Viewer27ExeTest = class
  strict private
    FWork: string;
    FExe: string;
    FPage: string;
  public
    /// <summary>Copies the viewer with its loader into a folder of the test.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Viewers on two desktops both run; the second one removes its folder when it is closed, a later start does it after a crash.</summary>
    [Test] procedure Exe_TwoDesktops;
    /// <summary>Five viewers started at the same moment all run.</summary>
    [Test] procedure Exe_FiveAtOnce;
    /// <summary>Runtime there, WebView refused: exit 4, and the parent was told the reason before.</summary>
    [Test] procedure Exe_RefusedStartSaysWhy;
    /// <summary>Runtime missing: still exit 3 (positive control).</summary>
    [Test] procedure Exe_MissingRuntimeIsThree;
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  System.SysUtils,
  Winapi.Messages,
  Winapi.Windows,
  DLT.GuiDriver,
  DLT.GuiStop,
  DLT.Paths,
  DLT.T4e.BuiltExes,
  DLT.T4e10.Common,
  DLT.Temp,
  DRagLint.ViewHost.Args,
  DRagLint.ViewHost.Bridge,
  DRagLint.ViewHost.UserData;

const
  AREA = 'V270Viewer27';
  LOCK = 'EBWebView\lockfile';
  START_MS = 60000;
  SETTLE_MS = 8000;    { a refused start ended the viewer within two seconds }
  STEP_MS = 100;
  AT_ONCE = 5;
  CLOSES = 3;
  RUNTIME_ENV = 'DRAGLINT_VIEW_NO_RUNTIME';
  ONE_FOLDER_ENV = 'WEBVIEW2_USER_DATA_FOLDER';
  ARGUMENTS_ENV = 'WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS';

type
  { the window a viewer is told to dock into; it only listens }
  TParentWindow = class
  strict private
    FWindow: HWND;
    FText: string;
    procedure Receive(var pMsg: TMessage);
  public
    constructor Create;
    destructor Destroy; override;
    property Window: HWND read FWindow;
    property Text: string read FText;
  end;

constructor TParentWindow.Create;
begin
  inherited Create;
  FWindow := AllocateHWnd(Receive);
end;

destructor TParentWindow.Destroy;
begin
  DeallocateHWnd(FWindow);
  inherited;
end;

procedure TParentWindow.Receive(var pMsg: TMessage);
var
  Json: string;
begin
  if (pMsg.Msg = WM_COPYDATA) and ReadBridgeJson(PCopyDataStruct(pMsg.LParam), Json) then
  begin
    FText := FText + Json + sLineBreak;
    pMsg.Result := 1;
  end
  else
    pMsg.Result := DefWindowProc(FWindow, pMsg.Msg, pMsg.WParam, pMsg.LParam);
end;

function WaitFor(const pCondition: TFunc<Boolean>): Boolean;
var
  Until_: UInt64;
  Msg: TMsg;
begin
  Until_ := GetTickCount64 + START_MS;
  repeat
    while PeekMessage(Msg, 0, 0, 0, PM_REMOVE) do
      DispatchMessage(Msg);
    if pCondition() then
      Exit(True);
    Sleep(STEP_MS);
  until GetTickCount64 > Until_;
  Result := False;
end;

{ An end without any clean-up; TT4e10Bg.Kill asks the window to close first. }
procedure Crash(pViewer: TT4e10Bg);
var
  Process: THandle;
begin
  Process := OpenProcess(PROCESS_TERMINATE, False, pViewer.Pid);
  Win32Check(Process <> 0);
  TerminateProcess(Process, 1);
  CloseHandle(Process);
end;

function InUse(const pFolder: string): Boolean;
var
  Handle: THandle;
begin
  Handle := CreateFile(PChar(TPath.Combine(pFolder, LOCK)), GENERIC_READ, 0, nil, OPEN_EXISTING, 0, 0);
  Result := (Handle = INVALID_HANDLE_VALUE) and (GetLastError = ERROR_SHARING_VIOLATION);
  if Handle <> INVALID_HANDLE_VALUE then
    CloseHandle(Handle);
end;

{ TDLTV270Viewer27SlotTest }

procedure TDLTV270Viewer27SlotTest.Slot_OneFolderPerViewer;
var
  Base: string;
  First, Second, Third: TUserDataSlot;
begin
  Base := TPath.Combine(TDLTemp.NewTestDir(AREA, 'slots'), 'view');
  Second := nil;
  Third := nil;
  First := TUserDataSlot.Create(Base);
  try
    Second := TUserDataSlot.Create(Base);
    Assert.AreEqual(Base, First.Folder);
    Assert.AreEqual(Base + '-2', Second.Folder);
    TDirectory.CreateDirectory(TPath.Combine(Second.Folder, 'EBWebView\Default'));
    FreeAndNil(First);
    FreeAndNil(Second);
    Assert.IsTrue(TDirectory.Exists(Base), 'the plain folder stays');
    Assert.IsFalse(TDirectory.Exists(Base + '-2'), 'the extra one is removed');
    Third := TUserDataSlot.Create(Base);
    Assert.AreEqual(Base, Third.Folder, 'used again');
  finally
    First.Free;
    Second.Free;
    Third.Free;
  end;
end;

procedure TDLTV270Viewer27SlotTest.Slot_BusyBrowserIsPassedOver;
var
  Base: string;
  Browser: TFileStream;
  Slot: TUserDataSlot;
begin
  Base := TPath.Combine(TDLTemp.NewTestDir(AREA, 'busy'), 'view');
  TDirectory.CreateDirectory(TPath.Combine(Base, 'EBWebView'));
  Browser := TFileStream.Create(TPath.Combine(Base, LOCK), fmCreate or fmShareExclusive);
  try
    Slot := TUserDataSlot.Create(Base);
    try
      Assert.AreEqual(Base + '-2', Slot.Folder);
    finally
      Slot.Free;
    end;
  finally
    Browser.Free;
  end;
  Slot := TUserDataSlot.Create(Base);
  try
    Assert.AreEqual(Base, Slot.Folder, 'left behind by an ended browser');
  finally
    Slot.Free;
  end;
end;

procedure TDLTV270Viewer27SlotTest.Leftovers_AreRemoved;
var
  Base, Part: string;
  Browser: TFileStream;
begin
  Base := TPath.Combine(TDLTemp.NewTestDir(AREA, 'left'), 'view');
  for Part in ['', '-2', '-3', '-7'] do
    TDirectory.CreateDirectory(Base + Part + '\EBWebView\Default');
  Browser := TFileStream.Create(Base + '-3\' + LOCK, fmCreate or fmShareExclusive);
  try
    TUserDataSlot.RemoveLeftovers(Base);
  finally
    Browser.Free;
  end;
  Assert.IsTrue(TDirectory.Exists(Base + '\EBWebView\Default'), 'the plain folder');
  Assert.IsFalse(TDirectory.Exists(Base + '-2'));
  Assert.IsTrue(TDirectory.Exists(Base + '-3\EBWebView\Default'), 'in use');
  Assert.IsFalse(TDirectory.Exists(Base + '-7'), 'a gap in the numbers');
end;

procedure TDLTV270Viewer27SlotTest.Reason_IsOneLine;
var
  Text: string;
begin
  Text := WebViewFailureText('159.0.1', HRESULT($800700AA));
  Assert.StartsWith('WebView2 159.0.1 is installed but did not start: 0x800700AA ', Text);
  Assert.AreEqual(-1, Text.IndexOfAny([#13, #10]), Text);
end;

{ TDLTV270Viewer27ExeTest }

procedure TDLTV270Viewer27ExeTest.SetupFixture;
var
  Loader: string;
begin
  FWork := TDLTemp.NewTestDir(AREA, 'exe');
  FExe := TPath.Combine(FWork, 'drag-lint-view.exe');
  TFile.Copy(ViewHostExe, FExe);
  Loader := TDLPaths.Repo('third_party\webview2\x64\WebView2Loader.dll');
  TFile.Copy(Loader, TPath.Combine(FWork, TPath.GetFileName(Loader)));
  FPage := TPath.Combine(FWork, 'a.html');
  TFile.WriteAllText(FPage, '<!doctype html><title>a</title><p>a</p>');
end;

procedure TDLTV270Viewer27ExeTest.Exe_TwoDesktops;
var
  Base: string;
  One, Two: TT4e10Desktop;
  First, Second: TT4e10Bg;
  Pass, Removed: Integer;
begin
  Base := TPath.Combine(FWork, 'two');
  TT4e10.SetEnv(ENV_VIEW_USER_DATA, Base);
  One := TT4e10Desktop.Create;
  Two := TT4e10Desktop.Create;
  First := nil;
  Second := nil;
  try
    First := TT4e10Bg.CreateOn(One.Name, FExe, ['--bundle', FPage], FWork, TPath.Combine(FWork, 'two1.txt'));
    Assert.IsTrue(WaitFor(function: Boolean begin Result := InUse(Base); end), 'the first browser runs');
    Second := TT4e10Bg.CreateOn(Two.Name, FExe, ['--bundle', FPage], FWork, TPath.Combine(FWork, 'two2.txt'));
    Assert.IsFalse(Second.WaitFor(SETTLE_MS), 'the second viewer ended, exit ' + Second.ExitCode.ToString);
    Assert.IsTrue(InUse(Base + '-2'), 'with a folder of its own');
    Assert.IsFalse(First.HasExited, 'the first still runs');
    { on a loaded machine the browser may need longer than the viewer may wait; then a later start removes the folder }
    Removed := 0;
    for Pass := 1 to CLOSES do
    begin
      Second.Kill;
      if not TDirectory.Exists(Base + '-2') then
        Inc(Removed);
      FreeAndNil(Second);
      Second := TT4e10Bg.CreateOn(Two.Name, FExe, ['--bundle', FPage], FWork, TPath.Combine(FWork, 'again' + Pass.ToString + '.txt'));
      Assert.IsTrue(WaitFor(function: Boolean begin Result := InUse(Base + '-2') or InUse(Base + '-3'); end), 'it runs again');
    end;
    Assert.IsTrue(Removed > 0, 'a viewer that is closed removes its folder');
    Crash(Second);
    Crash(First);
    Assert.IsTrue(WaitFor(function: Boolean begin Result := not (InUse(Base) or InUse(Base + '-2') or InUse(Base + '-3')); end), 'both browsers end');
    Assert.IsTrue(TDirectory.Exists(Base + '-2') or TDirectory.Exists(Base + '-3'), 'positive control: a kill leaves the folder');
    FreeAndNil(First);
    First := TT4e10Bg.CreateOn(One.Name, FExe, ['--bundle', FPage], FWork, TPath.Combine(FWork, 'two3.txt'));
    Assert.IsTrue(WaitFor(function: Boolean begin Result := not (TDirectory.Exists(Base + '-2') or TDirectory.Exists(Base + '-3')); end), 'a later start removes it');
    Assert.IsFalse(First.HasExited);
  finally
    if Second <> nil then
      Second.Kill;
    if First <> nil then
      First.Kill;
    Second.Free;
    First.Free;
    Two.Free;
    One.Free;
    TT4e10.SetEnv(ENV_VIEW_USER_DATA, '');
  end;
end;

procedure TDLTV270Viewer27ExeTest.Exe_FiveAtOnce;
var
  Desk: TT4e10Desktop;
  Viewers: TObjectList<TT4e10Bg>;
  Viewer: TT4e10Bg;
  I: Integer;
begin
  TT4e10.SetEnv(ENV_VIEW_USER_DATA, TPath.Combine(FWork, 'five'));
  Desk := TT4e10Desktop.Create;
  Viewers := TObjectList<TT4e10Bg>.Create(True);
  try
    for I := 1 to AT_ONCE do
      Viewers.Add(TT4e10Bg.CreateOn(Desk.Name, FExe, ['--bundle', FPage], FWork, TPath.Combine(FWork, 'five' + I.ToString + '.txt')));
    Sleep(SETTLE_MS);
    for Viewer in Viewers do
      Assert.IsFalse(Viewer.HasExited, 'a viewer ended, exit ' + Viewer.ExitCode.ToString);
    Assert.IsTrue(WaitFor(
      function: Boolean
      begin
        Result := InUse(TPath.Combine(FWork, 'five')) and InUse(TPath.Combine(FWork, 'five-' + AT_ONCE.ToString));
      end), 'five folders, five browsers');
  finally
    for Viewer in Viewers do
      Viewer.Kill;
    Viewers.Free;
    Desk.Free;
    TT4e10.SetEnv(ENV_VIEW_USER_DATA, '');
  end;
end;

procedure TDLTV270Viewer27ExeTest.Exe_RefusedStartSaysWhy;
begin
  { WebView2 refuses a second browser with other arguments in one folder; its own variable forces both viewers into that folder }
  TT4e10.SetEnv(ONE_FOLDER_ENV, TPath.Combine(FWork, 'why'));
  try
    TDLGuiApp.OnOwnDesktop(
      procedure
      var
        Parent: TParentWindow;
        First, Viewer: TT4e10Bg;
      begin
        First := nil;
        Viewer := nil;
        Parent := TParentWindow.Create;
        try
          TT4e10.SetEnv(ARGUMENTS_ENV, '--lang=de');
          First := TT4e10Bg.CreateOn(TDLGuiStop.ThreadDesktop, FExe, ['--bundle', FPage], FWork, TPath.Combine(FWork, 'why1.txt'));
          Assert.IsTrue(WaitFor(function: Boolean begin Result := InUse(TPath.Combine(FWork, 'why')); end), 'the first browser runs');
          TT4e10.SetEnv(ARGUMENTS_ENV, '--lang=fr');
          Viewer := TT4e10Bg.CreateOn(TDLGuiStop.ThreadDesktop, FExe, ['--parent-hwnd', UIntToStr(NativeUInt(Parent.Window)), '--bundle',
            FPage], FWork, TPath.Combine(FWork, 'why2.txt'));
          Assert.IsTrue(WaitFor(function: Boolean begin Result := Viewer.HasExited; end), 'it ends: ' + Parent.Text);
          Assert.AreEqual(VIEW_EXIT_WEBVIEW_FAILED, Viewer.ExitCode, Parent.Text);
          Assert.Contains(Parent.Text, 'is installed but did not start: 0x8');
        finally
          if First <> nil then
            First.Kill;
          Viewer.Free;
          First.Free;
          Parent.Free;
        end;
      end);
  finally
    TT4e10.SetEnv(ARGUMENTS_ENV, '');
    TT4e10.SetEnv(ONE_FOLDER_ENV, '');
  end;
end;

procedure TDLTV270Viewer27ExeTest.Exe_MissingRuntimeIsThree;
var
  Desk: TT4e10Desktop;
  Viewer: TT4e10Bg;
begin
  TT4e10.SetEnv(RUNTIME_ENV, '1');
  Desk := TT4e10Desktop.Create;
  Viewer := nil;
  try
    Viewer := TT4e10Bg.CreateOn(Desk.Name, FExe, ['--bundle', FPage], FWork, TPath.Combine(FWork, 'none.txt'));
    Assert.IsTrue(Viewer.WaitFor(START_MS), 'it ends');
    Assert.AreEqual(VIEW_EXIT_NO_RUNTIME, Viewer.ExitCode);
  finally
    Viewer.Free;
    Desk.Free;
    TT4e10.SetEnv(RUNTIME_ENV, '');
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV270Viewer27SlotTest);
  TDUnitX.RegisterTestFixture(TDLTV270Viewer27ExeTest);

end.
