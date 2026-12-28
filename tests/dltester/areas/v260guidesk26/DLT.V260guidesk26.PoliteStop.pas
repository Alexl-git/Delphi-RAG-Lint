unit DLT.V260guidesk26.PoliteStop;

/// <summary>The GUI driver ends a program by closing it and kills it only when that fails; a full global atom table skips the GUI tests (INTPS26, 2.6).</summary>
/// <remarks>The programs are compiled here: one small VCL program, and one plain Windows program that ignores WM_CLOSE. Every test about atoms runs
/// in the window station of DLT.OwnStation; the runner gives each shard an atom table of its own (DLT.JobAtoms), which starts nearly empty. The tests that
/// count names start the program without the driver; the totals go to stderr as a note.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Polite end, counted kill and atom check of DLT.GuiStop / TDLGuiApp.</summary>
  [TestFixture]
  [Category('v260guidesk26')]
  TDLTV260PoliteStopTest = class
  strict private
    FDir: string;
    FVclExe: string;
    FDeafExe: string;
    function BuildProgram(const pName, pSource: string): string;
    function StartAndEnd(const pExe: string; out pLeft: Integer; pKill: Boolean = False): Integer;
    function InOwnStation(const pMethod: string): Boolean;
  public
    /// <summary>Compiles both programs.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Five start / end cycles of a VCL program: its atoms are there while it runs (control) and gone afterwards, nothing was killed.</summary>
    [Test] procedure VclProgram_ClosesAndLeavesNoAtom;
    /// <summary>Below a job with an atom table of its own a second one is refused; the program must still be in its job, or its end would not end it.</summary>
    [Test] procedure JobBelowALimitedJob_StillEndsTheProgram;
    /// <summary>A program that ignores WM_CLOSE is killed, and the kill is counted.</summary>
    [Test] procedure DeafProgram_IsKilledAndCounted;
    /// <summary>The driver is freed on another desktop than the program's: it still closes it politely.</summary>
    [Test] procedure EndFromAnotherDesktop_StillCloses;
    /// <summary>The station of its own: not WinSta0, a nearly empty atom table (the one of the shard), and the driver starts its program there and not on WinSta0.</summary>
    [Test] procedure OwnStation_HoldsTheProgramsOfTheDriver;
    /// <summary>Control: a killed VCL program leaves its atoms in the table.</summary>
    [Test] procedure KilledVclProgram_LeavesAtoms;
    /// <summary>A table with fewer free atoms than the limit skips a GUI test, names the remedy and does not run the body.</summary>
    [Test] procedure FullAtomTable_SkipsWithTheRemedy;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  DUnitX.Exceptions,
  DLT.GuiDriver,
  DLT.GuiStop,
  DLT.JobAtoms,
  DLT.OwnStation,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.Temp;

const
  CYCLES = 5;
  VCL_ATOMS = 3; // Delphi<process>, ControlOfs<module><thread>, WndProcPtr<module><thread>
  NEARLY_EMPTY = 200; // of 16,384: a table of its own holds some 25 names of Windows
  GUI_START_MS = 60_000;
  VCL_SOURCE = '''
    program GuiStopVcl;
    uses
      Winapi.Windows, System.Classes, Vcl.Forms;
    type
      TMain = class(TForm)
      protected
        procedure CreateWnd; override;
        procedure DestroyWnd; override;
      public
        constructor Create(AOwner: TComponent); override;
      end;
    var
      Main: TMain;
    function NameOf(H: THandle): string;
    var
      Buffer: array[0..255] of Char;
      Needed: DWORD;
    begin
      GetUserObjectInformation(H, UOI_NAME, @Buffer, SizeOf(Buffer), Needed);
      Result := PChar(@Buffer);
    end;
    constructor TMain.Create(AOwner: TComponent);
    begin
      inherited CreateNew(AOwner);
      Caption := NameOf(GetProcessWindowStation) + '\' + NameOf(GetThreadDesktop(GetCurrentThreadId));
    end;
    procedure TMain.CreateWnd;
    begin
      inherited;
      SetProp(Handle, 'dl:MainForm', 1);
    end;
    procedure TMain.DestroyWnd;
    begin
      RemoveProp(Handle, 'dl:MainForm');
      inherited;
    end;
    begin
      Application.Initialize;
      Application.MainFormOnTaskbar := True;
      Application.CreateForm(TMain, Main);
      Application.Run;
    end.
    ''';
  DEAF_SOURCE = '''
    program GuiStopDeaf;
    uses
      Winapi.Windows, Winapi.Messages;
    function Proc(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM): LRESULT; stdcall;
    begin
      if Msg = WM_CLOSE then Result := 0 else Result := DefWindowProc(Wnd, Msg, W, L);
    end;
    var
      C: TWndClass;
      M: TMsg;
      H: HWND;
    begin
      FillChar(C, SizeOf(C), 0);
      C.lpfnWndProc := @Proc;
      C.hInstance := HInstance;
      C.lpszClassName := 'GuiStopDeaf';
      Winapi.Windows.RegisterClass(C);
      H := CreateWindow('GuiStopDeaf', 'deaf', WS_OVERLAPPEDWINDOW or WS_VISIBLE, 0, 0, 200, 100, 0, 0, HInstance, nil);
      SetProp(H, 'dl:MainForm', 1);
      while GetMessage(M, 0, 0, 0) do DispatchMessage(M);
    end.
    ''';

function TDLTV260PoliteStopTest.BuildProgram(const pName, pSource: string): string;
begin
  TFile.WriteAllText(TPath.Combine(FDir, pName + '.dpr'), pSource, TEncoding.ASCII);
  var Log: TDLProcResult := TT4eDcc.Dcc64(FDir, pName + '.dpr', '-NSSystem;Winapi;Vcl');
  var Built: TArray<string> := TDirectory.GetFiles(FDir, pName + '.exe', TSearchOption.soAllDirectories);
  Assert.IsTrue(Length(Built) = 1, pName + ' did not build: ' + Log.Both);
  Result := Built[0];
end;

procedure TDLTV260PoliteStopTest.SetupFixture;
begin
  FDir := TDLTemp.NewTestDir('V260GuiDesk', 'politestop');
  TDirectory.CreateDirectory(FDir);
  FVclExe := BuildProgram('GuiStopVcl', VCL_SOURCE);
  FDeafExe := BuildProgram('GuiStopDeaf', DEAF_SOURCE);
end;

/// <summary>Moves the calling test to a station of its own.</summary>
/// <param name="pMethod">Its method name.</param>
/// <returns>True inside that station: run the body. False: it ran there already and passed.</returns>
function TDLTV260PoliteStopTest.InOwnStation(const pMethod: string): Boolean;  // dl:ok method-could-be-static@91f7 -- REVIEWED 2026-12-24 SELFLZ26: helper of a DUnitX fixture, kept beside the tests that call it
begin
  Result := not TDLOwnStation.Delegated('DLT.V260guidesk26.PoliteStop.TDLTV260PoliteStopTest.' + pMethod);
end;

type
  { a program started without the driver, so without a job of its own: it registers its names in the table of this tester, where they can be counted }
  TPlainStart = record
    Process: THandle;
    Pid: DWORD;
    Thread: DWORD;
    function Atoms: TArray<string>;
    class function Start(const pExe: string): TPlainStart; static;
  end;

function TPlainStart.Atoms: TArray<string>;
begin
  Result := [];
  var ByThread: string := IntToHex(Thread, SizeOf(DWORD) * 2);
  for var Name: string in TDLGuiStop.AtomNames do
    if (Name = 'Delphi' + IntToHex(Pid, SizeOf(DWORD) * 2)) or (Name.StartsWith('ControlOfs') or Name.StartsWith('WndProcPtr')) and Name.EndsWith(ByThread) then
      Result := Result + [Name];
end;

class function TPlainStart.Start(const pExe: string): TPlainStart;
var
  Startup: TStartupInfo;
  Started: TProcessInformation;
begin
  Startup := Default(TStartupInfo);
  Startup.cb := SizeOf(Startup);
  var Desk: string := TDLGuiStop.ThreadDesktop;
  Startup.lpDesktop := PChar(Desk);
  Win32Check(CreateProcess(PChar(pExe), nil, nil, nil, False, 0, nil, nil, Startup, Started));
  CloseHandle(Started.hThread);
  Result.Process := Started.hProcess;
  Result.Pid := Started.dwProcessId;
  Result.Thread := Started.dwThreadId;
  WaitForInputIdle(Result.Process, GUI_START_MS);
end;

/// <summary>Starts a program without the driver and ends it.</summary>
/// <param name="pExe">The program.</param>
/// <param name="pLeft">How many of its VCL atoms are in the table after its end.</param>
/// <param name="pKill">Kill it, as the driver did before; otherwise close its windows as the driver does.</param>
/// <returns>How many of its VCL atoms were in the table while it ran.</returns>
function TDLTV260PoliteStopTest.StartAndEnd(const pExe: string; out pLeft: Integer; pKill: Boolean): Integer;  // dl:ok boolean-flag-parameter@0000, method-could-be-static@0000, method-order@0000 -- REVIEWED 2026-12-24 SELFLZ26: a fact of the one caller (kill instead of close), helper of a DUnitX fixture, kept beside the tests that call it
var
  Held: Integer;
  Left: Integer;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App: TPlainStart := TPlainStart.Start(pExe);
      try
        Held := Length(App.Atoms);
        if pKill or not TDLGuiStop.CloseWindows(App.Process, App.Pid) then
          TerminateProcess(App.Process, 1);
        WaitForSingleObject(App.Process, GUI_CLOSE_MS);
        Left := Length(App.Atoms);
      finally
        CloseHandle(App.Process);
      end;
    end);
  Result := Held;
  pLeft := Left;
end;

procedure TDLTV260PoliteStopTest.VclProgram_ClosesAndLeavesNoAtom;
var
  Left: Integer;
begin
  if not InOwnStation('VclProgram_ClosesAndLeavesNoAtom') then
    Exit;
  var Kills: Integer := TDLGuiStop.Kills;
  var Before: Integer := TDLGuiStop.FreeAtoms;
  for var I: Integer := 1 to CYCLES do
  begin
    Assert.AreEqual(VCL_ATOMS, StartAndEnd(FVclExe, Left), Format('control, cycle %d: atoms of the running program', [I]));
    Assert.AreEqual(0, Left, Format('cycle %d: atoms left after the end', [I]));
  end;
  System.Writeln(ErrOutput, Format('DLT.Note: %d start / close cycles: %d global atoms free before, %d after', [CYCLES, Before, TDLGuiStop.FreeAtoms]));
  Assert.AreEqual(Kills, TDLGuiStop.Kills, 'programs killed');
end;

procedure TDLTV260PoliteStopTest.OwnStation_HoldsTheProgramsOfTheDriver;
var
  Desk: string;
begin
  if not InOwnStation('OwnStation_HoldsTheProgramsOfTheDriver') then
    Exit;
  Assert.IsFalse(TDLGuiStop.Interactive, 'the station is not the interactive one');
  var Used: Integer := Length(TDLGuiStop.AtomNames);
  System.Writeln(ErrOutput, Format('DLT.Note: %d global atoms used in %s', [Used, TDLGuiStop.ThreadDesktop]));
  Assert.IsTrue(Used < NEARLY_EMPTY, Format('%d global atoms used at the start', [Used]));
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App: TDLGuiApp := TDLGuiApp.Create(FVclExe, []);
      try
        Desk := TDLGuiStop.WindowsOf(App.ProcessId); // class and caption; the program writes the station and the desktop it really is on
      finally
        App.Free;
      end;
      Assert.IsTrue(Desk.Contains('"' + TDLGuiStop.ThreadDesktop + '"'), 'the program started on ' + Desk + ', the tester works on ' + TDLGuiStop.ThreadDesktop);
    end);
  Assert.IsFalse(Desk.Contains('WinSta0'), 'never on WinSta0, got ' + Desk);
end;

procedure TDLTV260PoliteStopTest.JobBelowALimitedJob_StillEndsTheProgram;
var
  Startup: TStartupInfo;
  Started: TProcessInformation;
begin
  for var Depth: Integer := 1 to 2 do // the second program starts below a job of the same kind, whatever job this tester is in
  begin
    var Job: THandle := CreateJobObject(nil, nil);
    try
      Startup := Default(TStartupInfo);
      Startup.cb := SizeOf(Startup);
      Win32Check(CreateProcess(PChar(FDeafExe), nil, nil, nil, False, CREATE_SUSPENDED, nil, nil, Startup, Started));
      try
        for var Level: Integer := 2 to Depth do
        begin
          var Outer: THandle := CreateJobObject(nil, nil); // its handle goes with the tester
          Assert.IsTrue(TDLJobAtoms.Assign(Outer, Started.hProcess), 'the outer job');
        end;
        Assert.IsTrue(TDLJobAtoms.Assign(Job, Started.hProcess), Format('depth %d: %s', [Depth, SysErrorMessage(GetLastError)]));
        Win32Check(TerminateJobObject(Job, 1));
        Assert.AreEqual(Integer(WAIT_OBJECT_0), Integer(WaitForSingleObject(Started.hProcess, GUI_CLOSE_MS)), Format('depth %d: the end of the job ends the program', [Depth]));
      finally
        TerminateProcess(Started.hProcess, 1);
        CloseHandle(Started.hThread);
        CloseHandle(Started.hProcess);
      end;
    finally
      CloseHandle(Job);
    end;
  end;
end;

procedure TDLTV260PoliteStopTest.DeafProgram_IsKilledAndCounted;
begin
  if not InOwnStation('DeafProgram_IsKilledAndCounted') then
    Exit;
  var Kills: Integer := TDLGuiStop.Kills;
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      TDLGuiApp.Create(FDeafExe, []).Free; // the driver tries to close it, then kills it
    end);
  Assert.AreEqual(Kills + 1, TDLGuiStop.Kills, 'the kill is counted');
end;

procedure TDLTV260PoliteStopTest.EndFromAnotherDesktop_StillCloses;
var
  Left: string;
  Ended: Boolean;
begin
  if not InOwnStation('EndFromAnotherDesktop_StillCloses') then
    Exit;
  var Kills: Integer := TDLGuiStop.Kills;
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App: TPlainStart := TPlainStart.Start(FVclExe);
      try
        Assert.AreEqual(VCL_ATOMS, Integer(Length(App.Atoms)), 'control: atoms of the running program');
        var Desk: string := TDLGuiStop.ThreadDesktop;
        var Other: TThread := TThread.CreateAnonymousThread( // a new thread works on the desktop of the process, not on this one
          procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-24 SELFLZ26: TThread keeps it in FatalException; the flag the test asserts stays False
          begin
            Ended := TDLGuiStop.CloseWindows(App.Process, App.Pid, Desk);
          end);
        try
          Other.FreeOnTerminate := False;
          Other.Start;
          Other.WaitFor;
        finally
          Other.Free;
        end;
        if not Ended then
          TerminateProcess(App.Process, 1);
        WaitForSingleObject(App.Process, GUI_CLOSE_MS);
        Left := string.Join(' ', App.Atoms);
      finally
        CloseHandle(App.Process);
      end;
    end);
  Assert.IsTrue(Ended, 'closed from a thread on another desktop');
  Assert.AreEqual(Kills, TDLGuiStop.Kills, 'programs killed');
  Assert.AreEqual('', Left, 'atoms left');
end;

procedure TDLTV260PoliteStopTest.KilledVclProgram_LeavesAtoms;
var
  Left: Integer;
begin
  if not InOwnStation('KilledVclProgram_LeavesAtoms') then
    Exit;
  var Before: Integer := TDLGuiStop.FreeAtoms;
  StartAndEnd(FVclExe, Left, True);
  System.Writeln(ErrOutput, Format('DLT.Note: 1 killed VCL program: %d global atoms free before, %d after', [Before, TDLGuiStop.FreeAtoms]));
  Assert.AreEqual(VCL_ATOMS, Left, 'atoms a killed program leaves');
end;
procedure TDLTV260PoliteStopTest.FullAtomTable_SkipsWithTheRemedy;
const
  MORE_THAN_THE_TABLE = 20_000;
begin
  var Said: string := '';
  var Ran: Boolean := False;
  var Limit: Integer := TDLGuiStop.MinFreeAtoms;
  TDLGuiStop.MinFreeAtoms := MORE_THAN_THE_TABLE;
  try
    try
      TDLGuiApp.OnOwnDesktop(
        procedure
        begin
          Ran := True;
        end);
    except
      on E: ETestPass do
        Said := E.Message;
    end;
  finally
    TDLGuiStop.MinFreeAtoms := Limit;
  end;
  Assert.IsTrue(Said.StartsWith('SKIP'), 'the test is booked as a skip, got "' + Said + '"');
  Assert.IsTrue(Said.Contains('sign out'), 'the remedy is named, got "' + Said + '"');
  Assert.IsFalse(Ran, 'the body must not run');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV260PoliteStopTest);

end.