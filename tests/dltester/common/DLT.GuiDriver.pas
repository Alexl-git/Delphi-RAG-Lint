unit DLT.GuiDriver;

/// <summary>Drives a launched VCL program through window messages: finds controls by name, types, clicks, reads.</summary>
/// <remarks>The program under test must mark each control with the window property 'dl:&lt;Name&gt;' and its main form with
/// 'dl:MainForm' (dl-console.exe does it under <c>--test-names</c>). It is started minimized and without activation.
/// Every wait is bounded; freeing the driver closes the program's windows, kills it only when it does not end within GUI_CLOSE_MS
/// (DLT.GuiStop: a killed VCL program leaves its global atoms behind), and ends what is left of its process tree through a Job Object.
/// Not thread-safe.</remarks>

interface

uses
  System.SysUtils,
  Winapi.Windows;

type
  /// <summary>The program under test lacks a window or control, or the control cannot be used.</summary>
  EDLGuiDriver = class(Exception);

  /// <summary>One launched program.</summary>
  TDLGuiApp = class
  strict private
    FProcess: THandle;
    FPid: DWORD;
    FJob: THandle;
    FForm: HWND;
    FDesktop: string;
    procedure EndTree;
    function Control(const pName: string): HWND;
    class procedure Notify(pControl: HWND; pCode: Word); static;
    function TreeText(pTree: HWND; pItem: LPARAM): string;
    function FindLeaf(pTree: HWND; pFirst: LPARAM; const pPrefix: string): LPARAM;
  public
    /// <summary>Starts the program and waits for its main window.</summary>
    /// <param name="pExe">Full path.</param>
    /// <param name="pArgs">Arguments, quoted here.</param>
    /// <exception cref="EOSError">The process could not be started.</exception>
    /// <exception cref="EDLGuiDriver">No marked window appeared in time.</exception>
    constructor Create(const pExe: string; const pArgs: array of string);
    /// <summary>Closes the program (kills it when it does not close) and ends everything it started.</summary>
    destructor Destroy; override;
    /// <summary>The window text of a control.</summary>
    /// <param name="pName">Control name.</param>
    /// <returns>WM_GETTEXT of the control.</returns>
    function Text(const pName: string): string;
    /// <summary>Replaces the text of an edit, memo or combo box; its change event fires.</summary>
    /// <param name="pName">Control name.</param>
    /// <param name="pText">The new text.</param>
    procedure SetText(const pName, pText: string);
    /// <summary>Clicks a button or check box.</summary>
    /// <param name="pName">Control name.</param>
    /// <exception cref="EDLGuiDriver">The control is disabled: a user could not click it either.</exception>
    procedure Click(const pName: string);
    /// <summary>Clicks a button without waiting for its handler: for one that opens a modal dialog, which keeps the handler busy.</summary>
    /// <param name="pName">Control name.</param>
    /// <exception cref="EDLGuiDriver">The control is disabled.</exception>
    procedure ClickAsync(const pName: string);
    /// <summary>Selects the first list box line that starts with a text; the click event fires.</summary>
    /// <param name="pName">Control name.</param>
    /// <param name="pPrefix">Start of the line, case ignored.</param>
    /// <exception cref="EDLGuiDriver">No such line.</exception>
    procedure SelectItem(const pName, pPrefix: string);
    /// <summary>Number of lines of a list box.</summary>
    /// <param name="pName">Control name.</param>
    /// <returns>LB_GETCOUNT.</returns>
    function ListCount(const pName: string): Integer;
    /// <summary>Number of rows of a list view (report style, also owner-data).</summary>
    /// <param name="pName">Control name.</param>
    /// <returns>LVM_GETITEMCOUNT.</returns>
    function ViewCount(const pName: string): Integer;
    /// <summary>Whether a control and all its parents are shown.</summary>
    /// <param name="pName">Control name.</param>
    /// <returns>TDLGuiStop.Shown.</returns>
    function Shown(const pName: string): Boolean;
    /// <summary>Waits until a control and all its parents are shown.</summary>
    /// <param name="pName">Control name.</param>
    /// <returns>False on timeout.</returns>
    function WaitShown(const pName: string): Boolean;
    /// <summary>Waits until a list view holds at least pCount rows.</summary>
    /// <param name="pName">Control name.</param>
    /// <param name="pCount">Rows wanted.</param>
    /// <returns>False on timeout.</returns>
    function WaitViewCount(const pName: string; pCount: Integer): Boolean;
    /// <summary>Double-clicks a row of a list view (mouse messages at the row's position).</summary>
    /// <param name="pName">The list view.</param>
    /// <param name="pIndex">Zero-based row.</param>
    /// <remarks>Row positions come from the header height and LVM_GETITEMSPACING, so it works for rows in view only.
    /// The mouse messages are POSTED, not sent: a list view answers WM_LBUTTONDOWN with a DragDetect loop that waits
    /// for the button-up in its queue, so a sent button-down never returns while the real mouse stays still (the
    /// v210r21 hang, 26 min). The double-click handler therefore runs after this returns: poll for its effect.</remarks>
    procedure DoubleClickRow(const pName: string; pIndex: Integer);
    /// <summary>Process id of the program.</summary>
    /// <returns>The id.</returns>
    function ProcessId: DWORD;
    /// <summary>Id of the thread that owns the main window.</summary>
    /// <returns>The id.</returns>
    function MainThreadId: DWORD;
    /// <summary>Module handle of the program, as its main window reports it.</summary>
    /// <returns>GWLP_HINSTANCE of the main window.</returns>
    function ModuleInstance: HINST;
    /// <summary>KillTree for every program that is open now: the watch of OnPrivateDesktop ends a test that stands still with it.</summary>
    class procedure KillAll; static;
    /// <summary>Ends the program and everything it started now, from any thread (a test's watchdog): its windows are closed first, a program that hangs is killed after GUI_CLOSE_MS.</summary>
    /// <remarks>A call that is blocked in SendMessage to the program returns once it is gone. Destroy still cleans up.</remarks>
    procedure KillTree;
    /// <summary>Picks the line of a combo box that starts with pPrefix, as a click would.</summary>
    /// <param name="pName">The combo box.</param>
    /// <param name="pPrefix">Start of the line.</param>
    procedure SelectCombo(const pName, pPrefix: string);
    /// <returns>CB_GETCOUNT.</returns>
    /// <param name="pName">The combo box.</param>
    function ComboCount(const pName: string): Integer;
    /// <summary>Looks once for a marked control.</summary>
    /// <param name="pName">The mark.</param>
    /// <returns>True when the window has it now.</returns>
    function HasControl(const pName: string): Boolean;
    /// <summary>Whether a control is enabled.</summary>
    /// <param name="pName">Control name.</param>
    /// <returns>IsWindowEnabled.</returns>
    function Enabled(const pName: string): Boolean;
    /// <summary>Waits until a control's text contains a text.</summary>
    /// <param name="pName">Control name.</param>
    /// <param name="pPart">The text looked for.</param>
    /// <returns>False on timeout.</returns>
    function WaitText(const pName, pPart: string): Boolean;
    /// <summary>Waits until a list box has at least so many lines.</summary>
    /// <param name="pName">Control name.</param>
    /// <param name="pCount">Minimum.</param>
    /// <returns>False on timeout.</returns>
    function WaitListCount(const pName: string; pCount: Integer): Boolean;
    /// <summary>Waits until a control (also one of a dialog the program opened) exists.</summary>
    /// <param name="pName">Control name.</param>
    /// <returns>False on timeout.</returns>
    function WaitControl(const pName: string): Boolean;
    /// <summary>Whether a button is the default button of its window (the one Enter presses).</summary>
    /// <param name="pName">Control name.</param>
    /// <returns>True for BS_DEFPUSHBUTTON.</returns>
    function IsDefaultButton(const pName: string): Boolean;
    /// <summary>Whether a check box is ticked.</summary>
    /// <param name="pName">Control name.</param>
    /// <returns>BM_GETCHECK = BST_CHECKED.</returns>
    function IsChecked(const pName: string): Boolean;
    /// <summary>Chooses an item of the main window menu, as a click on it does.</summary>
    /// <param name="pTop">Zero-based position of the top menu.</param>
    /// <param name="pItem">Zero-based position of the item in its drop-down.</param>
    /// <exception cref="EDLGuiDriver">The window has no such menu item.</exception>
    procedure MenuClick(pTop, pItem: Integer);
    /// <summary>Whether a main menu item shows a check mark.</summary>
    /// <param name="pTop">Zero-based position of the top menu.</param>
    /// <param name="pItem">Zero-based position of the item in its drop-down.</param>
    /// <returns>MF_CHECKED is set.</returns>
    function MenuChecked(pTop, pItem: Integer): Boolean;
    /// <summary>Runs a test body on a desktop of its own, where no real mouse or key press and no other window reaches it.</summary>
    /// <param name="pBody">Creates, drives and frees its TDLGuiApp; runs on a new thread. Its exception is re-raised here.</param>
    /// <exception cref="EOSError">The desktop could not be created or used.</exception>
    /// <exception cref="EDLGuiDriver">Too few global atoms are free (DLT.GuiStop): ask TDLGuiStop.ShortOfAtoms first and book a skip.</exception>
    /// <exception cref="EDLGuiStuck">The body stood still for TDLGuiWatch.LimitMs (no processor time, no program came or went): pictures and texts of its
    /// windows were kept and its programs ended. A body that hangs in this process keeps its thread; the run goes on without it.</exception>
    /// <remarks>For tests that open a drop-down: nothing shows on the user's screen and the foreground window stays. Within it
    /// a program started by the driver runs on the same desktop.</remarks>
    class procedure OnPrivateDesktop(const pBody: TProc); static;
    /// <summary>OnPrivateDesktop for a DUnitX test: the body runs on the private desktop, and the test thread asserts that every step ran.</summary>
    /// <param name="pBody">Creates, drives and frees its TDLGuiApp.</param>
    /// <exception cref="EOSError">The desktop could not be created or used.</exception>
    /// <remarks>Fewer than TDLGuiStop.MinFreeAtoms free global atoms: the test is skipped with the reason and the remedy, the body does not run. DUnitX counts assertions per thread and the body runs on another one, so the last line asserts here. Every test that
    /// opens a window goes through it (guard: area v260guidesk26).</remarks>
    class procedure OnOwnDesktop(const pBody: TProc); static;
    /// <summary>Opens a main menu drop-down as Alt+letter does and waits until its first item is highlighted.</summary>
    /// <param name="pTop">Zero-based position of the top menu.</param>
    /// <param name="pLetter">Its accelerator letter.</param>
    /// <returns>False when it did not open with item 0 highlighted in time.</returns>
    /// <remarks>Call it inside OnPrivateDesktop: the window is restored and the drop-down is shown.</remarks>
    function MenuOpenByLetter(pTop: Integer; pLetter: Char): Boolean;
    /// <summary>Opens the first main menu drop-down as a mouse press on the menu bar does; no item is highlighted.</summary>
    /// <returns>False when it did not open in time.</returns>
    /// <remarks>Call it inside OnPrivateDesktop. Works for a menu bar drawn by a VCL style.</remarks>
    function MenuOpenByMouse: Boolean;
    /// <summary>Presses a key in the open drop-down: the messages go to the window with the focus, as real keys do.</summary>
    /// <param name="pKey">Virtual key code, e.g. VK_RETURN or Ord('S').</param>
    procedure MenuKey(pKey: Word);
    /// <summary>Clicks an item of the open drop-down with the left mouse button.</summary>
    /// <param name="pItem">Zero-based position of the item.</param>
    /// <exception cref="EDLGuiDriver">No drop-down is open.</exception>
    procedure MenuMouseClick(pItem: Integer);
    /// <summary>Waits until an item of a drop-down is highlighted.</summary>
    /// <param name="pTop">Zero-based position of the top menu.</param>
    /// <param name="pItem">Zero-based position of the item.</param>
    /// <returns>False on timeout.</returns>
    function WaitMenuHighlight(pTop, pItem: Integer): Boolean;
    /// <summary>Waits until no drop-down of the program is open.</summary>
    /// <returns>False on timeout.</returns>
    function WaitMenuClosed: Boolean;
    /// <summary>Waits until a main menu item has or lacks its check mark.</summary>
    /// <param name="pTop">Zero-based position of the top menu.</param>
    /// <param name="pItem">Zero-based position of the item.</param>
    /// <param name="pChecked">The state wanted.</param>
    /// <returns>False on timeout.</returns>
    function WaitMenuChecked(pTop, pItem: Integer; pChecked: Boolean): Boolean;
    /// <summary>Number of nodes of a tree view, collapsed ones included.</summary>
    /// <param name="pName">Control name.</param>
    /// <returns>TVM_GETCOUNT.</returns>
    function TreeCount(const pName: string): Integer;
    /// <summary>Waits until a tree view has at least so many nodes.</summary>
    /// <param name="pName">Control name.</param>
    /// <param name="pCount">Minimum.</param>
    /// <returns>False on timeout.</returns>
    function WaitTreeCount(const pName: string; pCount: Integer): Boolean;
    /// <summary>Brings a page of a page control to the front, as a click on its tab does.</summary>
    /// <param name="pName">Component name of the page control.</param>
    /// <param name="pIndex">0 = the first tab.</param>
    procedure SelectPage(const pName: string; pIndex: Integer);
    /// <summary>Selects the first leaf of a tree view whose text starts with a text; the change event fires.</summary>
    /// <param name="pName">Control name.</param>
    /// <param name="pPrefix">Start of the leaf's text, case ignored.</param>
    /// <exception cref="EDLGuiDriver">No such leaf.</exception>
    procedure SelectTreeItem(const pName, pPrefix: string);
    /// <summary>Presses and releases a key in a control, as a user typing into it would (no modifier keys).</summary>
    /// <param name="pName">Control name.</param>
    /// <param name="pKey">Virtual key code, e.g. VK_RETURN.</param>
    procedure PressKey(const pName: string; pKey: Word);
    /// <summary>Live direct child processes of the program.</summary>
    /// <returns>The count.</returns>
    function ChildCount: Integer;
    /// <summary>Waits until the program has at least so many children.</summary>
    /// <param name="pCount">Minimum.</param>
    /// <returns>False on timeout.</returns>
    function WaitChildren(pCount: Integer): Boolean;
    /// <summary>Waits until the program has no child process left.</summary>
    /// <returns>False on timeout.</returns>
    /// <remarks>A program that asks a helper process at start (dl-console runs the engine's --version) is not idle
    /// when its window appears; call this before an assertion that counts the children a later action starts.</remarks>
    function WaitNoChildren: Boolean;
    /// <summary>Whether the main window answers a message within a second.</summary>
    /// <returns>False when its message loop is blocked.</returns>
    function Responds: Boolean;
    /// <summary>Closes the main window as the user would and waits for the process.</summary>
    /// <param name="pTimeoutMs">How long to wait.</param>
    /// <returns>The exit code, or -1 when it did not end in time.</returns>
    function Close(pTimeoutMs: Cardinal): Integer;
  end;

implementation

uses
  DLT.Beeps,
  System.Classes,
  System.Diagnostics,
  System.Generics.Collections,
  Winapi.CommCtrl,
  Winapi.Messages,
  Winapi.TlHelp32,
  DUnitX.TestFramework,
  DLT.GuiStop,
  DLT.GuiWatch,
  DLT.Process;

const
  PROP_PREFIX = 'dl:';
  MAIN_FORM = 'MainForm';
  WAIT_MS = 30000;
  POLL_MS = 50;
  ANSWER_MS = 1000;
  TREE_TEXT_CHARS = 512;
  BS_TYPE_BITS = $0F;  { the button type is the low nibble of the style }
  CLICK_X = 12;  // inside the first column of a list view
  WORD_BITS = 16;  // WM_COMMAND wParam: the notification code is the high word

  { the messages a drop-down window (class #32768) handles for the mouse; undocumented, Vcl.Forms uses them too }
  MN_SELECTITEM = $01E5;
  MN_BUTTONDOWN = $01ED;
  MN_BUTTONUP = $01EF;
  POPUP_CLASS = '#32768';
  KEYDATA_ALT = $20000000;  // WM_SYSCHAR lParam: Alt is down
  KEYDATA_UP = $C0000001;  // WM_KEYUP lParam: was down, goes up, one repeat
  MENU_BAR_X = 25;  // inside the first item of the menu bar
  MENU_BAR_MAX_Y = 100;  // the menu bar is above this line of the window
  MENU_BAR_INSET = 4;
  NAME_CHARS = 256;

function CreateDesktop(pName, pDevice, pDevMode: PChar; pFlags, pAccess: DWORD; pSecurity: Pointer): HDESK; stdcall;
  external user32 name 'CreateDesktopW';

var
  GOpen: TThreadList<TDLGuiApp>; // the programs KillAll ends

type
  TSearch = record
    Pid: DWORD;
    Prop: string;
    Found: HWND;
    Deep: Boolean;
  end;
  PWindowSearch = ^TSearch;

function MatchWindow(pWnd: HWND; pSearch: LPARAM): BOOL; stdcall;
var
  Pid: DWORD;
begin
  GetWindowThreadProcessId(pWnd, Pid);
  if (Pid = PWindowSearch(pSearch).Pid) and (GetProp(pWnd, PChar(PWindowSearch(pSearch).Prop)) <> 0) then
    PWindowSearch(pSearch).Found := pWnd;
  if (PWindowSearch(pSearch).Found = 0) and PWindowSearch(pSearch).Deep then
    EnumChildWindows(pWnd, @MatchWindow, pSearch);
  Result := PWindowSearch(pSearch).Found = 0;
end;

{ The window of process pPid marked 'dl:<pName>': a top-level one when pParent is 0, else a descendant; 0 = none. }
function FindMarked(pParent: HWND; pPid: DWORD; const pName: string): HWND;
var
  Search: TSearch;
begin
  Search.Pid := pPid;
  Search.Prop := PROP_PREFIX + pName;
  Search.Found := 0;
  Search.Deep := False;
  if pParent = 0 then
    EnumWindows(@MatchWindow, LPARAM(@Search))
  else
    EnumChildWindows(pParent, @MatchWindow, LPARAM(@Search));
  Result := Search.Found;
end;

{ A window of process pPid marked 'dl:<pName>', top-level or a child of any top-level window: a dialog's controls. }
function FindMarkedAnywhere(pPid: DWORD; const pName: string): HWND;
var
  Search: TSearch;
begin
  Search.Pid := pPid;
  Search.Prop := PROP_PREFIX + pName;
  Search.Found := 0;
  Search.Deep := True;
  EnumWindows(@MatchWindow, LPARAM(@Search));
  Result := Search.Found;
end;

function Poll(const pCond: TFunc<Boolean>): Boolean;
var
  Watch: TStopwatch;
begin
  Watch := TStopwatch.StartNew;
  repeat
    Result := pCond();
    if Result then
      Exit;
    Sleep(POLL_MS);  // dl:ok sleep-in-vcl@003d -- REVIEWED 2026-12-23 MENUENTER25: the test driver is a console program without a VCL user interface
  until Watch.ElapsedMilliseconds > WAIT_MS;
end;

{ The visible drop-down window of process pPid; 0 = none. }
function FindPopup(pPid: DWORD): HWND;
var
  Pid: DWORD;
begin
  Result := 0;
  repeat
    Result := FindWindowEx(0, Result, POPUP_CLASS, nil);
    if Result = 0 then
      Exit;
    GetWindowThreadProcessId(Result, Pid);
  until (Pid = pPid) and TDLGuiStop.Shown(Result);
end;

constructor TDLGuiApp.Create(const pExe: string; const pArgs: array of string);
var
  Cmd: string;
  Si: TStartupInfo;
  Pi: TProcessInformation;
begin
  inherited Create;
  Cmd := TDLProcess.QuoteArg(pExe);
  for var Arg: string in pArgs do
    Cmd := Cmd + ' ' + TDLProcess.QuoteArg(Arg);
  UniqueString(Cmd);
  Si := Default(TStartupInfo);
  Si.cb := SizeOf(Si);
  Si.dwFlags := STARTF_USESHOWWINDOW;
  Si.wShowWindow := SW_SHOWMINNOACTIVE;
  FDesktop := TDLGuiStop.ThreadDesktop;
  Si.lpDesktop := PChar(FDesktop);
  FJob := CreateJobObject(nil, nil);
  Win32Check(FJob <> 0);
  GOpen.Add(Self);
  if not CreateProcess(PChar(pExe), PChar(Cmd), nil, nil, False, CREATE_SUSPENDED, nil, nil, Si, Pi) then
    RaiseLastOSError;
  TDLProcess.NoteSpawn;
  FProcess := Pi.hProcess;
  FPid := Pi.dwProcessId;
  if not AssignProcessToJobObject(FJob, FProcess) then
  begin
    var Error: DWORD := GetLastError;
    TerminateProcess(FProcess, 1); // outside the job it would outlive its test
    RaiseLastOSError(Error);
  end;
  ResumeThread(Pi.hThread);
  CloseHandle(Pi.hThread);
  if not Poll(
    function: Boolean
    begin
      FForm := FindMarked(0, FPid, MAIN_FORM);
      Result := FForm <> 0;
    end) then
  begin
    var Code: DWORD := 0;
    GetExitCodeProcess(FProcess, Code);
    raise EDLGuiDriver.CreateFmt('GuiDriver: no main window of %s (%s; window: %s)', [pExe,
      if WaitForSingleObject(FProcess, 0) = WAIT_OBJECT_0 then Format('it ended with exit code %d', [Integer(Code)]) else 'it still runs', TDLGuiStop.WindowsOf(FPid)]);
  end;
end;

procedure TDLGuiApp.EndTree;  // dl:ok method-order@ac3b -- REVIEWED 2026-12-24 SELFLZ26: helper bodies stand before the first caller
begin
  if FProcess <> 0 then
    TDLGuiStop.CloseWindows(FProcess, FPid, FDesktop);
  if FJob <> 0 then
    TerminateJobObject(FJob, 1);
end;

destructor TDLGuiApp.Destroy;
begin
  GOpen.Remove(Self); { waits while KillAll ends it }
  EndTree;
  if FJob <> 0 then
    CloseHandle(FJob);
  if FProcess <> 0 then
  begin
    WaitForSingleObject(FProcess, WAIT_MS);
    CloseHandle(FProcess);
  end;
  inherited;
end;

function TDLGuiApp.Control(const pName: string): HWND;
begin
  Result := FindMarked(FForm, FPid, pName);
  if Result = 0 then
    Result := FindMarkedAnywhere(FPid, pName);  { a dialog of the program is a window of its own }
  if Result = 0 then
    raise EDLGuiDriver.CreateFmt('GuiDriver: no control %s', [pName]);
end;

class procedure TDLGuiApp.Notify(pControl: HWND; pCode: Word);
begin
  SendMessage(GetParent(pControl), WM_COMMAND, WPARAM(pCode) shl WORD_BITS, LPARAM(pControl));
end;

function TDLGuiApp.Text(const pName: string): string;
var
  H: HWND;
  Len: Integer;
begin
  H := Control(pName);
  Len := SendMessage(H, WM_GETTEXTLENGTH, 0, 0);
  SetLength(Result, Len);
  if Len > 0 then
    SetLength(Result, SendMessage(H, WM_GETTEXT, Len + 1, LPARAM(PChar(Result))));
end;

procedure TDLGuiApp.SetText(const pName, pText: string);
var
  H: HWND;
begin
  H := Control(pName);
  SendMessage(H, WM_SETTEXT, 0, LPARAM(PChar(pText)));
  { a multi-line edit sends no EN_CHANGE for WM_SETTEXT; a second notification is harmless for the others }
  Notify(H, EN_CHANGE);
end;

procedure TDLGuiApp.Click(const pName: string);
var
  H: HWND;
begin
  H := Control(pName);
  if not IsWindowEnabled(H) then
    raise EDLGuiDriver.CreateFmt('GuiDriver: %s is disabled', [pName]);
  { not BM_CLICK: it needs an active window, and this one is minimized on purpose }
  Notify(H, BN_CLICKED);
end;

procedure TDLGuiApp.ClickAsync(const pName: string);
var
  H: HWND;
begin
  H := Control(pName);
  if not IsWindowEnabled(H) then
    raise EDLGuiDriver.CreateFmt('GuiDriver: %s is disabled', [pName]);
  PostMessage(GetParent(H), WM_COMMAND, WPARAM(BN_CLICKED) shl WORD_BITS, LPARAM(H));
end;

procedure TDLGuiApp.SelectItem(const pName, pPrefix: string);
var
  H: HWND;
  Index: Integer;
begin
  H := Control(pName);
  Index := SendMessage(H, LB_FINDSTRING, WPARAM(-1), LPARAM(PChar(pPrefix)));
  if Index < 0 then
    raise EDLGuiDriver.CreateFmt('GuiDriver: %s has no line "%s"', [pName, pPrefix]);
  SendMessage(H, LB_SETCURSEL, Index, 0);
  Notify(H, LBN_SELCHANGE);
end;

procedure TDLGuiApp.SelectCombo(const pName, pPrefix: string);
var
  H: HWND;
  Index: Integer;
begin
  H := Control(pName);
  Index := SendMessage(H, CB_FINDSTRING, WPARAM(-1), LPARAM(PChar(pPrefix)));
  if Index < 0 then
    raise EDLGuiDriver.CreateFmt('GuiDriver: %s has no line "%s"', [pName, pPrefix]);
  SendMessage(H, CB_SETCURSEL, Index, 0);
  Notify(H, CBN_SELCHANGE);
end;

function TDLGuiApp.HasControl(const pName: string): Boolean;
begin
  Result := (FindMarked(FForm, FPid, pName) <> 0) or (FindMarkedAnywhere(FPid, pName) <> 0);
end;

function TDLGuiApp.ComboCount(const pName: string): Integer;
begin
  Result := SendMessage(Control(pName), CB_GETCOUNT, 0, 0);
end;
function TDLGuiApp.ListCount(const pName: string): Integer;
begin
  Result := SendMessage(Control(pName), LB_GETCOUNT, 0, 0);
end;

function TDLGuiApp.ViewCount(const pName: string): Integer;
begin
  Result := SendMessage(Control(pName), LVM_GETITEMCOUNT, 0, 0);
end;

function TDLGuiApp.Shown(const pName: string): Boolean;
begin
  Result := TDLGuiStop.Shown(Control(pName));
end;

function TDLGuiApp.WaitShown(const pName: string): Boolean;
begin
  Result := Poll(
    function: Boolean
    begin
      Result := Shown(pName);
    end);
end;

function TDLGuiApp.WaitViewCount(const pName: string; pCount: Integer): Boolean;
begin
  Result := Poll(
    function: Boolean
    begin
      Result := ViewCount(pName) >= pCount;
    end);
end;

procedure TDLGuiApp.DoubleClickRow(const pName: string; pIndex: Integer);
var
  H, Header: HWND;
  R: TRect;
  Spacing, Y: Integer;
begin
  H := Control(pName);
  Header := SendMessage(H, LVM_GETHEADER, 0, 0);
  R := Default(TRect);
  if Header <> 0 then
    GetWindowRect(Header, R);
  { LVM_GETITEMSPACING (no pointer, so it works across processes): the row height is its high word }
  Spacing := HiWord(SendMessage(H, LVM_GETITEMSPACING, 1, 0));
  Y := (R.Bottom - R.Top) + pIndex * Spacing + Spacing div 2;
  PostMessage(H, WM_LBUTTONDOWN, MK_LBUTTON, MakeLong(CLICK_X, Y));
  PostMessage(H, WM_LBUTTONUP, 0, MakeLong(CLICK_X, Y));
  PostMessage(H, WM_LBUTTONDBLCLK, MK_LBUTTON, MakeLong(CLICK_X, Y));
  PostMessage(H, WM_LBUTTONUP, 0, MakeLong(CLICK_X, Y));
end;

class procedure TDLGuiApp.KillAll;
begin
  var Open: TList<TDLGuiApp> := GOpen.LockList;
  try
    for var App: TDLGuiApp in Open do
      App.KillTree;
  finally
    GOpen.UnlockList;
  end;
end;

procedure TDLGuiApp.KillTree;
begin
  EndTree;
end;

function TDLGuiApp.ProcessId: DWORD;
begin
  Result := FPid;
end;

function TDLGuiApp.MainThreadId: DWORD;
begin
  Result := GetWindowThreadProcessId(FForm, nil);
end;

function TDLGuiApp.ModuleInstance: HINST;
begin
  Result := HINST(GetWindowLongPtr(FForm, GWLP_HINSTANCE));
end;

function TDLGuiApp.Enabled(const pName: string): Boolean;
begin
  Result := IsWindowEnabled(Control(pName));
end;

function TDLGuiApp.WaitText(const pName, pPart: string): Boolean;
begin
  Result := Poll(
    function: Boolean
    begin
      Result := Text(pName).Contains(pPart);
    end);
end;

function TDLGuiApp.WaitListCount(const pName: string; pCount: Integer): Boolean;
begin
  Result := Poll(
    function: Boolean
    begin
      Result := ListCount(pName) >= pCount;
    end);
end;

function TDLGuiApp.WaitControl(const pName: string): Boolean;
begin
  Result := Poll(
    function: Boolean
    begin
      Result := (FindMarked(FForm, FPid, pName) <> 0) or (FindMarkedAnywhere(FPid, pName) <> 0);
    end);
end;

function TDLGuiApp.IsDefaultButton(const pName: string): Boolean;
begin
  Result := (GetWindowLong(Control(pName), GWL_STYLE) and BS_TYPE_BITS) = BS_DEFPUSHBUTTON;
end;

function TDLGuiApp.IsChecked(const pName: string): Boolean;
begin
  Result := SendMessage(Control(pName), BM_GETCHECK, 0, 0) = BST_CHECKED;
end;

function MenuItemId(pForm: HWND; pTop, pItem: Integer; out pSub: HMENU): UINT;
begin
  pSub := GetSubMenu(GetMenu(pForm), pTop);
  { a VCL style detaches the native menu: the program then publishes each drop-down as the property 'dl:menu<n>' }
  if pSub = 0 then
    pSub := GetProp(pForm, PChar(PROP_PREFIX + 'menu' + IntToStr(pTop)));
  if pSub = 0 then
    raise EDLGuiDriver.CreateFmt('GuiDriver: no menu %d', [pTop]);
  Result := GetMenuItemID(pSub, pItem);
  if Result = UINT(-1) then
    raise EDLGuiDriver.CreateFmt('GuiDriver: no menu item %d/%d', [pTop, pItem]);
end;

procedure TDLGuiApp.MenuClick(pTop, pItem: Integer);
var
  Sub: HMENU;
begin
  SendMessage(FForm, WM_COMMAND, MenuItemId(FForm, pTop, pItem, Sub), 0);
end;

function TDLGuiApp.MenuChecked(pTop, pItem: Integer): Boolean;
var
  Sub: HMENU;
begin
  MenuItemId(FForm, pTop, pItem, Sub);
  Result := (GetMenuState(Sub, pItem, MF_BYPOSITION) and MF_CHECKED) <> 0;
end;

{ Waits for the thread as TThread.WaitFor does: the main thread goes on with what other threads give it to do. }
function Ended(pWorker: TThread; pMs: DWORD): Boolean;
var
  Handles: array[0..1] of THandle;
  Msg: TMsg;
begin
  Handles[0] := pWorker.Handle;
  Handles[1] := SyncEvent;
  if GetCurrentThreadId <> MainThreadID then
    Exit(WaitForSingleObject(Handles[0], pMs) = WAIT_OBJECT_0);
  var Code: DWORD := MsgWaitForMultipleObjects(Length(Handles), Handles, False, pMs, QS_SENDMESSAGE);
  Result := Code = WAIT_OBJECT_0;
  if Code = WAIT_OBJECT_0 + 1 then
    CheckSynchronize
  else if Code = WAIT_OBJECT_0 + 2 then
    PeekMessage(Msg, 0, 0, 0, PM_NOREMOVE);
end;

{ Waits for the body of a test. '' = it has ended; else it stood still, and this says what its windows were. }
function StuckIn(pWorker: TThread; pDesktop: HDESK): string;
const
  STEP_MS = 1_000;
begin
  Result := '';
  var Still: TDLStillness := TDLStillness.Start;
  var Limit: UInt64 := TDLGuiWatch.LimitMs;
  while not Ended(pWorker, STEP_MS) do
    if Still.StillMs([GetCurrentProcessId]) >= Limit then
    begin
      var Why: string := Format('the test stood still for %d s: no processor time, no program came or went', [Limit div MSecsPerSec]);
      Exit(Why + '; ' + TDLGuiWatch.Keep(GetCurrentProcessId, pDesktop, Why));
    end;
end;

class procedure TDLGuiApp.OnPrivateDesktop(const pBody: TProc);
const
  LEAVE_MS = 60_000;
var
  Desktop: HDESK;
  Worker: TThread;
  Failure: TObject;
  Stuck: string;
  Why: string;
begin
  if TDLGuiStop.ShortOfAtoms(Why) then
    raise EDLGuiDriver.Create(Why);
  Desktop := CreateDesktop(PChar(Format('dltester%d', [GetCurrentProcessId])), nil, nil, 0, GENERIC_ALL, nil);
  if Desktop = 0 then
    RaiseLastOSError;
  Failure := nil;
  try
    Worker := TThread.CreateAnonymousThread(
      procedure
      begin
        try
          Win32Check(SetThreadDesktop(Desktop));
          TDLBeeps.Watched(pBody);
        except  // dl:ok bare-except@b457, try-except-swallowed@b457 -- REVIEWED 2026-12-23 MENUENTER25: nothing is lost, the exception object is carried to the calling thread and re-raised there
          Failure := AcquireExceptionObject;
        end;
      end);
    try
      Worker.FreeOnTerminate := False;
      Worker.Start;
      Stuck := StuckIn(Worker, Desktop);
      if Stuck <> '' then
      begin
        KillAll; { a call that waits for a window of theirs returns now }
        var Since: UInt64 := GetTickCount64;
        while not Ended(Worker, ANSWER_MS) do
        begin
          TDLGuiWatch.Clear(Desktop);
          if GetTickCount64 - Since > LEAVE_MS then
          begin
            Worker := nil; { to free it is to wait for it }
            raise EDLGuiStuck.Create(Stuck + '; its thread hangs in the tester and was left behind');
          end;
        end;
      end;
    finally
      Worker.Free;
    end;
  finally
    CloseDesktop(Desktop);
  end;
  if Stuck <> '' then
  begin
    if Failure is Exception then
      Stuck := Stuck + '; then: ' + Exception(Failure).Message;
    Failure.Free;
    raise EDLGuiStuck.Create(Stuck);
  end;
  if Assigned(Failure) then
    raise Failure;
end;

class procedure TDLGuiApp.OnOwnDesktop(const pBody: TProc);
var
  Finished: Boolean;
  Why: string;
begin
  if TDLGuiStop.ShortOfAtoms(Why) then
    Assert.Pass(Why);
  Finished := False;
  OnPrivateDesktop(
    procedure
    begin
      pBody();
      Finished := True;
    end);
  Assert.IsTrue(Finished, 'every step ran');
end;
function TDLGuiApp.MenuOpenByLetter(pTop: Integer; pLetter: Char): Boolean;
begin
  ShowWindow(FForm, SW_SHOWNORMAL);
  PostMessage(FForm, WM_SYSCHAR, Ord(pLetter), KEYDATA_ALT);
  Result := WaitMenuHighlight(pTop, 0);
end;

function TDLGuiApp.MenuOpenByMouse: Boolean;
var
  R: TRect;
  Y: Integer;
begin
  ShowWindow(FForm, SW_SHOWNORMAL);
  GetWindowRect(FForm, R);
  Y := R.Top;
  while (Y < R.Top + MENU_BAR_MAX_Y) and (SendMessage(FForm, WM_NCHITTEST, 0, MakeLong(R.Left + MENU_BAR_X, Y)) <> HTMENU) do
    Inc(Y);
  PostMessage(FForm, WM_NCLBUTTONDOWN, HTMENU, MakeLong(R.Left + MENU_BAR_X, Y + MENU_BAR_INSET));
  Result := Poll(
    function: Boolean
    begin
      Result := FindPopup(FPid) <> 0;
    end);
end;

procedure TDLGuiApp.MenuKey(pKey: Word);
var
  Info: TGUIThreadInfo;
begin
  Info := Default(TGUIThreadInfo);
  Info.cbSize := SizeOf(Info);
  GetGUIThreadInfo(GetWindowThreadProcessId(FForm, nil), Info);
  if Info.hwndFocus = 0 then
    Info.hwndFocus := FForm;
  PostMessage(Info.hwndFocus, WM_KEYDOWN, pKey, 1);
  PostMessage(Info.hwndFocus, WM_KEYUP, pKey, LPARAM(KEYDATA_UP));
end;

procedure TDLGuiApp.MenuMouseClick(pItem: Integer);
var
  Popup: HWND;
begin
  Popup := FindPopup(FPid);
  if Popup = 0 then
    raise EDLGuiDriver.Create('GuiDriver: no open menu');
  PostMessage(Popup, MN_SELECTITEM, pItem, 0);
  PostMessage(Popup, MN_BUTTONDOWN, pItem, 0);
  PostMessage(Popup, MN_BUTTONUP, pItem, 0);
end;

function TDLGuiApp.WaitMenuHighlight(pTop, pItem: Integer): Boolean;
var
  Sub: HMENU;
begin
  MenuItemId(FForm, pTop, pItem, Sub);
  Result := Poll(
    function: Boolean
    begin
      Result := (FindPopup(FPid) <> 0) and ((GetMenuState(Sub, pItem, MF_BYPOSITION) and MF_HILITE) <> 0);
    end);
end;

function TDLGuiApp.WaitMenuClosed: Boolean;
begin
  Result := Poll(
    function: Boolean
    begin
      Result := FindPopup(FPid) = 0;
    end);
end;

function TDLGuiApp.WaitMenuChecked(pTop, pItem: Integer; pChecked: Boolean): Boolean;
begin
  Result := Poll(
    function: Boolean
    begin
      Result := MenuChecked(pTop, pItem) = pChecked;
    end);
end;

function TDLGuiApp.TreeCount(const pName: string): Integer;
begin
  Result := SendMessage(Control(pName), TVM_GETCOUNT, 0, 0);
end;

procedure TDLGuiApp.SelectPage(const pName: string; pIndex: Integer);
begin
  SendMessage(Control(pName), TCM_SETCURFOCUS, pIndex, 0); { unlike TCM_SETCURSEL it tells the program }
end;

function TDLGuiApp.WaitTreeCount(const pName: string; pCount: Integer): Boolean;
begin
  Result := Poll(
    function: Boolean
    begin
      Result := TreeCount(pName) >= pCount;
    end);
end;

{ The text of a tree node: the program writes it into memory of its OWN, which is read back. }
function TDLGuiApp.TreeText(pTree: HWND; pItem: LPARAM): string;
var
  Remote: Pointer;
  Item: TTVItem;
  Buffer: array[0..TREE_TEXT_CHARS - 1] of Char;
  Done: SIZE_T;
begin
  Result := '';
  Remote := VirtualAllocEx(FProcess, nil, SizeOf(Item) + SizeOf(Buffer), MEM_COMMIT, PAGE_READWRITE);
  if Remote = nil then
    RaiseLastOSError;
  try
    Item := Default(TTVItem);
    Item.mask := TVIF_TEXT;
    Item.hItem := HTREEITEM(pItem);
    Item.pszText := PChar(PByte(Remote) + SizeOf(Item));
    Item.cchTextMax := TREE_TEXT_CHARS;
    WriteProcessMemory(FProcess, Remote, @Item, SizeOf(Item), Done);
    SendMessage(pTree, TVM_GETITEMW, 0, LPARAM(Remote));
    Buffer[0] := #0;
    if ReadProcessMemory(FProcess, PByte(Remote) + SizeOf(Item), @Buffer, SizeOf(Buffer), Done) then
      Result := PChar(@Buffer);
  finally
    VirtualFreeEx(FProcess, Remote, 0, MEM_RELEASE);
  end;
end;

function TDLGuiApp.FindLeaf(pTree: HWND; pFirst: LPARAM; const pPrefix: string): LPARAM;
var
  Node, Child: LPARAM;
begin
  Node := pFirst;
  while Node <> 0 do
  begin
    Child := SendMessage(pTree, TVM_GETNEXTITEM, TVGN_CHILD, Node);
    if Child <> 0 then
    begin
      Result := FindLeaf(pTree, Child, pPrefix);
      if Result <> 0 then
        Exit;
    end
    else if TreeText(pTree, Node).StartsWith(pPrefix, True) then
      Exit(Node);
    Node := SendMessage(pTree, TVM_GETNEXTITEM, TVGN_NEXT, Node);
  end;
  Result := 0;
end;

procedure TDLGuiApp.SelectTreeItem(const pName, pPrefix: string);
var
  H: HWND;
  Node: LPARAM;
begin
  H := Control(pName);
  Node := FindLeaf(H, SendMessage(H, TVM_GETNEXTITEM, TVGN_ROOT, 0), pPrefix);
  if Node = 0 then
    raise EDLGuiDriver.CreateFmt('GuiDriver: %s has no leaf "%s"', [pName, pPrefix]);
  SendMessage(H, TVM_SELECTITEM, TVGN_CARET, Node);
end;
procedure TDLGuiApp.PressKey(const pName: string; pKey: Word);
var
  H: HWND;
begin
  H := Control(pName);
  SendMessage(H, WM_KEYDOWN, pKey, 0);
  SendMessage(H, WM_KEYUP, pKey, 0);
end;

function TDLGuiApp.ChildCount: Integer;
var
  Snap: THandle;
  E: TProcessEntry32;
begin
  Result := 0;
  Snap := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  try
    E.dwSize := SizeOf(E);
    if Process32First(Snap, E) then
      repeat
        if E.th32ParentProcessID = FPid then
          Inc(Result);
      until not Process32Next(Snap, E);
  finally
    CloseHandle(Snap);
  end;
end;

function TDLGuiApp.WaitChildren(pCount: Integer): Boolean;
begin
  Result := Poll(
    function: Boolean
    begin
      Result := ChildCount >= pCount;
    end);
end;

function TDLGuiApp.WaitNoChildren: Boolean;
begin
  Result := Poll(
    function: Boolean
    begin
      Result := ChildCount = 0;
    end);
end;

function TDLGuiApp.Responds: Boolean;
var
  Answer: DWORD_PTR;
begin
  Result := SendMessageTimeout(FForm, WM_NULL, 0, 0, SMTO_ABORTIFHUNG, ANSWER_MS, @Answer) <> 0;
end;

function TDLGuiApp.Close(pTimeoutMs: Cardinal): Integer;
var
  Code: DWORD;
begin
  PostMessage(FForm, WM_CLOSE, 0, 0);
  if WaitForSingleObject(FProcess, pTimeoutMs) <> WAIT_OBJECT_0 then
    Exit(-1);
  GetExitCodeProcess(FProcess, Code);
  Result := Integer(Code);
end;

initialization
  GOpen := TThreadList<TDLGuiApp>.Create;

finalization
  FreeAndNil(GOpen);

end.
