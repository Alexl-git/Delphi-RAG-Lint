unit DLT.V311nops.Beeps;

/// <summary>Window tests make no sound, and the runner knows which test wanted to.</summary>
/// <remarks>Only a kind of beep that has no sound in the scheme of the user is used here, so that a fault of the guard is not heard either.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DLT.Beeps.</summary>
  [TestFixture]
  [Category('v311nops')]
  TV311BeepsTest = class
  strict private
    FKind: Cardinal;
    procedure RunChild(const pWhat: string; const pCompiler: string = 'dcc64');
  public
    /// <summary>Empties the counters.</summary>
    [Setup]
    procedure Clear;
    /// <summary>A beep of the tester is counted and not passed to Windows.</summary>
    [Test]
    procedure ABeepOfTheTesterIsSwallowed;
    /// <summary>The control of the watch: a sound that is announced for a window of the tester is counted. No sound is made.</summary>
    [Test]
    procedure AnAnnouncedSoundIsCounted;
    /// <summary>A message box of a started program goes through the same entry: its beep is swallowed and counted.</summary>
    [Test]
    procedure AMessageBoxOfAStartedProgramIsSwallowed;
    /// <summary>The same for a program of 32 bits: its own beeps and that of its message box go through the 32-bit copy of the entry.</summary>
    [Test]
    procedure ABeepOfA32BitProgramIsSwallowed;
    /// <summary>No test sends the click over a switched-off window: the kernel rings for it, and nothing here can swallow that.</summary>
    [Test]
    procedure NoTestSendsAClickTheKernelRingsFor;
    /// <summary>A program started on a private desktop is silenced when its window comes; its beeps are counted.</summary>
    [Test]
    procedure ABeepOfAStartedProgramIsSwallowed;
    /// <summary>A program that got the process id of an ended one is not taken for that one: it is silenced too.</summary>
    [Test]
    procedure AUsedAgainProcessIdIsANewProgram;
    /// <summary>A short test on a full PC: its body is done before the watching thread can be told to end. The tester goes on all the same.</summary>
    [Test]
    procedure AWatchThatStartsLateEnds;
    /// <summary>A program that was not ready when its first window came is silenced at a later one, in 64 and in 32 bits.</summary>
    [Test]
    procedure AProgramNotReadyAtFirstIsSwallowed;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  System.Diagnostics,
  DLT.Beeps,
  DLT.GuiDriver,
  DLT.Paths,
  DLT.Process,
  DLT.T2c4.Common;

const
  EVENT_SYSTEM_SOUND = 1;
  WAIT_MS = 300;
  HEARD_LIMIT_MS = 30_000;
  HEARD_STEP_MS = 20;
  CHILD_BEEPS = 5;

procedure NotifyWinEvent(pEvent: DWORD; pWnd: HWND; pObject, pChild: Longint); stdcall; external user32;

procedure TV311BeepsTest.Clear;
begin
  if not TDLBeeps.QuietKind(FKind) then Assert.Pass('SKIP: every kind of beep has a sound in the scheme of this user');
  TDLBeeps.TakeSwallowed;
  TDLBeeps.TakeHeard;
end;

procedure TV311BeepsTest.ABeepOfTheTesterIsSwallowed;
begin
  MessageBeep(FKind);
  MessageBeep(FKind);
  Winapi.Windows.Sleep(WAIT_MS);
  Assert.AreEqual(2, TDLBeeps.TakeSwallowed, 'swallowed');
  Assert.AreEqual(0, TDLBeeps.TakeHeard, 'to be heard');
end;

procedure TV311BeepsTest.AnAnnouncedSoundIsCounted;
begin
  var Heard: Integer:= 0;
  var Window: HWND:= CreateWindowEx(0, 'STATIC', '', 0, 0, 0, 0, 0, 0, 0, HInstance, nil);
  try
    NotifyWinEvent(EVENT_SYSTEM_SOUND, Window, 0, 0);
    { The hook runs on a thread of its own and asks the window whose it is: under load that is later than any fixed pause, and a
      destroyed window names no process. So the window stays until the sound is counted. }
    var Watch: TStopwatch:= TStopwatch.StartNew;
    repeat
      Winapi.Windows.Sleep(HEARD_STEP_MS);
      Inc(Heard, TDLBeeps.TakeHeard);
    until (Heard > 0) or (Watch.ElapsedMilliseconds > HEARD_LIMIT_MS);
    Winapi.Windows.Sleep(WAIT_MS);  { and not twice }
    Inc(Heard, TDLBeeps.TakeHeard);
  finally
    DestroyWindow(Window);
  end;
  Assert.AreEqual(1, Heard, 'to be heard');
end;

procedure TV311BeepsTest.RunChild(const pWhat, pCompiler: string);
begin
  var Child: string:= TC4Fx.CheckerExe('BeepChild', 'Winapi;System;System.Win', pCompiler);
  TDLGuiApp.OnPrivateDesktop(
    procedure
    begin
      var R: TDLProcResult:= TDLProcess.Run(Child, [UIntToStr(FKind), pWhat]);
      Assert.AreEqual(0, R.ExitCode, R.Both);
    end);
end;

procedure TV311BeepsTest.ABeepOfAStartedProgramIsSwallowed;
begin
  RunChild(CHILD_BEEPS.ToString);
  Assert.AreEqual(CHILD_BEEPS, TDLBeeps.TakeSwallowed, 'swallowed');
end;

procedure TV311BeepsTest.AMessageBoxOfAStartedProgramIsSwallowed;
begin
  RunChild('box');
  Assert.AreEqual(1, TDLBeeps.TakeSwallowed, 'swallowed');
end;

procedure TV311BeepsTest.ABeepOfA32BitProgramIsSwallowed;
begin
  RunChild(CHILD_BEEPS.ToString, 'dcc32');
  Assert.AreEqual(CHILD_BEEPS, TDLBeeps.TakeSwallowed, 'swallowed');
  RunChild('box', 'dcc32');
  Assert.AreEqual(1, TDLBeeps.TakeSwallowed, 'of the message box');
end;

procedure TV311BeepsTest.NoTestSendsAClickTheKernelRingsFor;
const
  REFUSED = 'HT' + 'ERROR';
  SILENT = 'DLT.V311guiconv.LostClick.pas'; // sends it only after it saw that the default routine, which rings, is not reached
begin
  var Found: string:= '';
  var Read: Integer:= 0;
  for var Path: string in TDirectory.GetFiles(TDLPaths.Repo('tests\dltester'), '*.pas', TSearchOption.soAllDirectories) do
  begin
    Inc(Read);
    if SameText(ExtractFileName(Path), SILENT) then Continue;
    if TFile.ReadAllText(Path, TEncoding.ANSI).Contains(REFUSED) then Found:= Found + ' ' + ExtractFileName(Path);
  end;
  Assert.IsTrue(Read > 0, 'no source was read');
  Assert.AreEqual('', Found, 'sources that name ' + REFUSED);
end;

procedure TV311BeepsTest.AUsedAgainProcessIdIsANewProgram;
const
  NO_PROCESS = 3; // each process id is a multiple of four
begin
  Assert.IsTrue(TDLBeeps.IsNew(NO_PROCESS, 1), 'the first program');
  Assert.IsFalse(TDLBeeps.IsNew(NO_PROCESS, 1), 'the same program');
  Assert.IsTrue(TDLBeeps.IsNew(NO_PROCESS, 2), 'a later program with the same id');
end;

procedure TV311BeepsTest.AWatchThatStartsLateEnds;
const
  LATE_MS = 1000;
  LIMIT_MS = 30000;
begin
  var Ran: Boolean:= False;
  var Fault: string:= '';
  var Runner: TThread:= TThread.CreateAnonymousThread(
    procedure
    begin
      try
        TDLBeeps.Watched(procedure begin Ran:= True; end);
      except  // dl:ok try-except-swallowed@5736 -- REVIEWED 2026-12-30 ROBUST315: kept in Fault, and the test fails when Fault is not empty
        on E: Exception do Fault:= E.ClassName + ': ' + E.Message;
      end;
    end);
  Runner.FreeOnTerminate:= False;
  SetEnvironmentVariable(PLANT_SLOW_ENV, PChar(LATE_MS.ToString));
  try
    Runner.Start;
    if WaitForSingleObject(Runner.Handle, LIMIT_MS) <> WAIT_OBJECT_0 then Assert.Fail('the thread that watches was not told to end'); { Runner stays: to free it is to wait for it }
  finally
    SetEnvironmentVariable(PLANT_SLOW_ENV, nil);
  end;
  Runner.Free;
  Assert.AreEqual('', Fault);
  Assert.IsTrue(Ran, 'the body ran');
end;

procedure TV311BeepsTest.AProgramNotReadyAtFirstIsSwallowed;
const
  MISSES = 12; // more looks than one window gets
begin
  SetEnvironmentVariable(PLANT_MISS_ENV, PChar(MISSES.ToString));
  try
    for var Compiler: string in ['dcc64', 'dcc32'] do
    begin
      RunChild('box', Compiler);
      Assert.AreEqual(1, TDLBeeps.TakeSwallowed, Compiler);
    end;
  finally
    SetEnvironmentVariable(PLANT_MISS_ENV, nil);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TV311BeepsTest);

end.
