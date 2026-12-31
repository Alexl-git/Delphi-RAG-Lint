unit DLT.GuiWatch;

/// <summary>Sees that a window test stands still, and keeps a picture and the texts of its windows before it is ended.</summary>
/// <remarks>A dialog nobody answers used no processor and held a test for its whole limit, 15 minutes and more, and nothing was left to look at.
/// "Still" is measured, not guessed: the programs of the test are the same ones and used nearly no processor time for the whole limit. A slow test on a
/// full machine always gets some, so it is not taken for a stuck one.</remarks>

interface

uses
  System.SysUtils,
  Winapi.Windows;

const
  /// <summary>Environment variable with the limit in seconds, for a test of the watch itself.</summary>
  STUCK_SEC_ENV = 'DLTESTER_STUCK_SEC';

type
  /// <summary>A window test stood still and was ended; the message has the window texts and the folder with the pictures.</summary>
  EDLGuiStuck = class(Exception);

  /// <summary>Measures for how long some programs, with all they started, have done nothing.</summary>
  TDLStillness = record
  strict private
    FCpuMs: Int64;
    FPids: string;
    FSince: UInt64;
    FLooked: UInt64;
  public
    /// <summary>Starts to measure now.</summary>
    /// <returns>A record that has seen no still time.</returns>
    class function Start: TDLStillness; static;
    /// <summary>Looks at the programs, at most once in five seconds.</summary>
    /// <param name="pRoots">Process ids; what they started counts too.</param>
    /// <returns>Milliseconds since the last sign of work: a program that came or went, or more than half a percent of one processor.</returns>
    /// <remarks>When its own process is among them, the processor time of the calling thread and of the beep watch is left out: they are no work of the test.</remarks>
    function StillMs(const pRoots: TArray<DWORD>): UInt64;
  end;

  /// <summary>The limit and the evidence.</summary>
  TDLGuiWatch = class
  public
    /// <summary>How long a window test may stand still.</summary>
    /// <returns>Milliseconds: DLTESTER_STUCK_SEC, else 180 seconds.</returns>
    class function LimitMs: UInt64; static;
    /// <summary>The folder of all kept cases, beside the ones of ended engines (DLT.CrashKeep).</summary>
    /// <returns>Full path.</returns>
    class function Folder: string; static;
    /// <summary>A process and everything it started, at this moment.</summary>
    /// <param name="pRoot">Process id.</param>
    /// <returns>Their ids, the root first.</returns>
    class function Tree(pRoot: DWORD): TArray<DWORD>; static;
    /// <summary>Writes windows.txt and one picture per shown window into a new folder.</summary>
    /// <param name="pRoot">The windows of this process and of all it started are taken.</param>
    /// <param name="pDesktop">Their desktop; 0 = that of the calling thread.</param>
    /// <param name="pWhy">First line of windows.txt.</param>
    /// <returns>Folder and window texts for the failure message.</returns>
    /// <remarks>Never raises and never waits for a window that does not answer: that one has its text and no picture. The newest 20 cases stay.</remarks>
    class function Keep(pRoot: DWORD; pDesktop: HDESK; const pWhy: string): string; static;
    /// <summary>Ends what stands on the desktop of a stuck test: another program with a shown window is ended, a dialog of this process is told to close.</summary>
    /// <param name="pDesktop">The private desktop of the test; everything on it belongs to the test.</param>
    class procedure Clear(pDesktop: HDESK); static;
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  System.StrUtils,
  Vcl.Graphics,
  Vcl.Imaging.pngimage,
  Winapi.Messages,
  Winapi.TlHelp32,
  DLT.Beeps,
  DLT.CrashKeep,
  DLT.GuiStop,
  DLT.WorkDir;

const
  DEFAULT_SEC = 180;
  MS_PER_SEC = 1_000;
  LOOK_MS = 5_000;
  FREE_MS = 200;             // what a look at a sleeping program costs it, whatever the time
  WORK_SHARE = 200;          // one part in 200 = half a percent of one processor
  FILETIME_PER_MS = 10_000;
  HIGH_BITS = 32;
  CASE_MARK = 'stuck-';      // only folders of this name are deleted
  MAX_CASES = 20;
  ANSWER_MS = 1_000;
  EVIDENCE_MS = 60_000;
  RESTORE_MS = 500;
  TEXT_CHARS = 2_000;
  MESSAGE_CHARS = 1_500;     // of the window texts in the failure message; windows.txt has all
  PRINT_FULL = 2;            // PW_RENDERFULLCONTENT

  PROCESS_QUERY_LIMITED = $1000; // PROCESS_QUERY_LIMITED_INFORMATION

function PrintWindow(pWnd: HWND; pDC: HDC; pFlags: UINT): BOOL; stdcall; external user32;
function InternalGetWindowText(pWnd: HWND; pText: PChar; pMax: Integer): Integer; stdcall; external user32 name 'InternalGetWindowText';

type
  { What one thread on the desktop of the test collects. Reference counted: the thread may outlive the caller when a window blocks it. }
  IEvidence = interface
    ['{8498FE9A-1A2B-4529-A3B2-CD788720C998}']
    procedure Take;
    function Text: string;
  end;

  TEvidence = class(TInterfacedObject, IEvidence)
  strict private
    FDir: string;
    FLines: string;
    FPictures: Integer;
    FPids: TArray<DWORD>;
    procedure Add(const pLine: string);
    procedure Describe(pWnd: HWND; pDepth: Integer; pAnswers: Boolean);
    function Picture(pWnd: HWND): string;
  public
    constructor Create(const pDir: string; const pPids: TArray<DWORD>);
    procedure Take;
    procedure Top(pWnd: HWND);
    function Text: string;
  end;

function CpuMsOf(pProcess: THandle): Int64;
var
  Created, Exited, Kernel, User: TFileTime;
begin
  Result:= 0;
  if GetProcessTimes(pProcess, Created, Exited, Kernel, User) then
    Result:= ((Int64(Kernel.dwHighDateTime) + User.dwHighDateTime) shl HIGH_BITS + Kernel.dwLowDateTime + User.dwLowDateTime) div FILETIME_PER_MS;
end;

function CpuMsOfThisThread: Int64;
var
  Created, Exited, Kernel, User: TFileTime;
begin
  Result:= 0;
  if GetThreadTimes(GetCurrentThread, Created, Exited, Kernel, User) then
    Result:= ((Int64(Kernel.dwHighDateTime) + User.dwHighDateTime) shl HIGH_BITS + Kernel.dwLowDateTime + User.dwLowDateTime) div FILETIME_PER_MS;
end;

{ TDLStillness }

class function TDLStillness.Start: TDLStillness;
begin
  Result:= Default(TDLStillness);
  Result.FSince:= GetTickCount64;
end;

function TDLStillness.StillMs(const pRoots: TArray<DWORD>): UInt64;
begin
  var Now_: UInt64:= GetTickCount64;
  if (FLooked <> 0) and (Now_ - FLooked < LOOK_MS) then Exit(FLooked - FSince);
  var Found: TArray<string>:= [];
  var Cpu: Int64:= 0;
  for var Root: DWORD in pRoots do
    for var Pid: DWORD in TDLGuiWatch.Tree(Root) do
    begin
      Found:= Found + [UIntToStr(Pid)];
      var Process: THandle:= OpenProcess(PROCESS_QUERY_LIMITED, False, Pid);
      if Process = 0 then Continue;
      Inc(Cpu, CpuMsOf(Process));
      CloseHandle(Process);
      if Pid = GetCurrentProcessId then Dec(Cpu, CpuMsOfThisThread + TDLBeeps.WatchCpuMs);
    end;
  var Pids: string:= string.Join(' ', Found);
  if (FLooked = 0) or (Pids <> FPids) or (Cpu - FCpuMs > FREE_MS + Int64(Now_ - FSince) div WORK_SHARE) then
  begin
    FPids:= Pids;
    FCpuMs:= Cpu;
    FSince:= Now_;
  end;
  FLooked:= Now_;
  Result:= Now_ - FSince;
end;

{ TEvidence }

constructor TEvidence.Create(const pDir: string; const pPids: TArray<DWORD>);
begin
  inherited Create;
  FDir:= pDir;
  FPids:= pPids;
end;

procedure TEvidence.Add(const pLine: string);
begin
  FLines:= FLines + pLine + sLineBreak;
end;

function TEvidence.Text: string;
begin
  Result:= FLines;
end;

function ClassOf(pWnd: HWND): string;
var
  Buffer: array[0..MAX_PATH] of Char;
begin
  SetString(Result, Buffer, GetClassName(pWnd, Buffer, Length(Buffer)));
end;

{ The text of a window. One that does not answer is not asked: Windows then knows only the caption it keeps itself. }
function TextOf(pWnd: HWND; pAnswers: Boolean): string;
var
  Got: DWORD_PTR;
begin
  SetLength(Result, TEXT_CHARS);
  Got:= 0;
  if not pAnswers then
    Got:= InternalGetWindowText(pWnd, PChar(Result), TEXT_CHARS)
  else if SendMessageTimeout(pWnd, WM_GETTEXT, TEXT_CHARS, LPARAM(PChar(Result)), SMTO_ABORTIFHUNG, ANSWER_MS, @Got) = 0 then
    Got:= 0;
  SetLength(Result, Got);
  Result:= Result.Replace(#13, ' ').Replace(#10, ' ').Trim;
end;

procedure TEvidence.Describe(pWnd: HWND; pDepth: Integer; pAnswers: Boolean);
begin
  var Shown: Boolean:= TDLGuiStop.Shown(pWnd);
  var Caption: string:= TextOf(pWnd, pAnswers);
  if Shown or (pDepth = 0) then
    Add(StringOfChar(' ', 2 * pDepth) + ClassOf(pWnd) + ' "' + Caption + '"' + (if Shown then '' else ' (hidden)') + (if IsWindowEnabled(pWnd) then '' else ' (disabled)'));
  if not Shown then Exit;
  var Child: HWND:= FindWindowEx(pWnd, 0, nil, nil);
  while Child <> 0 do
  begin
    Describe(Child, pDepth + 1, pAnswers);
    Child:= FindWindowEx(pWnd, Child, nil, nil);
  end;
end;

function TEvidence.Picture(pWnd: HWND): string;
var
  R: TRect;
begin
  if IsIconic(pWnd) then
  begin
    ShowWindowAsync(pWnd, SW_SHOWNOACTIVATE); // the tests start programs minimized
    Winapi.Windows.Sleep(RESTORE_MS);
  end;
  if not GetWindowRect(pWnd, R) or (R.Width <= 0) or (R.Height <= 0) then Exit('no picture: it has no size');
  var Bitmap: Vcl.Graphics.TBitmap:= Vcl.Graphics.TBitmap.Create;
  try
    Bitmap.PixelFormat:= pf24bit;
    Bitmap.SetSize(R.Width, R.Height);
    Bitmap.Canvas.Lock;
    try
      if not PrintWindow(pWnd, Bitmap.Canvas.Handle, PRINT_FULL) then Exit('no picture: ' + SysErrorMessage(GetLastError));
    finally
      Bitmap.Canvas.Unlock;
    end;
    var Png: TPngImage:= TPngImage.Create;
    try
      Png.Assign(Bitmap);
      Inc(FPictures);
      Result:= Format('window-%d.png', [FPictures]);
      Png.SaveToFile(TPath.Combine(FDir, Result));
    finally
      Png.Free;
    end;
  finally
    Bitmap.Free;
  end;
end;

{ Windows of the input methods, which Windows puts beside every window: not of the test. }
function OfWindows(pWnd: HWND): Boolean;
begin
  var Name: string:= ClassOf(pWnd);
  Result:= MatchText(Name, ['IME', 'MSCTFIME UI']) or StartsText('UAC', Name);
end;

procedure TEvidence.Top(pWnd: HWND);
var
  Answer: DWORD_PTR;
  Pid: DWORD;
begin
  GetWindowThreadProcessId(pWnd, Pid);
  var Known: Boolean:= False;
  for var P: DWORD in FPids do Known:= Known or (P = Pid);
  if not Known or OfWindows(pWnd) then Exit;
  if not TDLGuiStop.Shown(pWnd) then Exit;
  var Answers: Boolean:= SendMessageTimeout(pWnd, WM_NULL, 0, 0, SMTO_ABORTIFHUNG, ANSWER_MS, @Answer) <> 0;
  Describe(pWnd, 0, Answers);
  Add(Format('  process %d; %s', [Pid, if Answers then Picture(pWnd) else 'it does not answer, so there is no picture']));
end;

function TopWindow(pWnd: HWND; pEvidence: LPARAM): BOOL; stdcall;
begin
  TEvidence(pEvidence).Top(pWnd);
  Result:= True;
end;

procedure TEvidence.Take;
begin
  EnumWindows(@TopWindow, LPARAM(Self));
  if FLines = '' then Add('no window is shown');
end;

{ TDLGuiWatch }

class function TDLGuiWatch.LimitMs: UInt64;
begin
  Result:= UInt64(StrToIntDef(GetEnvironmentVariable(STUCK_SEC_ENV), DEFAULT_SEC)) * MS_PER_SEC;
end;

class function TDLGuiWatch.Folder: string;
begin
  Result:= TPath.Combine(TPath.GetDirectoryName(TDLCrashKeep.Folder), 'stuck');
end;

class function TDLGuiWatch.Tree(pRoot: DWORD): TArray<DWORD>;
var
  Entry: TProcessEntry32;
begin
  Result:= [pRoot];
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then Exit;
  try
    var Pairs: TArray<TProcessEntry32>:= [];
    Entry.dwSize:= SizeOf(Entry);
    if Process32First(Snap, Entry) then
      repeat
        Pairs:= Pairs + [Entry];
      until not Process32Next(Snap, Entry);
    var At: Integer:= 0;
    while At < Length(Result) do
    begin
      for var P: TProcessEntry32 in Pairs do
        if (P.th32ParentProcessID = Result[At]) and (P.th32ProcessID <> pRoot) and (P.th32ProcessID <> 0) then
        begin
          var Known: Boolean:= False;
          for var Have: DWORD in Result do Known:= Known or (Have = P.th32ProcessID);
          if not Known then Result:= Result + [P.th32ProcessID];
        end;
      Inc(At);
    end;
  finally
    CloseHandle(Snap);
  end;
end;

procedure MakeRoom(const pStore: string);
begin
  var Cases: TArray<string>:= TDirectory.GetDirectories(pStore, CASE_MARK + '*'); // the name begins with the time
  TArray.Sort<string>(Cases);
  for var I: Integer:= 0 to Length(Cases) - MAX_CASES do TDirectory.Delete(Cases[I], True);
end;

function ClearOne(pWnd: HWND; pUnused: LPARAM): BOOL; stdcall;
var
  Pid: DWORD;
begin
  Result:= True;
  { TDLGuiStop.Shown asks for the desktop of this thread, and the window is on another one; it is a top window, so its own style says it }
  if OfWindows(pWnd) or ((GetWindowLongPtr(pWnd, GWL_STYLE) and WS_VISIBLE) = 0) then Exit;
  GetWindowThreadProcessId(pWnd, Pid);
  if Pid = GetCurrentProcessId then
  begin
    if IsWindowEnabled(pWnd) then PostMessage(pWnd, WM_CLOSE, 0, 0); { a disabled one waits for its dialog; that one is closed first }
    Exit;
  end;
  var Process: THandle:= OpenProcess(PROCESS_TERMINATE, False, Pid);
  if Process = 0 then Exit;
  TerminateProcess(Process, 1);
  CloseHandle(Process);
end;

class procedure TDLGuiWatch.Clear(pDesktop: HDESK);
begin
  EnumDesktopWindows(pDesktop, @ClearOne, 0);
end;

class function TDLGuiWatch.Keep(pRoot: DWORD; pDesktop: HDESK; const pWhy: string): string;
begin
  try
    TDirectory.CreateDirectory(Folder);
    MakeRoom(Folder);
    var Dir: string:= TPath.Combine(Folder, CASE_MARK + FormatDateTime('yyyymmdd-hhnnss-zzz', Now) + '-' + UIntToStr(pRoot) + '-' + TDLWorkDir.UniqueTag);
    TDirectory.CreateDirectory(Dir);
    var Desk: HDESK:= if pDesktop = 0 then GetThreadDesktop(GetCurrentThreadId) else pDesktop;
    var Evidence: IEvidence:= TEvidence.Create(Dir, Tree(pRoot));
    { a thread of its own: only one without windows can go to another desktop, and a window that blocks it blocks nobody else }
    var Worker: TThread:= TThread.CreateAnonymousThread(
      procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-31 FLAKY316: TThread keeps it in FatalException, and it is written below
      begin
        if not SetThreadDesktop(Desk) then RaiseLastOSError;
        Evidence.Take;
      end);
    Worker.FreeOnTerminate:= False;
    Worker.Start;
    var Lines: string:= 'the windows could not be read in time';
    if WaitForSingleObject(Worker.Handle, EVIDENCE_MS) = WAIT_OBJECT_0 then
    begin
      Lines:= Evidence.Text;
      if Worker.FatalException is Exception then Lines:= Lines + 'cut off: ' + Exception(Worker.FatalException).Message;
      Worker.Free;
    end;
    TFile.WriteAllText(TPath.Combine(Dir, 'windows.txt'), pWhy + sLineBreak + 'test: ' + TDLCrashKeep.CurrentTest + sLineBreak + sLineBreak + Lines, TEncoding.UTF8);
    Result:= Format('pictures and texts: %s; windows: %s', [Dir, Lines.Substring(0, MESSAGE_CHARS).Replace(sLineBreak, ' | ')]);
  except
    on E: Exception do Result:= 'nothing could be kept: ' + E.ClassName + ' ' + E.Message;
  end;
end;

end.
