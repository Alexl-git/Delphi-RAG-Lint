unit DLT.FbTurn;

/// <summary>Tests with an embedded Firebird take turns: one tester process of the PC at a time, whatever work tree it comes from.</summary>
/// <remarks>Embedded Firebird names its shared memory once per PC (C:\ProgramData\firebird). Measured 2026-12-30: several test
/// programs side by side answer "Timeout when waiting callback from other process" or hang, and a lock folder of its own
/// (FIREBIRD_LOCK) fails with "Wrong file for memory mapping". So the turn is a named mutex of the machine. TDLFbScratch takes it
/// before it makes a copy of Firebird, and TDLCompanions.EnterChild before each start of a program that FIREBIRD gives one; TDLRunLogger gives it back when the fixture ends. A process that dies gives it back by
/// itself. The mutex is owned by a thread of its own, so a test on another thread ([MaxTime]) may take or release it.
/// Environment: DLT_FB_TURN_LIMIT_S (longest wait, default 1800), DLT_FB_TURN_NAME (another mutex, for the self test),
/// DLT_FB_TURN_LOG (file that gets one line per turn: what the turns cost), DLT_FB_TURN_HELD (set by the holder, so that a
/// tester started by it does not wait for its own parent).</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>Raised when the turn did not come within the limit; the message names the holder.</summary>
  EDLFbTurn = class(Exception);

  /// <summary>The turn of this process.</summary>
  TDLFbTurn = class
  public
    const
      SWITCH = '--dltester-fbturn';
      ENV_NAME = 'DLT_FB_TURN_NAME';
      ENV_LIMIT = 'DLT_FB_TURN_LIMIT_S';
      ENV_HELD = 'DLT_FB_TURN_HELD';
      ENV_LOG = 'DLT_FB_TURN_LOG';
    /// <summary>Waits for the turn; does nothing when this process, or the tester that started it, holds it already.</summary>
    /// <exception cref="EDLFbTurn">The limit passed while another process held it.</exception>
    /// <exception cref="EOSError">The mutex could not be created.</exception>
    class procedure Take;
    /// <summary>Gives the turn back; does nothing when this process does not hold it.</summary>
    /// <param name="pWho">Name for the cost log.</param>
    class procedure Release(const pWho: string = '');
    /// <summary>True while this process itself holds the turn.</summary>
    class function Held: Boolean;
    /// <summary>May this process use Firebird now: it holds the turn, or the tester that started it does.</summary>
    class function IsMine: Boolean;
    /// <summary>Did a program fail because another Firebird program of the PC stood still?</summary>
    /// <param name="pOutput">What the program wrote.</param>
    /// <returns>True for exactly the message "Timeout when waiting callback from other process".</returns>
    /// <remarks>Measured 2026-12-31: creating a database fails with it after 15.7 s while a second program with an embedded Firebird stands
    /// still, and works again when that one goes on.</remarks>
    class function StoodStill(const pOutput: string): Boolean;
    /// <summary>Which programs of the PC have one of these DLLs loaded: the ones that can stand still in a Firebird of their own.</summary>
    /// <param name="pDlls">File names without folder.</param>
    /// <returns>'pid 12 C:\x\a.exe; pid 13 C:\x\b.exe', '' when there is none. This process and programs of other users are left out.</returns>
    class function ProgramsWith(const pDlls: array of string): string;
    /// <summary>Child mode for the self test: takes the turn, writes the ready file, keeps it until killed (2 minutes at most).</summary>
    /// <param name="pExitCode">0.</param>
    /// <returns>True when this process was started for that; the caller must exit.</returns>
    class function HandleCommandLine(out pExitCode: Integer): Boolean;
  end;

implementation

uses
  Winapi.TlHelp32,
  Winapi.Windows,
  System.StrUtils,
  System.Classes,
  System.SyncObjs,
  System.Diagnostics,
  System.IOUtils,
  DLT.Temp;

const
  MUTEX_NAME = 'Global\dltester-firebird';
  DEFAULT_LIMIT_S = 1800;
  SAY_EVERY_MS = 60_000;
  MS_PER_SEC = 1000;
  CHILD_HOLD_MS = 120_000;

type
  { Owns the mutex: Windows gives it back only from the thread that got it, or when that thread dies. }
  TTurnThread = class(TThread)
  private
    FMutex: THandle;
    FLimitMs: Cardinal;
    FAnswered: TEvent;
    FGiveBack: TEvent;
    FGot: Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(const pName: string; pLimitMs: Cardinal);
    destructor Destroy; override;
  end;

var
  GTurn: TTurnThread;
  GWaitedMs: Int64;
  GSince: TStopwatch;

constructor TTurnThread.Create(const pName: string; pLimitMs: Cardinal);
begin
  FLimitMs:= pLimitMs;
  FAnswered:= TEvent.Create(nil, True, False, '');
  FGiveBack:= TEvent.Create(nil, True, False, '');
  FMutex:= CreateMutex(nil, False, PChar(pName));
  if FMutex = 0 then
    RaiseLastOSError;
  inherited Create(False);
end;

destructor TTurnThread.Destroy;
begin
  if Assigned(FGiveBack) then
    FGiveBack.SetEvent;
  inherited;
  if FMutex <> 0 then
    CloseHandle(FMutex);
  FAnswered.Free;
  FGiveBack.Free;
end;

procedure TTurnThread.Execute;  // dl:ok exception-escapes-thread@9786 -- waits, sets an event and releases; none of them raises (TESTFB315)
begin
  { abandoned = the holder died: the turn is ours }
  var R: DWORD:= WaitForSingleObject(FMutex, FLimitMs);
  FGot:= (R = WAIT_OBJECT_0) or (R = WAIT_ABANDONED);
  FAnswered.SetEvent;
  if not FGot then
    Exit;
  FGiveBack.WaitFor(INFINITE);
  ReleaseMutex(FMutex);
end;

function TurnName: string;
begin
  Result:= GetEnvironmentVariable(TDLFbTurn.ENV_NAME);
  if Result = '' then
    Result:= MUTEX_NAME;
end;

{ Who holds it, for the message: written by the holder, one file per mutex name. }
function HolderFile(const pName: string): string;
begin
  Result:= TPath.Combine(GetEnvironmentVariable('PUBLIC'), 'dltester-turn-' + pName.Replace('\', '-') + '.txt');
end;

function HolderText(const pName: string): string;
begin
  Result:= 'not known';
  try
    if TFile.Exists(HolderFile(pName)) then
      Result:= TFile.ReadAllText(HolderFile(pName));
  except
    on EInOutError do Result:= 'not known';  { being written this moment }
  end;
end;

class procedure TDLFbTurn.Take;
begin
  var Name: string:= TurnName;
  if Assigned(GTurn) or IsMine then
    Exit;
  var LimitS: Integer:= StrToIntDef(GetEnvironmentVariable(ENV_LIMIT), DEFAULT_LIMIT_S);
  var Watch: TStopwatch:= TStopwatch.StartNew;
  var Turn: TTurnThread:= TTurnThread.Create(Name, Cardinal(LimitS) * MS_PER_SEC);
  try
    while Turn.FAnswered.WaitFor(SAY_EVERY_MS) = wrTimeout do
      TDLTemp.Say(Format('waiting %d s for the Firebird turn; held by %s', [Watch.ElapsedMilliseconds div MS_PER_SEC, HolderText(Name)]));
    if not Turn.FGot then
      raise EDLFbTurn.CreateFmt('no Firebird turn within %d s (%s); held by %s. Tests with an embedded Firebird run one process at a time: ' +
        'end the holder if it hangs, or raise %s.', [LimitS, Name, HolderText(Name), ENV_LIMIT]);
  except
    Turn.Free;
    raise;
  end;
  GTurn:= Turn;
  GWaitedMs:= Watch.ElapsedMilliseconds;
  GSince:= TStopwatch.StartNew;
  SetEnvironmentVariable(ENV_HELD, PChar(Name));
  try
    TFile.WriteAllText(HolderFile(Name), Format('pid %d, %s', [GetCurrentProcessId, ParamStr(0)]));
  except
    on EInOutError do ;  { the message then says "not known" }  // dl:ok empty-on-handler@59cd -- REVIEWED 2026-12-30 TESTFB315: the holder file only names the holder in a time-out message
  end;
end;

class procedure TDLFbTurn.Release(const pWho: string);
begin
  if not Assigned(GTurn) then
    Exit;
  var Log: string:= GetEnvironmentVariable(ENV_LOG);
  if Log <> '' then
    TFile.AppendAllText(Log, Format('%d'#9'%s'#9'%d'#9'%d'#13#10, [GetCurrentProcessId, pWho, GWaitedMs, GSince.ElapsedMilliseconds]));
  SetEnvironmentVariable(ENV_HELD, nil);
  FreeAndNil(GTurn);
end;

class function TDLFbTurn.Held: Boolean;
begin
  Result:= Assigned(GTurn);
end;

class function TDLFbTurn.IsMine: Boolean;
begin
  Result:= SameText(GetEnvironmentVariable(ENV_HELD), TurnName);
end;

class function TDLFbTurn.StoodStill(const pOutput: string): Boolean;
begin
  Result:= pOutput.Contains('Timeout when waiting callback from other process');
end;

{ The full name of a program that has one of the DLLs loaded, '' when it has none or may not be read. }
function ProgramWith(pPid: DWORD; const pDlls: array of string): string;
const
  MODULES_32 = $10;  { TH32CS_SNAPMODULE32, not in Winapi.TlHelp32: the DLLs of a 32-bit program too }
begin
  Result:= '';
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPMODULE or MODULES_32, pPid);
  if Snap = INVALID_HANDLE_VALUE then
    Exit;
  try
    var M: TModuleEntry32:= Default(TModuleEntry32);
    M.dwSize:= SizeOf(M);
    if not Module32First(Snap, M) then
      Exit;
    var Exe: string:= M.szExePath;  { the first module is the program }
    repeat
      if MatchText(M.szModule, pDlls) then
        Exit(Exe);
    until not Module32Next(Snap, M);
  finally
    CloseHandle(Snap);
  end;
end;

class function TDLFbTurn.ProgramsWith(const pDlls: array of string): string;
begin
  Result:= '';
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then
    Exit;
  try
    var Found: TArray<string>:= [];
    var P: TProcessEntry32:= Default(TProcessEntry32);
    P.dwSize:= SizeOf(P);
    if not Process32First(Snap, P) then
      Exit;
    repeat
      if (P.th32ProcessID = 0) or (P.th32ProcessID = GetCurrentProcessId) then
        Continue;
      var Exe: string:= ProgramWith(P.th32ProcessID, pDlls);
      if Exe <> '' then
        Found:= Found + [Format('pid %d %s', [P.th32ProcessID, Exe])];
    until not Process32Next(Snap, P);
    Result:= string.Join('; ', Found);
  finally
    CloseHandle(Snap);
  end;
end;

class function TDLFbTurn.HandleCommandLine(out pExitCode: Integer): Boolean;
begin
  pExitCode:= 0;
  Result:= (ParamCount >= 2) and SameText(ParamStr(1), SWITCH);
  if not Result then
    Exit;
  Take;
  TFile.WriteAllText(ParamStr(2), 'held');
  Sleep(CHILD_HOLD_MS);
  Release;
end;

initialization

finalization
  FreeAndNil(GTurn);

end.
