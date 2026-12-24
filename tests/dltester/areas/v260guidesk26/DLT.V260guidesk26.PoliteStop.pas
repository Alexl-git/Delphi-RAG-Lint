unit DLT.V260guidesk26.PoliteStop;

/// <summary>The GUI driver ends a program by closing it and kills it only when that fails; a full global atom table skips the GUI tests (INTPS26, 2.6).</summary>
/// <remarks>The programs are compiled here: one small VCL program, and one plain Windows program that ignores WM_CLOSE (it registers no VCL
/// atom, so killing it in every run costs nothing). Killing the VCL program leaves 2 atoms behind until sign-out, therefore that control runs
/// only with DLTESTER_ATOM_KILL_CONTROL=1, which also lowers the free-atom limit (the proof on a nearly full table). A program that could not
/// register its atoms proves nothing about their removal: such a cycle is repeated, not counted. The atoms are counted by the names one process registers, so other programs on the machine cannot
/// disturb the counts; the totals of the table are written to stderr as a note.</remarks>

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
    FMinFree: Integer;
    function BuildProgram(const pName, pSource: string): string;
    procedure StartAndEnd(const pExe: string; out pRunning, pLeft: TArray<string>);
  public
    /// <summary>Compiles both programs; lowers the free-atom limit in the on-demand mode.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the limit.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Five start / end cycles of a VCL program: its atoms are there while it runs (control) and gone afterwards, nothing was killed.</summary>
    [Test] procedure VclProgram_ClosesAndLeavesNoAtom;
    /// <summary>A program that ignores WM_CLOSE is killed, and the kill is counted.</summary>
    [Test] procedure DeafProgram_IsKilledAndCounted;
    /// <summary>The driver is freed on another desktop than the program's: it still closes it politely.</summary>
    [Test] procedure EndFromAnotherDesktop_StillCloses;
    /// <summary>Control, on demand: a killed VCL program leaves its atoms in the table.</summary>
    [Test] procedure KilledVclProgram_LeavesAtoms;
    /// <summary>A table with fewer free atoms than the limit skips a GUI test, names the remedy and does not run the body.</summary>
    [Test] procedure FullAtomTable_SkipsWithTheRemedy;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.Generics.Collections,
  System.SysUtils,
  System.IOUtils,
  DUnitX.Exceptions,
  DLT.GuiDriver,
  DLT.GuiStop,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.Temp;

const
  CYCLES = 5;
  VCL_ATOMS = 2;
  MAX_TRIES = 30;
  ON_DEMAND_MIN_FREE = 50;
  KILL_ENV = 'DLTESTER_ATOM_KILL_CONTROL';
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
    constructor TMain.Create(AOwner: TComponent);
    begin
      inherited CreateNew(AOwner);
      Caption := 'GuiStopVcl';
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
  FMinFree := TDLGuiStop.MinFreeAtoms;
  if GetEnvironmentVariable(KILL_ENV) = '1' then
    TDLGuiStop.MinFreeAtoms := ON_DEMAND_MIN_FREE;
  FDir := TDLTemp.NewTestDir('V260GuiDesk', 'politestop');
  TDirectory.CreateDirectory(FDir);
  FVclExe := BuildProgram('GuiStopVcl', VCL_SOURCE);
  FDeafExe := BuildProgram('GuiStopDeaf', DEAF_SOURCE);
end;

procedure TDLTV260PoliteStopTest.TearDownFixture;
begin
  TDLGuiStop.MinFreeAtoms := FMinFree;
end;

/// <summary>Starts a program with the driver and frees the driver; counts the VCL atoms of that program while it runs and afterwards.</summary>
procedure TDLTV260PoliteStopTest.StartAndEnd(const pExe: string; out pRunning, pLeft: TArray<string>);
var
  Pid, Thread: DWORD;
  Module: HINST;
  Running: TArray<string>;
begin
  var Before: TArray<string> := TDLGuiStop.AtomNames;
  Pid := 0;
  Thread := 0;
  Module := 0;
  Running := [];
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App: TDLGuiApp;
      try
        App := TDLGuiApp.Create(pExe, []);
      except
        on EDLGuiDriver do Exit; // it could not even mark its window: no atoms, the caller counts the try
      end;
      try
        Pid := App.ProcessId;
        Thread := App.MainThreadId;
        Module := App.ModuleInstance;
        Running := TDLGuiStop.VclAtoms(Pid, Thread, Module);
      finally
        App.Free;
      end;
    end);
  pRunning := Running;
  pLeft := [];
  if Pid <> 0 then
    for var Name: string in TDLGuiStop.VclAtoms(Pid, Thread, Module) do
      if TArray.IndexOf<string>(Before, Name) < 0 then // else a dead program with the same id left it
        pLeft := pLeft + [Name];
end;

procedure TDLTV260PoliteStopTest.VclProgram_ClosesAndLeavesNoAtom;
var
  Running, Left: TArray<string>;
begin
  var Kills: Integer := TDLGuiStop.Kills;
  var Before: Integer := TDLGuiStop.FreeAtoms;
  var Tries: Integer := 0;
  var Done: Integer := 0;
  while (Done < CYCLES) and (Tries < MAX_TRIES) do
  begin
    Inc(Tries);
    StartAndEnd(FVclExe, Running, Left);
    Assert.AreEqual('', string.Join(' ', Left), Format('try %d: atoms left after the end; while it ran: %s', [Tries, string.Join(' ', Running)]));
    if Length(Running) = VCL_ATOMS then
      Inc(Done);
  end;
  Assert.AreEqual(CYCLES, Done, Format('control: programs that held their %d atoms while they ran, in %d tries', [VCL_ATOMS, Tries]));
  System.Writeln(ErrOutput, Format('DLT.Note: %d polite cycles (%d tries): %d global atoms free before, %d after', [Done, Tries, Before, TDLGuiStop.FreeAtoms]));
  Assert.AreEqual(Kills, TDLGuiStop.Kills, 'programs killed');
end;

procedure TDLTV260PoliteStopTest.DeafProgram_IsKilledAndCounted;
var
  Running, Left: TArray<string>;
begin
  var Kills: Integer := TDLGuiStop.Kills;
  StartAndEnd(FDeafExe, Running, Left);
  Assert.AreEqual(Kills + 1, TDLGuiStop.Kills, 'the kill is counted');
end;

procedure TDLTV260PoliteStopTest.EndFromAnotherDesktop_StillCloses;
var
  Pid, Thread: DWORD;
  Module: HINST;
  Ended: Boolean;
begin
  var Kills: Integer := TDLGuiStop.Kills;
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App: TDLGuiApp := TDLGuiApp.Create(FVclExe, []);
      try
        Pid := App.ProcessId;
        Thread := App.MainThreadId;
        Module := App.ModuleInstance;
        var Desk: string := TDLGuiStop.ThreadDesktop;
        var Process: THandle := OpenProcess(SYNCHRONIZE, False, Pid);
        try
          var Other: TThread := TThread.CreateAnonymousThread( // a new thread works on the desktop of the process, not on this one
            procedure
            begin
              Ended := TDLGuiStop.CloseWindows(Process, Pid, Desk);
            end);
          try
            Other.FreeOnTerminate := False;
            Other.Start;
            Other.WaitFor;
          finally
            Other.Free;
          end;
        finally
          CloseHandle(Process);
        end;
      finally
        App.Free;
      end;
    end);
  Assert.IsTrue(Ended, 'closed from a thread on another desktop');
  Assert.AreEqual(Kills, TDLGuiStop.Kills, 'programs killed');
  Assert.AreEqual('', string.Join(' ', TDLGuiStop.VclAtoms(Pid, Thread, Module)), 'atoms left');
end;

procedure TDLTV260PoliteStopTest.KilledVclProgram_LeavesAtoms;
var
  Pid, Thread: DWORD;
  Module: HINST;
begin
  if GetEnvironmentVariable(KILL_ENV) <> '1' then
    Assert.Pass('SKIP: this control leaves 2 atoms in the table until sign-out, it runs only with ' + KILL_ENV + '=1');
  var Before: Integer := TDLGuiStop.FreeAtoms;
  var Held: Integer := 0;
  for var I: Integer := 1 to MAX_TRIES do
  begin
    if Held = VCL_ATOMS then
      Break;
    TDLGuiApp.OnOwnDesktop(
      procedure
      begin
        var App: TDLGuiApp;
        try
          App := TDLGuiApp.Create(FVclExe, []);
        except
          on EDLGuiDriver do Exit; // no atoms to leave: next try
        end;
        try
          Pid := App.ProcessId;
          Thread := App.MainThreadId;
          Module := App.ModuleInstance;
          Held := Length(TDLGuiStop.VclAtoms(Pid, Thread, Module));
          if Held <> VCL_ATOMS then
            Exit;
          var Process: THandle := OpenProcess(SYNCHRONIZE or PROCESS_TERMINATE, False, Pid);
          try
            TerminateProcess(Process, 1);
            WaitForSingleObject(Process, GUI_CLOSE_MS);
          finally
            CloseHandle(Process);
          end;
        finally
          App.Free;
        end;
      end);
  end;
  System.Writeln(ErrOutput, Format('DLT.Note: 1 killed VCL program: %d global atoms free before, %d after', [Before, TDLGuiStop.FreeAtoms]));
  Assert.AreEqual(VCL_ATOMS, Integer(Length(TDLGuiStop.VclAtoms(Pid, Thread, Module))), 'atoms a killed program leaves');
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