unit DLT.V311guiconv.Win;

/// <summary>Reads and works the windows of another process: children by class and caption, list views, tabs, menus.</summary>
/// <remarks>The Delphi form of the C# helper class each PowerShell driver of the rule editor carried. A pointer in a message is only
/// valid in the process of the window, so list view and tab texts go through memory allocated there. Clicks are posted: a sent one
/// would wait as long as the handler runs, which can be a whole modal dialog. Stateless; call it from the thread that has the
/// desktop of the program.</remarks>

interface

uses
  Winapi.Windows;

const
  /// <summary>Class names of the windows the drivers look for.</summary>
  CLS_MAIN = 'TConvRulesForm';
  /// <summary>The progress window of a long engine call.</summary>
  CLS_WAIT = 'TEngineWaitForm';
  /// <summary>A VCL message box.</summary>
  CLS_MESSAGE = 'TMessageForm';
  /// <summary>A common dialog or a Windows message box.</summary>
  CLS_DIALOG = '#32770';
  /// <summary>An open drop-down or popup menu.</summary>
  CLS_POPUP = '#32768';

type
  /// <summary>Window handles, in the order Windows lists them.</summary>
  TWnds = TArray<HWND>;

  /// <summary>Helpers for windows of another process.</summary>
  TGuiWin = class
  strict private
    class function MenuOf(pMain: HWND): HMENU; static;
    class function MenuText(pMenu: HMENU; pIndex: Integer): string; static;
    class function FindMenu(pMain: HWND; const pPath: string; out pMenu: HMENU; out pIndex: Integer): Boolean; static;
    class procedure SetRowState(pList: HWND; pIndex: Integer; pState: UINT); static;
    class function RowPoint(pList: HWND; pIndex: Integer): TPoint; static;
    class procedure MouseClicks(pWnd: HWND; pX, pY: Integer; pDouble: Boolean); static;
  public
    /// <summary>Name of the fixture that runs, such as FileMenu; it stands before the colon of a fault meant for it alone.</summary>
    class var Fixture: string;
    /// <summary>Whether a fault is planted, so that checks are seen red.</summary>
    /// <param name="pName">Name of the fault.</param>
    /// <returns>True when DLTESTER_PLANT_GUI holds the name, or fixture:name of the fixture that runs. Known to every fixture: nomain, nomenu, deaf (clicks and keys are lost), blind (contents cannot be read), noindex (no project index), lost_FileSave and the like (this menu command never arrives), allenabled (every menu command is on), hide_TEdit and the like (no control of the class is there).</returns>
    class function Planted(const pName: string): Boolean; static;
    /// <summary>Whether any fault is planted.</summary>
    /// <returns>True when DLTESTER_PLANT_GUI holds a fault for every fixture or for the one that runs.</returns>
    class function AnyPlanted: Boolean; static;
    /// <summary>Waits; the test has no window of its own, so nothing is held up.</summary>
    /// <param name="pMs">Milliseconds.</param>
    class procedure Pause(pMs: Cardinal); static;
    /// <summary>The shown top-level windows of a process.</summary>
    /// <param name="pPid">Process id.</param>
    /// <returns>The windows, topmost first.</returns>
    class function Tops(pPid: DWORD): TWnds; static;
    /// <summary>Every window below a window, all levels.</summary>
    /// <param name="pParent">The window; 0 gives none.</param>
    /// <returns>The windows.</returns>
    class function Kids(pParent: HWND): TWnds; static;
    /// <summary>The class name.</summary>
    /// <param name="pWnd">The window.</param>
    /// <returns>The VCL class name for a VCL control.</returns>
    class function Cls(pWnd: HWND): string; static;
    /// <summary>The text, read again until two reads agree: a status written between length and text would cut it short.</summary>
    /// <param name="pWnd">The window; 0 gives ''.</param>
    /// <returns>The text; '' when the program did not answer within 5 s.</returns>
    class function Txt(pWnd: HWND): string; static;
    /// <summary>The place on the desktop.</summary>
    /// <param name="pWnd">The window.</param>
    /// <returns>Its rectangle.</returns>
    class function Rect(pWnd: HWND): TRect; static;
    /// <summary>Whether the window and all its parents are shown, in any window station.</summary>
    /// <param name="pWnd">The window.</param>
    /// <returns>True when shown.</returns>
    class function Shown(pWnd: HWND): Boolean; static;
    /// <summary>The windows below pParent with this class name and caption.</summary>
    /// <param name="pParent">Where to look.</param>
    /// <param name="pCls">Class name.</param>
    /// <param name="pText">Caption with its ampersand; '*' = any.</param>
    /// <returns>The windows.</returns>
    class function Find(pParent: HWND; const pCls: string; const pText: string = '*'): TWnds; static;
    /// <summary>Find, only the shown ones.</summary>
    /// <param name="pParent">Where to look.</param>
    /// <param name="pCls">Class name.</param>
    /// <param name="pText">Caption with its ampersand; '*' = any.</param>
    /// <returns>The windows.</returns>
    class function FindShown(pParent: HWND; const pCls: string; const pText: string = '*'): TWnds; static;
    /// <summary>The first window of a list.</summary>
    /// <param name="pWnds">The list.</param>
    /// <returns>The window; 0 when the list is empty.</returns>
    class function First(const pWnds: TWnds): HWND; static;
    /// <summary>The same windows, the highest on the desktop first.</summary>
    /// <param name="pWnds">The list.</param>
    /// <returns>A sorted copy.</returns>
    class function ByTop(const pWnds: TWnds): TWnds; static;
    /// <summary>The same windows, the leftmost first.</summary>
    /// <param name="pWnds">The list.</param>
    /// <returns>A sorted copy.</returns>
    class function ByLeft(const pWnds: TWnds): TWnds; static;
    /// <summary>A button of a dialog by its caption without the ampersand.</summary>
    /// <param name="pDialog">The dialog.</param>
    /// <param name="pCaption">Caption without ampersand.</param>
    /// <returns>The button; 0 = none.</returns>
    class function Button(pDialog: HWND; const pCaption: string): HWND; static;
    /// <summary>The captions of all buttons of a dialog.</summary>
    /// <param name="pDialog">The dialog.</param>
    /// <returns>The captions without ampersands, joined by commas.</returns>
    class function Buttons(pDialog: HWND): string; static;
    /// <summary>Posts a click to a button.</summary>
    /// <param name="pButton">The button; 0 does nothing.</param>
    class procedure Click(pButton: HWND); static;
    /// <summary>Replaces the text of an edit or combo box.</summary>
    /// <param name="pWnd">The control.</param>
    /// <param name="pText">The text.</param>
    class procedure SetText(pWnd: HWND; const pText: string); static;
    /// <summary>Posts one key press.</summary>
    /// <param name="pWnd">Receiver.</param>
    /// <param name="pKey">Virtual key.</param>
    class procedure Key(pWnd: HWND; pKey: Word); static;
    /// <summary>Presses Ctrl and a letter in the thread of a window: its own key state is set, no key of the user is touched.</summary>
    /// <param name="pWnd">Receiver.</param>
    /// <param name="pLetter">Upper-case letter.</param>
    /// <returns>False when the key state could not be shared with that thread.</returns>
    class function CtrlKey(pWnd: HWND; pLetter: Char): Boolean; static;
    /// <summary>The lines of a list box.</summary>
    /// <param name="pList">The list box.</param>
    /// <returns>The lines.</returns>
    class function ListTexts(pList: HWND): TArray<string>; static;
    /// <summary>The number of lines of a list box.</summary>
    /// <param name="pList">The list box.</param>
    /// <returns>The count.</returns>
    class function ListCount(pList: HWND): Integer; static;
    /// <summary>The box of a row in a check list: read from the memory of the program, since no message tells it.</summary>
    /// <param name="pList">The check list.</param>
    /// <param name="pIndex">0 = the first row.</param>
    /// <returns>0 = off, 1 = on, 2 = grey, -1 = not readable.</returns>
    class function CheckState(pList: HWND; pIndex: Integer): Integer; static;
    /// <summary>Chooses a row of a list box and tells its form, as a click does.</summary>
    /// <param name="pList">The list box.</param>
    /// <param name="pIndex">0 = the first row.</param>
    class procedure Pick(pList: HWND; pIndex: Integer); static;
    /// <summary>The lines of a combo box.</summary>
    /// <param name="pCombo">The combo box.</param>
    /// <returns>The lines.</returns>
    class function ComboTexts(pCombo: HWND): TArray<string>; static;
    /// <summary>The selected line of a combo box.</summary>
    /// <param name="pCombo">The combo box.</param>
    /// <returns>Its index; -1 = none.</returns>
    class function ComboIndex(pCombo: HWND): Integer; static;
    /// <summary>Selects a line of a closed combo box and tells its form, as an arrow key does.</summary>
    /// <param name="pCombo">The combo box.</param>
    /// <param name="pIndex">The line.</param>
    class procedure ChooseCombo(pCombo: HWND; pIndex: Integer); static;
    /// <summary>One column of a list view in report style.</summary>
    /// <param name="pList">The list view.</param>
    /// <param name="pColumn">0 = the first.</param>
    /// <returns>One text per row.</returns>
    class function Column(pList: HWND; pColumn: Integer): TArray<string>; static;
    /// <summary>The number of rows of a list view.</summary>
    /// <param name="pList">The list view; 0 gives -1.</param>
    /// <returns>The count.</returns>
    class function RowCount(pList: HWND): Integer; static;
    /// <summary>Selects and focuses exactly one row, as a left click leaves it.</summary>
    /// <param name="pList">The list view.</param>
    /// <param name="pIndex">The row; -1 selects none.</param>
    class procedure SelectRow(pList: HWND; pIndex: Integer); static;
    /// <summary>Selects one more row.</summary>
    /// <param name="pList">The list view.</param>
    /// <param name="pIndex">The row.</param>
    class procedure AddSelected(pList: HWND; pIndex: Integer); static;
    /// <summary>Double-clicks the middle of a row of a list view.</summary>
    /// <param name="pList">The list view.</param>
    /// <param name="pIndex">The row.</param>
    class procedure DoubleClickRow(pList: HWND; pIndex: Integer); static;
    /// <summary>Double-clicks a line of a check list box near its right end, clear of the check box.</summary>
    /// <param name="pList">The list box.</param>
    /// <param name="pIndex">The line.</param>
    class procedure DoubleClickLine(pList: HWND; pIndex: Integer); static;
    /// <summary>Asks for the popup menu of a list view row, as a right click does.</summary>
    /// <param name="pList">The list view.</param>
    /// <param name="pIndex">The row; -1 = the empty space at three quarters of the height.</param>
    class procedure ContextMenu(pList: HWND; pIndex: Integer); static;
    /// <summary>The lines of an open popup menu.</summary>
    /// <param name="pPopup">The popup window.</param>
    /// <returns>The captions without ampersands; '[off] ' stands before a disabled one.</returns>
    class function PopupItems(pPopup: HWND): TArray<string>; static;
    /// <summary>Clicks the tab whose caption starts with this text, on whichever page control has it.</summary>
    /// <param name="pMain">The main window.</param>
    /// <param name="pName">The start of the caption.</param>
    /// <returns>False when no page control has such a tab.</returns>
    class function ClickTab(pMain: HWND; const pName: string): Boolean; static;
    /// <summary>The caption of the active tab.</summary>
    /// <param name="pPages">A page control.</param>
    /// <returns>The caption.</returns>
    class function ActiveTab(pPages: HWND): string; static;
    /// <summary>Posts the command of a main menu item, what a click on it sends.</summary>
    /// <param name="pMain">The main window. A VCL style paints its own menu bar, so the editor is asked for the menu.</param>
    /// <param name="pPath">Captions without ampersands, joined by '|'.</param>
    /// <returns>False when there is no such item.</returns>
    class function InvokeMenu(pMain: HWND; const pPath: string): Boolean; static;
    /// <summary>Whether a main menu item is enabled.</summary>
    /// <param name="pMain">The main window.</param>
    /// <param name="pPath">As for InvokeMenu.</param>
    /// <returns>False when it is disabled or missing.</returns>
    class function MenuEnabled(pMain: HWND; const pPath: string): Boolean; static;
    /// <summary>All main menu items of the first two levels.</summary>
    /// <param name="pMain">The main window.</param>
    /// <returns>'Top|Item' entries, each followed by ' ; '.</returns>
    class function MenuCaptions(pMain: HWND): string; static;
    /// <summary>Asks the editor a registered question without waiting longer than half a second.</summary>
    /// <param name="pMain">The main window.</param>
    /// <param name="pMessage">Name of the registered message.</param>
    /// <returns>The answer; -1 when it did not answer, which means its main thread is blocked.</returns>
    class function Ask(pMain: HWND; const pMessage: string): NativeInt; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  System.StrUtils,
  System.SysUtils,
  System.Types,
  Winapi.CommCtrl,
  Winapi.Messages,
  DLT.GuiStop;

const
  ANSWER_MS = 60_000; // how long a window may take for one message
  ANY_TEXT = '*';
  PLANT_VAR = 'DLTESTER_PLANT_GUI';
  MENU_QUERY = 'ConvRulesEditor.MainMenuHandle';
  ASK_MS = 500;
  TEXT_MS = 5_000;
  TEXT_SLACK = 1_024; // a longer text written between the two messages still fits
  READS = 5;
  NAME_CHARS = 256;
  REMOTE_BYTES = 4_096;
  TEXT_OFFSET = 512; // the text buffer behind the item record in the memory of the other process
  TEXT_CHARS = 1_024;
  WORD_BITS = 16;
  LOW_WORD = $FFFF;
  LINE_HEIGHT = 18; // ItemHeight of the class list of the editor
  LINE_INSET = 40;
  MN_GETHMENU = $01E1; // answers the HMENU of a popup window

type
  { Memory in the process of a window, freed with the record's Free. }
  TRemote = record
    Process: THandle;
    Mem: PByte;
    procedure Open(pWnd: HWND);
    procedure Put(const pData; pSize: NativeUInt);
    procedure Take(pOffset: Integer; var pData; pSize: NativeUInt);
    function Text(pOffset: Integer): string;
    procedure Free;
  end;

  TCollect = record
    Pid: DWORD;
    Items: TWnds;
  end;
  PCollect = ^TCollect;

procedure TRemote.Open(pWnd: HWND);
var
  Pid: DWORD;
begin
  GetWindowThreadProcessId(pWnd, Pid);
  Process:= OpenProcess(PROCESS_VM_OPERATION or PROCESS_VM_READ or PROCESS_VM_WRITE or PROCESS_QUERY_INFORMATION, False, Pid);
  Win32Check(Process <> 0);
  Mem:= VirtualAllocEx(Process, nil, REMOTE_BYTES, MEM_COMMIT or MEM_RESERVE, PAGE_READWRITE);
  if Mem = nil then
  begin
    var Error: DWORD:= GetLastError;
    CloseHandle(Process);
    RaiseLastOSError(Error);
  end;
end;

procedure TRemote.Put(const pData; pSize: NativeUInt);
var
  Done: NativeUInt;
begin
  Win32Check(WriteProcessMemory(Process, Mem, @pData, pSize, Done));
end;

procedure TRemote.Take(pOffset: Integer; var pData; pSize: NativeUInt);
var
  Done: NativeUInt;
begin
  Win32Check(ReadProcessMemory(Process, Mem + pOffset, @pData, pSize, Done));
end;

function TRemote.Text(pOffset: Integer): string;
var
  Buf: array[0..TEXT_CHARS] of Char;
begin
  FillChar(Buf, SizeOf(Buf), 0);
  Take(pOffset, Buf, TEXT_CHARS * SizeOf(Char));
  Result:= PChar(@Buf);
end;

procedure TRemote.Free;
begin
  VirtualFreeEx(Process, Mem, 0, MEM_RELEASE);
  CloseHandle(Process);
end;

function AddTop(pWnd: HWND; pData: LPARAM): BOOL; stdcall;
var
  Pid: DWORD;
begin
  Result:= True;
  GetWindowThreadProcessId(pWnd, Pid);
  if (Pid = PCollect(pData).Pid) and TDLGuiStop.Shown(pWnd) then PCollect(pData).Items:= PCollect(pData).Items + [pWnd];
end;

function AddKid(pWnd: HWND; pData: LPARAM): BOOL; stdcall;
begin
  Result:= True;
  PCollect(pData).Items:= PCollect(pData).Items + [pWnd];
end;

function Point2LParam(pX, pY: Integer): LPARAM;
begin
  Result:= LPARAM(((pY and LOW_WORD) shl WORD_BITS) or (pX and LOW_WORD));
end;

{ Every message with an answer goes through here: a program that hangs must not hang the test. }
function Send(pWnd: HWND; pMsg: UINT; pW: WPARAM; pL: LPARAM): NativeInt;
var
  Answer: DWORD_PTR;
begin
  Answer:= 0;
  if SendMessageTimeout(pWnd, pMsg, pW, pL, SMTO_NORMAL, ANSWER_MS, @Answer) = 0 then Exit(0);
  Result:= NativeInt(Answer);
end;

class function TGuiWin.Planted(const pName: string): Boolean;
begin
  var Faults: TArray<string>:= GetEnvironmentVariable(PLANT_VAR).Split([',']);
  Result:= MatchText(pName, Faults) or MatchText(Fixture + ':' + pName, Faults);
end;

class function TGuiWin.AnyPlanted: Boolean;
begin
  Result:= False;
  for var Fault: string in GetEnvironmentVariable(PLANT_VAR).Split([',']) do
    Result:= Result or ((Fault <> '') and not Fault.Contains(':')) or Fault.StartsWith(Fixture + ':', True);
end;

class procedure TGuiWin.Pause(pMs: Cardinal);
begin
  Winapi.Windows.Sleep(pMs);
end;

class function TGuiWin.Tops(pPid: DWORD): TWnds;
var
  Found: TCollect;
begin
  Found:= Default(TCollect);
  Found.Pid:= pPid;
  EnumWindows(@AddTop, LPARAM(@Found));
  Result:= Found.Items;
end;

class function TGuiWin.Kids(pParent: HWND): TWnds;
var
  Found: TCollect;
begin
  Found:= Default(TCollect);
  { 0 would list the windows of every program }
  if pParent <> 0 then EnumChildWindows(pParent, @AddKid, LPARAM(@Found));
  Result:= Found.Items;
end;

class function TGuiWin.Cls(pWnd: HWND): string;
var
  Buf: array[0..NAME_CHARS] of Char;
begin
  SetString(Result, Buf, GetClassName(pWnd, Buf, NAME_CHARS));
end;

function ReadText(pWnd: HWND): string;
var
  Len: DWORD_PTR;
begin
  Len:= 0;
  if (pWnd = 0) or (SendMessageTimeout(pWnd, WM_GETTEXTLENGTH, 0, 0, SMTO_NORMAL, TEXT_MS, @Len) = 0) then Exit('');
  var Cap: Integer:= Integer(Len) + TEXT_SLACK;
  SetLength(Result, Cap);
  if SendMessageTimeout(pWnd, WM_GETTEXT, Cap, LPARAM(PChar(Result)), SMTO_NORMAL, TEXT_MS, @Len) = 0 then Exit('');
  SetLength(Result, Len);
end;

class function TGuiWin.Txt(pWnd: HWND): string;
begin
  if Planted('blind') and MatchText(Cls(pWnd), ['TStatusBar', 'TMemo', 'TEdit', 'TComboBox', 'TRichEdit']) then Exit('');
  Result:= ReadText(pWnd);
  for var I: Integer:= 1 to READS do
  begin
    var Again: string:= ReadText(pWnd);
    if Again = Result then Exit;
    Result:= Again;
  end;
end;

class function TGuiWin.Rect(pWnd: HWND): TRect;
begin
  Result:= Default(TRect);
  GetWindowRect(pWnd, Result);
end;

class function TGuiWin.Shown(pWnd: HWND): Boolean;
begin
  Result:= (pWnd <> 0) and TDLGuiStop.Shown(pWnd);
end;

class function TGuiWin.Find(pParent: HWND; const pCls, pText: string): TWnds;
begin
  Result:= nil;
  if Planted('hide_' + pCls) then Exit;
  for var H: HWND in Kids(pParent) do
    if SameText(Cls(H), pCls) and ((pText = ANY_TEXT) or (Txt(H) = pText)) then Result:= Result + [H];
end;

class function TGuiWin.FindShown(pParent: HWND; const pCls, pText: string): TWnds;
begin
  Result:= nil;
  for var H: HWND in Find(pParent, pCls, pText) do
    if Shown(H) then Result:= Result + [H];
end;

class function TGuiWin.First(const pWnds: TWnds): HWND;
begin
  Result:= if pWnds = nil then 0 else pWnds[0];
end;

function Sorted(const pWnds: TWnds; const pKey: TFunc<HWND, Integer>): TWnds;
begin
  var List: TList<HWND>:= TList<HWND>.Create;
  try
    List.AddRange(pWnds);
    List.Sort(TComparer<HWND>.Construct(
      function(const pA, pB: HWND): Integer
      begin
        Result:= pKey(pA) - pKey(pB);
      end));
    Result:= List.ToArray;
  finally
    List.Free;
  end;
end;

class function TGuiWin.ByTop(const pWnds: TWnds): TWnds;
begin
  Result:= Sorted(pWnds,
    function(pWnd: HWND): Integer
    begin
      Result:= Rect(pWnd).Top;
    end);
end;

class function TGuiWin.ByLeft(const pWnds: TWnds): TWnds;
begin
  Result:= Sorted(pWnds,
    function(pWnd: HWND): Integer
    begin
      Result:= Rect(pWnd).Left;
    end);
end;

class function TGuiWin.Button(pDialog: HWND; const pCaption: string): HWND;
begin
  for var H: HWND in Find(pDialog, 'TButton') + Find(pDialog, 'Button') do
    if Txt(H).Replace('&', '') = pCaption then Exit(H);
  Result:= 0;
end;

class function TGuiWin.Buttons(pDialog: HWND): string;
begin
  Result:= '';
  for var H: HWND in Find(pDialog, 'TButton') + Find(pDialog, 'Button') do
    Result:= Result + (if Result = '' then '' else ',') + Txt(H).Replace('&', '');
end;

class procedure TGuiWin.Click(pButton: HWND);
begin
  if (pButton <> 0) and not Planted('deaf') then PostMessage(pButton, BM_CLICK, 0, 0);
end;

class procedure TGuiWin.SetText(pWnd: HWND; const pText: string);
begin
  Send(pWnd, WM_SETTEXT, 0, LPARAM(PChar(pText)));
end;

class procedure TGuiWin.Key(pWnd: HWND; pKey: Word);
begin
  if Planted('deaf') then Exit;
  PostMessage(pWnd, WM_KEYDOWN, pKey, 0);
  PostMessage(pWnd, WM_KEYUP, pKey, 0);
end;

class function TGuiWin.CtrlKey(pWnd: HWND; pLetter: Char): Boolean;
const
  DOWN = $80;
  HOLD_MS = 300; // the key state is read when the message is taken from the queue
var
  Keys, Before: TKeyboardState;
begin
  var Theirs: DWORD:= GetWindowThreadProcessId(pWnd, nil);
  Result:= AttachThreadInput(GetCurrentThreadId, Theirs, True);
  if not Result then Exit;
  try
    GetKeyboardState(Before);
    Keys:= Before;
    Keys[VK_CONTROL]:= DOWN;
    Keys[VK_LCONTROL]:= DOWN;
    Result:= SetKeyboardState(Keys);
    PostMessage(pWnd, WM_KEYDOWN, Ord(pLetter), 0);
    Sleep(HOLD_MS);
    Send(pWnd, WM_NULL, 0, 0);
    PostMessage(pWnd, WM_KEYUP, Ord(pLetter), 0);
    SetKeyboardState(Before);
  finally
    AttachThreadInput(GetCurrentThreadId, Theirs, False);
  end;
end;

function LinesOf(pWnd: HWND; pCount, pLength, pText: UINT): TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 0 to Integer(Send(pWnd, pCount, 0, 0)) - 1 do
  begin
    var S: string:= '';
    SetLength(S, Send(pWnd, pLength, I, 0) + TEXT_SLACK);
    SetLength(S, Send(pWnd, pText, I, LPARAM(PChar(S)))); // Windows copies the text of LB_ and CB_ messages between processes
    Result:= Result + [S];
  end;
end;

class function TGuiWin.ListTexts(pList: HWND): TArray<string>;
begin
  Result:= if Planted('blind') then nil else LinesOf(pList, LB_GETCOUNT, LB_GETTEXTLEN, LB_GETTEXT);
end;

class function TGuiWin.ListCount(pList: HWND): Integer;
begin
  Result:= if Planted('blind') then 0 else Send(pList, LB_GETCOUNT, 0, 0);
end;

class function TGuiWin.CheckState(pList: HWND; pIndex: Integer): Integer;
const
  STATE_AT = 16; // TCheckListBoxDataWrapper.FState behind the class pointer and the data
var
  Got: NativeUInt;
  Pid: DWORD;
  State: Byte;
begin
  { a row without a wrapper was never checked }
  var Data: NativeInt:= SendMessage(pList, LB_GETITEMDATA, pIndex, 0);
  if Data = 0 then Exit(0);
  Result:= -1;
  if Data = LB_ERR then Exit;
  GetWindowThreadProcessId(pList, Pid);
  var Process: THandle:= OpenProcess(PROCESS_VM_READ, False, Pid);
  if Process = 0 then Exit;
  try
    if ReadProcessMemory(Process, Pointer(Data + STATE_AT), @State, SizeOf(State), Got) then Result:= State;
  finally
    CloseHandle(Process);
  end;
end;

class procedure TGuiWin.Pick(pList: HWND; pIndex: Integer);
begin
  SendMessage(pList, LB_SETCURSEL, pIndex, 0);
  SendMessage(GetParent(pList), WM_COMMAND, MakeWParam(0, LBN_SELCHANGE), LPARAM(pList));
end;
class function TGuiWin.ComboTexts(pCombo: HWND): TArray<string>;
begin
  Result:= LinesOf(pCombo, CB_GETCOUNT, CB_GETLBTEXTLEN, CB_GETLBTEXT);
end;

class function TGuiWin.ComboIndex(pCombo: HWND): Integer;
begin
  Result:= Integer(Send(pCombo, CB_GETCURSEL, 0, 0));
end;

class procedure TGuiWin.ChooseCombo(pCombo: HWND; pIndex: Integer);
begin
  Send(pCombo, CB_SETCURSEL, pIndex, 0);
  { the VCL gives a control the 32-bit id of its handle: only the low word goes beside the notification code }
  Send(GetParent(pCombo), WM_COMMAND, WPARAM((CBN_SELCHANGE shl WORD_BITS) or (GetDlgCtrlID(pCombo) and LOW_WORD)), LPARAM(pCombo));
end;

class function TGuiWin.RowCount(pList: HWND): Integer;
begin
  Result:= if pList = 0 then -1 else Integer(Send(pList, LVM_GETITEMCOUNT, 0, 0));
end;

class function TGuiWin.Column(pList: HWND; pColumn: Integer): TArray<string>;
var
  Item: TLVItem;
  Remote: TRemote;
begin
  Result:= nil;
  if (pList = 0) or Planted('blind') then Exit;
  Remote.Open(pList);
  try
    for var I: Integer:= 0 to RowCount(pList) - 1 do
    begin
      Item:= Default(TLVItem);
      Item.iSubItem:= pColumn;
      Item.pszText:= PChar(Remote.Mem + TEXT_OFFSET);
      Item.cchTextMax:= TEXT_CHARS;
      Remote.Put(Item, SizeOf(Item));
      Send(pList, LVM_GETITEMTEXT, I, LPARAM(Remote.Mem));
      Result:= Result + [Remote.Text(TEXT_OFFSET)];
    end;
  finally
    Remote.Free;
  end;
end;

class procedure TGuiWin.SetRowState(pList: HWND; pIndex: Integer; pState: UINT);
var
  Item: TLVItem;
  Remote: TRemote;
begin
  Remote.Open(pList);
  try
    Item:= Default(TLVItem);
    Item.state:= pState;
    Item.stateMask:= LVIS_FOCUSED or LVIS_SELECTED;
    Remote.Put(Item, SizeOf(Item));
    Send(pList, LVM_SETITEMSTATE, WPARAM(pIndex), LPARAM(Remote.Mem));
  finally
    Remote.Free;
  end;
end;

class procedure TGuiWin.SelectRow(pList: HWND; pIndex: Integer);
begin
  SetRowState(pList, -1, 0);
  if pIndex >= 0 then SetRowState(pList, pIndex, LVIS_FOCUSED or LVIS_SELECTED);
end;

class procedure TGuiWin.AddSelected(pList: HWND; pIndex: Integer);
begin
  SetRowState(pList, pIndex, LVIS_FOCUSED or LVIS_SELECTED);
end;

class function TGuiWin.RowPoint(pList: HWND; pIndex: Integer): TPoint;
var
  R: TRect;
  Remote: TRemote;
begin
  Remote.Open(pList);
  try
    R:= Default(TRect); // Left = LVIR_BOUNDS
    Remote.Put(R, SizeOf(R));
    Send(pList, LVM_GETITEMRECT, pIndex, LPARAM(Remote.Mem));
    Remote.Take(0, R, SizeOf(R));
  finally
    Remote.Free;
  end;
  Result:= R.CenterPoint;
end;

class procedure TGuiWin.MouseClicks(pWnd: HWND; pX, pY: Integer; pDouble: Boolean);
begin
  var At: LPARAM:= Point2LParam(pX, pY);
  PostMessage(pWnd, WM_LBUTTONDOWN, MK_LBUTTON, At);
  PostMessage(pWnd, WM_LBUTTONUP, 0, At);
  if not pDouble then Exit;
  PostMessage(pWnd, WM_LBUTTONDBLCLK, MK_LBUTTON, At);
  PostMessage(pWnd, WM_LBUTTONUP, 0, At);
end;

class procedure TGuiWin.DoubleClickRow(pList: HWND; pIndex: Integer);
begin
  var P: TPoint:= RowPoint(pList, pIndex);
  MouseClicks(pList, P.X, P.Y, True);
end;

class procedure TGuiWin.DoubleClickLine(pList: HWND; pIndex: Integer);
begin
  MouseClicks(pList, Rect(pList).Width - LINE_INSET, LINE_HEIGHT div 2 + LINE_HEIGHT * pIndex, True);
end;

class procedure TGuiWin.ContextMenu(pList: HWND; pIndex: Integer);
var
  P: TPoint;
begin
  if pIndex >= 0 then
  begin
    P:= RowPoint(pList, pIndex);
    ClientToScreen(pList, P);
  end
  else
  begin
    var R: TRect:= Rect(pList);
    P:= Point(R.Left + LINE_INSET, R.Top + R.Height * 3 div 4);
  end;
  PostMessage(pList, WM_CONTEXTMENU, pList, Point2LParam(P.X, P.Y));
end;

class function TGuiWin.PopupItems(pPopup: HWND): TArray<string>;
begin
  Result:= nil;
  var Menu: HMENU:= HMENU(Send(pPopup, MN_GETHMENU, 0, 0));
  for var I: Integer:= 0 to GetMenuItemCount(Menu) - 1 do
  begin
    var Off: Boolean:= GetMenuState(Menu, I, MF_BYPOSITION) and (MF_GRAYED or MF_DISABLED) <> 0;
    Result:= Result + [(if Off then '[off] ' else '') + MenuText(Menu, I)];
  end;
end;

{ The caption of tab pIndex, and its rectangle left in the remote memory. }
function TabText(pPages: HWND; pIndex: Integer; var pRemote: TRemote): string;
var
  Item: TTCItem;
begin
  Item:= Default(TTCItem);
  Item.mask:= TCIF_TEXT;
  Item.pszText:= PChar(pRemote.Mem + TEXT_OFFSET);
  Item.cchTextMax:= TEXT_CHARS;
  pRemote.Put(Item, SizeOf(Item));
  Send(pPages, TCM_GETITEM, pIndex, LPARAM(pRemote.Mem));
  Result:= pRemote.Text(TEXT_OFFSET);
end;

class function TGuiWin.ClickTab(pMain: HWND; const pName: string): Boolean;
var
  R: TRect;
  Remote: TRemote;
begin
  for var Pages: HWND in Find(pMain, 'TPageControl') do
  begin
    Remote.Open(Pages);
    try
      for var I: Integer:= 0 to Integer(Send(Pages, TCM_GETITEMCOUNT, 0, 0)) - 1 do
        if TabText(Pages, I, Remote).StartsWith(pName) then
        begin
          Send(Pages, TCM_GETITEMRECT, I, LPARAM(Remote.Mem));
          Remote.Take(0, R, SizeOf(R));
          MouseClicks(Pages, R.CenterPoint.X, R.CenterPoint.Y, False);
          Exit(True);
        end;
    finally
      Remote.Free;
    end;
  end;
  Result:= False;
end;

class function TGuiWin.ActiveTab(pPages: HWND): string;
var
  Remote: TRemote;
begin
  Remote.Open(pPages);
  try
    Result:= TabText(pPages, Send(pPages, TCM_GETCURSEL, 0, 0), Remote);
  finally
    Remote.Free;
  end;
end;

class function TGuiWin.MenuOf(pMain: HWND): HMENU;
begin
  Result:= GetMenu(pMain);
  if Result = 0 then Result:= HMENU(Send(pMain, RegisterWindowMessage(MENU_QUERY), 0, 0));
end;

class function TGuiWin.MenuText(pMenu: HMENU; pIndex: Integer): string;
var
  Buf: array[0..NAME_CHARS] of Char;
begin
  SetString(Result, Buf, GetMenuString(pMenu, pIndex, Buf, NAME_CHARS, MF_BYPOSITION));
  Result:= Result.Replace('&', '');
  var Tab: Integer:= Result.IndexOf(#9); // the VCL appends the shortcut behind a tab
  if Tab >= 0 then Result:= Result.Substring(0, Tab);
end;

class function TGuiWin.FindMenu(pMain: HWND; const pPath: string; out pMenu: HMENU; out pIndex: Integer): Boolean;
begin
  pMenu:= MenuOf(pMain);
  pIndex:= -1;
  var Parts: TArray<string>:= pPath.Split(['|']);
  for var Level: Integer:= 0 to High(Parts) do
  begin
    if Level > 0 then pMenu:= GetSubMenu(pMenu, pIndex);
    pIndex:= -1;
    for var I: Integer:= 0 to GetMenuItemCount(pMenu) - 1 do
      if MenuText(pMenu, I) = Parts[Level] then
      begin
        pIndex:= I;
        Break;
      end;
    if pIndex < 0 then Exit(False);
  end;
  Result:= True;
end;

class function TGuiWin.InvokeMenu(pMain: HWND; const pPath: string): Boolean;
var
  Index: Integer;
  Menu: HMENU;
begin
  Result:= not Planted('nomenu') and FindMenu(pMain, pPath, Menu, Index) and PostMessage(pMain, WM_COMMAND, GetMenuItemID(Menu, Index), 0);
end;

class function TGuiWin.MenuEnabled(pMain: HWND; const pPath: string): Boolean;
var
  Index: Integer;
  Menu: HMENU;
begin
  if Planted('allenabled') then Exit(True);
  Result:= FindMenu(pMain, pPath, Menu, Index) and (GetMenuState(Menu, Index, MF_BYPOSITION) and (MF_GRAYED or MF_DISABLED) = 0);
end;

class function TGuiWin.MenuCaptions(pMain: HWND): string;
begin
  if Planted('nocaptions') then Exit('');
  Result:= '';
  var Bar: HMENU:= MenuOf(pMain);
  for var Top: Integer:= 0 to GetMenuItemCount(Bar) - 1 do
  begin
    var Sub: HMENU:= GetSubMenu(Bar, Top);
    if Sub <> 0 then
      for var I: Integer:= 0 to GetMenuItemCount(Sub) - 1 do
        Result:= Result + MenuText(Bar, Top) + '|' + MenuText(Sub, I) + ' ; ';
  end;
end;

class function TGuiWin.Ask(pMain: HWND; const pMessage: string): NativeInt;
var
  Answer: DWORD_PTR;
begin
  Answer:= 0;
  if SendMessageTimeout(pMain, RegisterWindowMessage(PChar(pMessage)), 0, 0, SMTO_ABORTIFHUNG, ASK_MS, @Answer) = 0 then Exit(-1);
  Result:= NativeInt(Answer);
end;

end.