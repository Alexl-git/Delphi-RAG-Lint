unit DLT.V311guiconv.Editor;

/// <summary>One launched rule editor and the steps every driver takes with it, and the base class of the ported drivers.</summary>
/// <remarks>Each driver was a script that runs once and checks as it goes: here Drive runs once per fixture on a desktop of its own, records every
/// check, and one test per check reports it. A wait ends as soon as its condition holds; its limit is long because the battery runs on a full
/// machine at the lowest priority. The profile of the editor (scratch indexes) lies in the stage folder.</remarks>

interface

uses
  System.Generics.Collections,
  System.SysUtils,
  Winapi.Windows,
  DUnitX.TestFramework,
  DLT.V311guiconv.Win;

const
  /// <summary>Limit in seconds for a step that calls the engine.</summary>
  SLOW_SEC = 900;
  /// <summary>Limit in seconds for a step of the editor alone.</summary>
  STEP_SEC = 120;
  /// <summary>How long in seconds a window that must not come is waited for.</summary>
  ABSENT_SEC = 3;

type
  /// <summary>The time of a run with a planted fault is up.</summary>
  EGuiPlantedEnd = class(Exception);

  /// <summary>One launched ConvRulesEditor.exe.</summary>
  TGuiEditor = class
  strict private
    FJob: THandle;
    FMain: HWND;
    FPid: DWORD;
    FProcess: THandle;
    FStart: UInt64;
    function DialogEdit(pDialog: HWND): HWND;
    function FileDialog(const pButton, pPath: string): string;
    procedure Quit;
  public
    /// <summary>True: the editor uses the atom table of the tester, for a test that looks into the table.</summary>
    class var SharesAtoms: Boolean;
    /// <summary>When a run with a planted fault gives up at its next wait; 0 = never. What it checked before stays, the rest counts as not reached.</summary>
    class var PlantedUntil: UInt64;
    /// <summary>The editors that are open now, for Wait.</summary>
    class var Open: TArray<TGuiEditor>;
    /// <summary>Starts the editor and waits for its main window.</summary>
    /// <param name="pArgs">Its command line.</param>
    /// <exception cref="EOSError">It could not be started.</exception>
    constructor Create(const pArgs: array of string);
    /// <summary>Closes it, a changed book unsaved, and ends what it started.</summary>
    destructor Destroy; override;
    /// <summary>Polls a condition ten times a second.</summary>
    /// <param name="pSec">Limit in seconds; 0 looks once.</param>
    /// <param name="pCond">The condition.</param>
    /// <returns>Whether it became true.</returns>
    /// <exception cref="EDLGuiStuck">In a wait longer than TDLGuiWatch.LimitMs all open editors and their engines did nothing for that long: a dialog nobody
    /// answers. Pictures and texts of the windows were kept; the driver ends here, and each check it did not reach reports them.</exception>
    class function Wait(pSec: Double; const pCond: TFunc<Boolean>): Boolean; static;
    /// <summary>Waits for a window of a class.</summary>
    /// <param name="pCls">Class name.</param>
    /// <param name="pSec">Limit; 0 looks once.</param>
    /// <returns>The window; 0 = none.</returns>
    function WaitCls(const pCls: string; pSec: Double): HWND;
    /// <summary>Waits for a window with a caption. The time does not count while a progress window is up.</summary>
    /// <param name="pCaption">The whole caption.</param>
    /// <param name="pSec">Limit after the last progress window.</param>
    /// <returns>The window; 0 = none.</returns>
    function WaitCaption(const pCaption: string; pSec: Double): HWND;
    /// <summary>Waits until a window is gone.</summary>
    /// <param name="pWnd">The window.</param>
    /// <param name="pSec">Limit.</param>
    /// <returns>True when it is gone.</returns>
    function WaitGone(pWnd: HWND; pSec: Double): Boolean;
    /// <summary>Waits until the editor has nothing to do: no progress window, dialog or engine call, its window enabled, its answer "idle".</summary>
    /// <param name="pSec">Limit.</param>
    /// <param name="pQuietMs">How long all of it must hold.</param>
    /// <returns>False at the limit.</returns>
    function Idle(pSec: Double = SLOW_SEC; pQuietMs: Integer = 1_000): Boolean;
    /// <summary>The number of engines the editor has running.</summary>
    /// <returns>The count.</returns>
    function Engines: Integer;
    /// <summary>All windows of the editor for a failure message.</summary>
    /// <returns>Class and caption of each.</returns>
    function Forms: string;
    /// <summary>Text of the status bar.</summary>
    /// <returns>The text.</returns>
    function Status: string;
    /// <summary>Waits for a status line.</summary>
    /// <param name="pPattern">Regular expression.</param>
    /// <param name="pSec">Limit.</param>
    /// <returns>The status line that matched, else the last one.</returns>
    function WaitStatus(const pPattern: string; pSec: Double): string;
    /// <summary>Waits for a status line other than pBefore.</summary>
    /// <param name="pBefore">The line before the step.</param>
    /// <param name="pSec">Limit.</param>
    /// <returns>The status line at the end.</returns>
    function WaitNewStatus(const pBefore: string; pSec: Double): string;
    /// <summary>Whether the status line matches now.</summary>
    /// <param name="pPattern">Regular expression.</param>
    /// <returns>True when it does.</returns>
    function StatusIs(const pPattern: string): Boolean;
    /// <summary>Shows a tab of the main window and waits for it.</summary>
    /// <param name="pName">The start of its caption.</param>
    /// <returns>False when it did not come up.</returns>
    function ShowTab(const pName: string): Boolean;
    /// <summary>Whether a tab is the active one.</summary>
    /// <param name="pName">The start of its caption.</param>
    /// <returns>True when a page control shows it.</returns>
    function TabUp(const pName: string): Boolean;
    /// <summary>The rule book as text, from the tab Raw DSL.</summary>
    /// <returns>The text; '' for an empty book.</returns>
    /// <exception cref="EInvalidOperation">The tab did not come up.</exception>
    function Raw: string;
    /// <summary>Chooses a main menu item.</summary>
    /// <param name="pPath">'File|Save As...'.</param>
    /// <returns>False when there is no such item.</returns>
    function Menu(const pPath: string): Boolean;
    /// <summary>Types a name into a unit picker and presses OK.</summary>
    /// <param name="pCaption">Caption of the picker.</param>
    /// <param name="pText">The name.</param>
    /// <returns>'' = done, else what was missing.</returns>
    function PickTyped(const pCaption, pText: string): string;
    /// <summary>Presses a button of the next message box.</summary>
    /// <param name="pButton">Caption without ampersand.</param>
    /// <param name="pSec">How long to wait for the box.</param>
    /// <returns>'' = done and the box is gone, else what was missing.</returns>
    function Answer(const pButton: string; pSec: Double = STEP_SEC): string;
    /// <summary>The text of a message box: the box copies itself when Ctrl+C reaches it, its label has no window to ask.</summary>
    /// <param name="pBox">The box.</param>
    /// <returns>The message; '' when nothing was copied.</returns>
    function BoxText(pBox: HWND): string;
    /// <summary>Types a path into the Save dialog and presses Save.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>'' = done, else what was missing.</returns>
    function SaveTo(const pPath: string): string;
    /// <summary>Types a path into the Open dialog and presses Open.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>'' = done, else what was missing.</returns>
    function OpenFrom(const pPath: string): string;
    /// <summary>The two boxes for the source and target class.</summary>
    /// <returns>From, To.</returns>
    function ClassBoxes: TWnds;
    /// <summary>The list on the tab Classes that shows the classes of the form.</summary>
    /// <returns>The list; 0 = none.</returns>
    function ClassList: HWND;
    /// <summary>Double-clicks a class on the tab Classes: opens its rule.</summary>
    /// <param name="pClass">Class name.</param>
    /// <returns>'' = done, else what was missing.</returns>
    function OpenClass(const pClass: string): string;
    /// <summary>The list on the tab Unit Rules, when it has a row of this kind.</summary>
    /// <param name="pKind">First column, e.g. #use.</param>
    /// <returns>The list; 0 = none.</returns>
    function UnitList(const pKind: string): HWND;
    /// <summary>Waits for the end of the program.</summary>
    /// <param name="pSec">Limit.</param>
    /// <returns>True when it has ended.</returns>
    function Ended(pSec: Double): Boolean;
    /// <summary>The main window; 0 = it did not come.</summary>
    property Main: HWND read FMain;
    /// <summary>Process id.</summary>
    property Pid: DWORD read FPid;
    /// <summary>Tick count at the start.</summary>
    property Start: UInt64 read FStart;
  end;

  /// <summary>A driver of the editor as a DUnitX fixture: a descendant writes Drive and one test method over its check names.</summary>
  /// <remarks>DLTESTER_PLANT_GUI=fault names in the environment let Planted answer True: the descendant then breaks its own input, so that the checks are
  /// seen red.</remarks>
  TGuiFixture = class abstract
  strict private
    FCrash: string;
    FDetails: TDictionary<string, string>;
    FOks: TDictionary<string, Boolean>;
    FSkip: string;
    FWork: string;
    procedure TakeOver;
  protected
    /// <summary>The script: starts editors, works them, calls Check.</summary>
    procedure Drive; virtual; abstract;
    /// <summary>Whether the run needs a clipboard of its own, which only a window station of its own has.</summary>
    /// <returns>False unless overridden.</returns>
    function NeedsClipboard: Boolean; virtual;
    /// <summary>Whether the run needs modal windows that switch the editor off. The VCL does that to visible windows only, and in a window station of
    /// its own no window counts as visible: the driver then runs on a hidden desktop of the interactive station.</summary>
    /// <returns>False unless overridden.</returns>
    function NeedsModal: Boolean; virtual;
    /// <summary>Records a check.</summary>
    /// <param name="pName">Its name in the PowerShell driver.</param>
    /// <param name="pOk">The verdict.</param>
    /// <param name="pDetail">Shown when it is red.</param>
    /// <returns>The verdict.</returns>
    function Check(const pName: string; pOk: Boolean; const pDetail: string = ''): Boolean;
    /// <summary>Asserts a recorded check.</summary>
    /// <param name="pName">Its name. One that was never reached is red.</param>
    procedure Verdict(const pName: string);
    /// <summary>Whether a fault is planted.</summary>
    /// <param name="pName">Name of the fault.</param>
    /// <returns>True when DLTESTER_PLANT_GUI holds the name.</returns>
    class function Planted(const pName: string): Boolean; static;
    /// <summary>A path in the scratch folder of the fixture.</summary>
    /// <param name="pName">Relative name.</param>
    /// <returns>Full path.</returns>
    function P(const pName: string): string;
    /// <summary>Writes an ASCII file with CRLF into the scratch folder.</summary>
    /// <param name="pName">Relative name; its folder is made.</param>
    /// <param name="pText">The text.</param>
    /// <returns>Full path.</returns>
    function Put(const pName, pText: string): string;
    /// <summary>Reads a file another program may be writing.</summary>
    /// <param name="pPath">Full path.</param>
    /// <returns>The text; '' when it is missing.</returns>
    class function Load(const pPath: string): string; static;
    /// <summary>Regular expression test with multi-line anchors, upper and lower case the same, as PowerShell -match.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">The expression.</param>
    /// <returns>True when it matches.</returns>
    class function Match(const pText, pPattern: string): Boolean; static;
    /// <summary>Counts the matches of an expression.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">The expression.</param>
    /// <returns>The count.</returns>
    class function Matches(const pText, pPattern: string): Integer; static;
    /// <summary>A text on one line, for a detail.</summary>
    /// <param name="pText">The text.</param>
    /// <returns>The text with ' / ' for line ends.</returns>
    class function Flat(const pText: string): string; static;
  public
    /// <summary>Runs the script once.</summary>
    [SetupFixture]
    procedure RunDriver;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture]
    procedure EndDriver;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Math,
  System.RegularExpressions,
  System.StrUtils,
  Winapi.Messages,
  Winapi.TlHelp32,
  DLT.GuiDriver,
  DLB.TestXml,
  DLT.GuiStop,
  DLT.GuiWatch,
  DLT.JobAtoms,
  DLT.OwnStation,
  DLT.Paths,
  DLT.Process,
  DLT.V311guiconv.Clip,
  DLT.V311guiconv.Stage,
  DLT.WorkDir;

const
  PLANT_SEC = 150;
  PLANTED_RUN_MS = 1_500_000;
  POLL_MS = 100;
  SKIPPED = 'SKIP: ';
  MS_PER_SEC = 1_000;
  TAB_MS = 300; // from the active tab to its painted content
  QUIT_SEC = 20;
  BUSY_QUERY = 'ConvRulesEditor.Busy';
  ANSWER_IDLE = 1;
  FILE_NAME_BOX = $47C; // cmb13: the box of the file name in a common dialog
  ROW2_TOP = 20; // the class boxes stand this far below the button Pick...
  ROW2_BOTTOM = 45;
  COPY_TRIES = 6;
  SCRATCH_VARS: array[0..1] of string = ('LOCALAPPDATA', 'APPDATA');

{ TGuiEditor }

constructor TGuiEditor.Create(const pArgs: array of string);
var
  Pi: TProcessInformation;
  Saved: array[0..1] of string;
  Si: TStartupInfo;
begin
  inherited Create;
  var Profile: string:= TPath.Combine(TGuiStage.Dir, 'profile');
  var Cmd: string:= TDLProcess.QuoteArg(TGuiStage.Editor);
  for var Arg: string in pArgs do Cmd:= Cmd + ' ' + TDLProcess.QuoteArg(Arg);
  UniqueString(Cmd);
  Si:= Default(TStartupInfo);
  Si.cb:= SizeOf(Si);
  var Desktop: string:= TDLGuiStop.ThreadDesktop;
  Si.lpDesktop:= PChar(Desktop);
  FJob:= CreateJobObject(nil, nil);
  Win32Check(FJob <> 0);
  FStart:= GetTickCount64;
  for var I: Integer:= 0 to High(SCRATCH_VARS) do
  begin
    Saved[I]:= GetEnvironmentVariable(SCRATCH_VARS[I]);
    SetEnvironmentVariable(PChar(SCRATCH_VARS[I]), PChar(Profile));
  end;
  SetEnvironmentVariable('DRAGLINT_LAYOUT', 'v1'); // the manifest beside the engine, not the one of the user
  try
    Win32Check(CreateProcess(PChar(TGuiStage.Editor), PChar(Cmd), nil, nil, False, CREATE_SUSPENDED, nil, PChar(TGuiStage.Dir), Si, Pi));
  finally
    for var I: Integer:= 0 to High(SCRATCH_VARS) do SetEnvironmentVariable(PChar(SCRATCH_VARS[I]), PChar(Saved[I]));
    SetEnvironmentVariable('DRAGLINT_LAYOUT', nil);
  end;
  TDLProcess.NoteSpawn;
  FProcess:= Pi.hProcess;
  FPid:= Pi.dwProcessId;
  if not AssignProcessToJobObject(FJob, FProcess) then
  begin
    var Error: DWORD:= GetLastError;
    TerminateProcess(FProcess, 1); // suspended: it has no window and no atom yet
    RaiseLastOSError(Error);
  end;
  { an editor that is killed leaves nothing in the table of the station }
  if not SharesAtoms then TDLJobAtoms.OwnTable(FProcess);
  ResumeThread(Pi.hThread);
  CloseHandle(Pi.hThread);
  Open:= Open + [Self];
  FMain:= if TGuiWin.Planted('nomain') then 0 else WaitCls(CLS_MAIN, STEP_SEC);
end;

procedure TGuiEditor.Quit;
begin
  Wait(QUIT_SEC,
    function: Boolean
    begin
      for var H: HWND in TGuiWin.Tops(FPid) do
        if (TGuiWin.Cls(H) = CLS_MESSAGE) or (TGuiWin.Cls(H) = CLS_DIALOG) or (TGuiWin.Cls(H) = CLS_WAIT) then
        begin
          var B: HWND:= TGuiWin.Button(H, 'No');
          if B = 0 then B:= TGuiWin.Button(H, 'Cancel');
          if B = 0 then PostMessage(H, WM_CLOSE, 0, 0) else TGuiWin.Click(B);
        end
        else if IsWindowEnabled(H) then PostMessage(H, WM_CLOSE, 0, 0);
      Result:= WaitForSingleObject(FProcess, POLL_MS * 3) = WAIT_OBJECT_0;
    end);
  if WaitForSingleObject(FProcess, 0) <> WAIT_OBJECT_0 then TDLGuiStop.CloseWindows(FProcess, FPid);
end;

destructor TGuiEditor.Destroy;
begin
  var Others: TArray<TGuiEditor>:= [];
  for var Editor: TGuiEditor in Open do
    if Editor <> Self then Others:= Others + [Editor];
  Open:= Others;
  if FProcess <> 0 then
  begin
    Quit;
    TerminateJobObject(FJob, 1);
    WaitForSingleObject(FProcess, QUIT_SEC * MS_PER_SEC);
    CloseHandle(FProcess);
  end;
  if FJob <> 0 then CloseHandle(FJob);
  inherited;
end;

class function TGuiEditor.Wait(pSec: Double; const pCond: TFunc<Boolean>): Boolean;
begin
  { a planted fault makes waits run to their limit }
  var Stop: UInt64:= GetTickCount64 + Round((if TGuiWin.AnyPlanted then Min(pSec, PLANT_SEC) else pSec) * MS_PER_SEC);
  var Still: TDLStillness:= TDLStillness.Start;
  var Watched: Boolean:= (pSec * MS_PER_SEC > TDLGuiWatch.LimitMs) and (Length(Open) > 0) and not TGuiWin.AnyPlanted;
  repeat
    Result:= pCond();
    if Result or (GetTickCount64 >= Stop) then Exit;
    if (PlantedUntil > 0) and (GetTickCount64 > PlantedUntil) then
    begin
      PlantedUntil:= 0; // the editor is still closed the ordinary way
      raise EGuiPlantedEnd.Create('the time of a run with a planted fault is up');
    end;
    if Watched then
    begin
      var Pids: TArray<DWORD>:= [];
      for var Editor: TGuiEditor in Open do Pids:= Pids + [Editor.Pid];
      if Still.StillMs(Pids) >= TDLGuiWatch.LimitMs then
      begin
        var Why: string:= Format('the editor stood still for %d s: it and its engines used no processor', [TDLGuiWatch.LimitMs div MS_PER_SEC]);
        raise EDLGuiStuck.Create(Why + '; ' + TDLGuiWatch.Keep(Pids[High(Pids)], 0, Why));
      end;
    end;
    Sleep(POLL_MS);
  until False;
end;

function TGuiEditor.WaitCls(const pCls: string; pSec: Double): HWND;
begin
  var Found: HWND:= 0;
  Wait(pSec,
    function: Boolean
    begin
      for var H: HWND in TGuiWin.Tops(FPid) do
        if TGuiWin.Cls(H) = pCls then Found:= H;
      Result:= (Found <> 0) or (WaitForSingleObject(FProcess, 0) = WAIT_OBJECT_0);
    end);
  Result:= Found;
end;

function TGuiEditor.WaitCaption(const pCaption: string; pSec: Double): HWND;
begin
  var Found: HWND:= 0;
  var Quiet: UInt64:= GetTickCount64;
  Wait(SLOW_SEC,
    function: Boolean
    begin
      for var H: HWND in TGuiWin.Tops(FPid) do
      begin
        if TGuiWin.Txt(H) = pCaption then Found:= H;
        if TGuiWin.Cls(H) = CLS_WAIT then Quiet:= GetTickCount64;
      end;
      Result:= (Found <> 0) or (GetTickCount64 - Quiet > pSec * MS_PER_SEC) or (WaitForSingleObject(FProcess, 0) = WAIT_OBJECT_0);
    end);
  Result:= Found;
end;

function TGuiEditor.WaitGone(pWnd: HWND; pSec: Double): Boolean;
begin
  Result:= Wait(pSec,
    function: Boolean
    begin
      Result:= not TGuiWin.Shown(pWnd);
    end);
end;

function TGuiEditor.Engines: Integer;
var
  Entry: TProcessEntry32;
begin
  Result:= 0;
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then Exit;
  try
    Entry.dwSize:= SizeOf(Entry);
    if Process32First(Snap, Entry) then
      repeat
        if (Entry.th32ParentProcessID = FPid) and SameText(Entry.szExeFile, 'drag-lint.exe') then Inc(Result);
      until not Process32Next(Snap, Entry);
  finally
    CloseHandle(Snap);
  end;
end;

function TGuiEditor.Idle(pSec: Double; pQuietMs: Integer): Boolean;
begin
  if FMain = 0 then Exit(False);
  var Since: UInt64:= 0;
  Result:= Wait(pSec,
    function: Boolean
    begin
      var Busy: Boolean:= not IsWindowEnabled(FMain) or (TGuiWin.Ask(FMain, BUSY_QUERY) <> ANSWER_IDLE) or (Engines > 0);
      for var H: HWND in TGuiWin.Tops(FPid) do
        if MatchText(TGuiWin.Cls(H), [CLS_WAIT, CLS_MESSAGE, CLS_DIALOG]) then Busy:= True;
      if Busy then Since:= 0
      else if Since = 0 then Since:= GetTickCount64;
      Result:= (Since <> 0) and (GetTickCount64 - Since >= UInt64(pQuietMs));
    end);
end;

function TGuiEditor.Forms: string;
begin
  Result:= '';
  for var H: HWND in TGuiWin.Tops(FPid) do
    if not MatchText(TGuiWin.Cls(H), ['TApplication', 'THintWindow']) then
    begin
      Result:= Result + TGuiWin.Cls(H) + '/' + TGuiWin.Txt(H);
      for var S: HWND in TGuiWin.Find(H, 'Static') do Result:= Result + ' [' + TGuiWin.Txt(S) + ']';
      Result:= Result + ' | ';
    end;
end;

function TGuiEditor.Status: string;
begin
  Result:= TGuiWin.Txt(TGuiWin.First(TGuiWin.Find(FMain, 'TStatusBar')));
end;

function TGuiEditor.StatusIs(const pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(Status, pPattern, [roIgnoreCase]);
end;

function TGuiEditor.WaitStatus(const pPattern: string; pSec: Double): string;
begin
  var Last: string:= '';
  Wait(pSec,
    function: Boolean
    begin
      Last:= Status;
      Result:= TRegEx.IsMatch(Last, pPattern, [roIgnoreCase]) or (WaitForSingleObject(FProcess, 0) = WAIT_OBJECT_0);
    end);
  Result:= Last;
end;

function TGuiEditor.WaitNewStatus(const pBefore: string; pSec: Double): string;
begin
  Wait(pSec,
    function: Boolean
    begin
      Result:= Status <> pBefore;
    end);
  Sleep(TAB_MS);
  Result:= Status;
end;

function TGuiEditor.TabUp(const pName: string): Boolean;
begin
  for var Pages: HWND in TGuiWin.Find(FMain, 'TPageControl') do
    if TGuiWin.ActiveTab(Pages).StartsWith(pName) then Exit(True);
  Result:= False;
end;

function TGuiEditor.ShowTab(const pName: string): Boolean;
const
  AGAIN_MS = 2_000;
begin
  { a busy editor drops the click }
  var Clicked: UInt64:= 0;
  Result:= Wait(STEP_SEC,
    function: Boolean
    begin
      Result:= (Clicked <> 0) and TabUp(pName);
      if Result or (GetTickCount64 - Clicked < AGAIN_MS) then Exit;
      TGuiWin.ClickTab(FMain, pName);
      Clicked:= GetTickCount64;
    end);
  Sleep(TAB_MS);
end;

function TGuiEditor.Raw: string;
begin
  Result:= '';
  if not ShowTab('Raw DSL') then raise EInvalidOperation.Create('the tab Raw DSL did not come up: ' + Forms);
  for var H: HWND in TGuiWin.Find(FMain, 'TMemo') do
  begin
    var S: string:= TGuiWin.Txt(H);
    if S.Contains('#') then Exit(S);
  end;
end;

function TGuiEditor.Menu(const pPath: string): Boolean;
begin
  { the planted fault lost_FileSaveAs and the like: this one command never arrives }
  if TGuiWin.Planted('lost_' + TRegEx.Replace(pPath, '\W', '')) then Exit(False);
  Result:= TGuiWin.InvokeMenu(FMain, pPath);
end;

function TGuiEditor.PickTyped(const pCaption, pText: string): string;
begin
  var Picker: HWND:= WaitCaption(pCaption, STEP_SEC);
  if Picker = 0 then Exit(Format('no picker "%s" (windows: %s)', [pCaption, Forms]));
  TGuiWin.SetText(TGuiWin.First(TGuiWin.ByTop(TGuiWin.Find(Picker, 'TEdit'))), pText);
  TGuiWin.Click(TGuiWin.Button(Picker, 'OK'));
  Result:= if WaitGone(Picker, STEP_SEC) then '' else 'the picker stayed open';
end;

function TGuiEditor.Answer(const pButton: string; pSec: Double): string;
begin
  var Box: HWND:= WaitCls(CLS_MESSAGE, pSec);
  if Box = 0 then Exit(Format('no message box (windows: %s)', [Forms]));
  var B: HWND:= TGuiWin.Button(Box, pButton);
  if B = 0 then Exit(Format('no "%s" in the message box: %s', [pButton, TGuiWin.Buttons(Box)]));
  TGuiWin.Click(B);
  Result:= if WaitGone(Box, STEP_SEC) then '' else 'the message box stayed open';
end;

function TGuiEditor.BoxText(pBox: HWND): string;
const
  EMPTY = 'guiconv-nothing-copied';
begin
  Result:= '';
  for var I: Integer:= 1 to COPY_TRIES do
  begin
    TGuiClip.SetText(EMPTY);
    TGuiWin.CtrlKey(pBox, 'C');
    var S: string:= TGuiClip.Text;
    if S <> EMPTY then
    begin
      { rule, caption, rule, message, rule, buttons }
      var Parts: TArray<string>:= TRegEx.Split(S, '^-+\s*$', [roMultiLine]);
      Exit(TRegEx.Replace(Trim(if Length(Parts) > 2 then Parts[2] else S), '\s*\r?\n\s*', ' '));
    end;
  end;
end;

function TGuiEditor.DialogEdit(pDialog: HWND): HWND;
begin
  Result:= 0;
  for var H: HWND in TGuiWin.Find(pDialog, 'Edit') do
  begin
    if Result = 0 then Result:= H;
    if GetDlgCtrlID(GetParent(GetParent(H))) = FILE_NAME_BOX then Exit(H);
  end;
end;

function TGuiEditor.FileDialog(const pButton, pPath: string): string;
begin
  var Dialog: HWND:= WaitCls(CLS_DIALOG, STEP_SEC);
  if Dialog = 0 then Exit(Format('no file dialog (windows: %s)', [Forms]));
  { the dialog fills its own name box once while it opens }
  Wait(STEP_SEC,
    function: Boolean
    begin
      Result:= (DialogEdit(Dialog) <> 0) and (TGuiWin.Button(Dialog, pButton) <> 0);
    end);
  Sleep(TAB_MS * 2);
  TGuiWin.SetText(DialogEdit(Dialog), pPath);
  TGuiWin.Click(TGuiWin.Button(Dialog, pButton));
  Result:= if WaitGone(Dialog, STEP_SEC) then '' else Format('the file dialog stayed open (name: %s; windows: %s)', [TGuiWin.Txt(DialogEdit(Dialog)), Forms]);
end;

function TGuiEditor.SaveTo(const pPath: string): string;
begin
  Result:= FileDialog('Save', pPath);
end;

function TGuiEditor.OpenFrom(const pPath: string): string;
begin
  Result:= FileDialog('Open', pPath);
end;

function TGuiEditor.ClassBoxes: TWnds;
begin
  Result:= nil;
  var Pick: HWND:= TGuiWin.First(TGuiWin.Find(FMain, 'TButton', 'Pick...'));
  if Pick = 0 then Exit;
  var Top: Integer:= TGuiWin.Rect(Pick).Top;
  for var H: HWND in TGuiWin.ByLeft(TGuiWin.Find(FMain, 'TComboBox')) do
    if InRange(TGuiWin.Rect(H).Top, Top + ROW2_TOP + 1, Top + ROW2_BOTTOM - 1) then Result:= Result + [H];
end;

function TGuiEditor.ClassList: HWND;
begin
  { the Work list tab has a check list too: its status filter }
  for var H: HWND in TGuiWin.FindShown(FMain, 'TCheckListBox') do
    if not MatchText('unmapped', TGuiWin.ListTexts(H)) then Exit(H);
  Result:= 0;
end;

function TGuiEditor.OpenClass(const pClass: string): string;
begin
  ShowTab('Classes');
  var List: HWND:= ClassList;
  if List = 0 then Exit('no list of classes');
  var Rows: TArray<string>:= TGuiWin.ListTexts(List);
  var Word: TRegEx:= TRegEx.Create('\b' + pClass + '\b', [roIgnoreCase]);
  for var I: Integer:= 0 to High(Rows) do
    if Word.IsMatch(Rows[I]) then
    begin
      TGuiWin.DoubleClickLine(List, I);
      Exit('');
    end;
  Result:= Format('no row %s: %s', [pClass, string.Join(' | ', Rows)]);
end;

function TGuiEditor.UnitList(const pKind: string): HWND;
begin
  ShowTab('Unit Rules');
  for var H: HWND in TGuiWin.Find(FMain, 'TListView') do
    if MatchText(pKind, TGuiWin.Column(H, 0)) then Exit(H);
  Result:= 0;
end;

function TGuiEditor.Ended(pSec: Double): Boolean;
begin
  Result:= WaitForSingleObject(FProcess, Round(pSec * MS_PER_SEC)) = WAIT_OBJECT_0;
end;

{ TGuiFixture }

function TGuiFixture.NeedsClipboard: Boolean;
begin
  Result:= False;
end;

function TGuiFixture.NeedsModal: Boolean;
begin
  Result:= False;
end;

procedure TGuiFixture.TakeOver;
const
  MARK = 'Check.';
begin
  try
    for var Item: TDLBTestCase in TDLOwnStation.OnHiddenDesktop(QualifiedClassName) do
    begin
      { V311RuleChainsCheck.double.refused (09) }
      var Name: string:= Item.Name.Substring(Item.Name.IndexOf(MARK) + MARK.Length);
      Name:= Name.Substring(0, Name.IndexOf(' ('));
      Check(Name, Item.Verdict <> tvFail, if Item.Verdict = tvSkip then Item.Text else 'on a hidden desktop: ' + Item.Text);
    end;
  except
    { every check that is missing then reports this text }
    on E: Exception do FCrash:= Format('It ended with %s: %s', [E.ClassName, E.Message]);
  end;
end;

function TGuiFixture.Check(const pName: string; pOk: Boolean; const pDetail: string): Boolean;
begin
  FOks.AddOrSetValue(pName, pOk);
  FDetails.AddOrSetValue(pName, pDetail);
  Result:= pOk;
end;

procedure TGuiFixture.Verdict(const pName: string);
var
  Detail: string;
  Ok: Boolean;
begin
  if FSkip <> '' then Assert.Pass(FSkip);
  if not FOks.TryGetValue(pName, Ok) then
    Assert.Fail(pName + ': the run did not get there. ' + FCrash);
  FDetails.TryGetValue(pName, Detail);
  if Ok and Detail.StartsWith(SKIPPED) then Assert.Pass(Detail);
  Assert.IsTrue(Ok, pName + ': ' + Detail);
end;

class function TGuiFixture.Planted(const pName: string): Boolean;
begin
  Result:= TGuiWin.Planted(pName);
end;

function TGuiFixture.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

function TGuiFixture.Put(const pName, pText: string): string;
begin
  Result:= P(pName);
  TDirectory.CreateDirectory(TPath.GetDirectoryName(Result));
  TDLWorkDir.WriteAsciiCrlf(Result, pText);
end;

class function TGuiFixture.Load(const pPath: string): string;
begin
  Result:= if TFile.Exists(pPath) then TDLWorkDir.ReadShared(pPath) else '';
end;

class function TGuiFixture.Match(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roMultiLine, roIgnoreCase]);
end;

class function TGuiFixture.Matches(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern, [roMultiLine, roIgnoreCase]).Count;
end;

class function TGuiFixture.Flat(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, ' / ').Replace(#10, ' / ');
end;

procedure TGuiFixture.RunDriver;
begin
  TGuiWin.Fixture:= ClassName.Replace('TV311Gui', '').Replace('Test', '');
  FOks:= TDictionary<string, Boolean>.Create;
  FDetails:= TDictionary<string, string>.Create;
  if TDLGuiStop.ShortOfAtoms(FSkip) then Exit;
  if NeedsClipboard and TDLGuiStop.Interactive then
  begin
    FSkip:= 'SKIP: it writes to the clipboard, and here that is the clipboard of the user; run it with --own-station';
    Exit;
  end;
  TGuiEditor.PlantedUntil:= if TGuiWin.AnyPlanted and not (NeedsModal and not TDLGuiStop.Interactive) then GetTickCount64 + PLANTED_RUN_MS else 0;
  if NeedsModal and not TDLGuiStop.Interactive then
  begin
    TakeOver;
    Exit;
  end;
  FWork:= TDLWorkDir.New('guidrive');
  try
    TDLGuiApp.OnPrivateDesktop(
      procedure
      begin
        TGuiStage.Slow('none', 0);
        Drive;
      end);
  except
    { what was recorded before stays; a check that was not reached reports this text }
    on E: Exception do FCrash:= Format('It ended with %s: %s', [E.ClassName, E.Message]);
  end;
end;

procedure TGuiFixture.EndDriver;
begin
  FOks.Free;
  FDetails.Free;
  if FWork <> '' then TDLWorkDir.Drop(FWork);
end;

end.