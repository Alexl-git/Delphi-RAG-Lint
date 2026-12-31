unit DLT.SelfTest.FbTurn;

/// <summary>Tests of the Firebird turn (DLT.FbTurn). Each runs on a mutex name of its own, so the real turn of the PC is not touched.</summary>

interface

uses
  DUnitX.TestFramework,
  Winapi.Windows;

type
  /// <summary>One process at a time.</summary>
  [TestFixture]
  [Category('selftest')]
  TDLFbTurnCases = class
  private
    FChild: THandle;
    FReady: string;
    procedure StartHolder;
    procedure KillHolder;
    class function TakeFails(out pMessage: string): Boolean; static;
  public
    /// <summary>A mutex name and a ready file of this test.</summary>
    [Setup] procedure Setup;
    /// <summary>Ends the holder and puts the environment back.</summary>
    [TearDown] procedure TearDown;
    /// <summary>While another process holds the turn, Take ends with an error that names that process and the limit.</summary>
    [Test] procedure SecondProcessWaitsAndSaysWho;
    /// <summary>A killed holder gives the turn back.</summary>
    [Test] procedure DeadHolderGivesItBack;
    /// <summary>A tester started by the holder does not wait for its parent.</summary>
    [Test] procedure ChildOfTheHolderDoesNotWait;
    /// <summary>A taken turn is held until Release, also when Release comes from another thread.</summary>
    [Test] procedure ReleaseFromAnotherThread;
    /// <summary>TDLFbScratch.Embed takes the turn: no private Firebird without it.</summary>
    [Test] procedure EmbedTakesTheTurn;
    /// <summary>A program that says "Timeout when waiting callback from other process" is started again, three times at most, and only while this
    /// tester has the turn; any other message is a result.</summary>
    [Test]
    [TestCase('NoFault', '0,1,created,True,True')]
    [TestCase('SecondTry', '1,2,created,True,True')]
    [TestCase('LastTry', '3,4,created,True,True')]
    [TestCase('TooOften', '4,4,Timeout,True,True')]
    [TestCase('WithoutTheTurn', '1,1,Timeout,False,True')]
    [TestCase('OtherMessage', '1,1,Lock,True,False')]
    procedure StoodStillIsRepeated(pFaults, pStarts: Integer; const pSaid: string; pHasTurn, pIsTimeout: Boolean);
    /// <summary>The half-made database that a failed create leaves is removed before the repeat, also when only a script names it (isql -i). A
    /// database that was there before stays.</summary>
    [Test] procedure HalfMadeDatabaseOfAScriptIsRemoved;
    /// <summary>The programs of the PC that have a DLL loaded are named with process number and file; this process is left out.</summary>
    [Test] procedure ProgramsWithADllAreNamed;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DLT.FbScratch,
  DLT.FbTurn,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.WorkDir;

const
  FIXTURE = 'fbturn';
  READY_MS = 30_000;
  STEP_MS = 50;
  LIMIT_S = '2';
  TEMP_BASE_ENV = 'DLTESTER_TEMP';

procedure TDLFbTurnCases.Setup;
begin
  FChild:= 0;
  FReady:= TPath.Combine(TDLWorkDir.New(FIXTURE), 'ready.txt');
  SetEnvironmentVariable(TDLFbTurn.ENV_NAME, PChar(Format('Local\dltester-fbturn-test-%d', [GetCurrentProcessId])));
  SetEnvironmentVariable(TDLFbTurn.ENV_LIMIT, LIMIT_S);
end;

procedure TDLFbTurnCases.TearDown;
begin
  TDLFbTurn.Release;
  KillHolder;
  SetEnvironmentVariable(TDLFbTurn.ENV_NAME, nil);
  SetEnvironmentVariable(TDLFbTurn.ENV_LIMIT, nil);
  SetEnvironmentVariable(TDLFbTurn.ENV_HELD, nil);
end;

procedure TDLFbTurnCases.StartHolder;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
begin
  FillChar(SI, SizeOf(SI), 0);
  SI.cb:= SizeOf(SI);
  var Line: string:= Format('"%s" %s "%s"', [ParamStr(0), TDLFbTurn.SWITCH, FReady]);
  UniqueString(Line);
  { The holder is killed and cannot delete the run folder it opens at its start: that one goes into the folder of this test. }
  var Base: string:= GetEnvironmentVariable(TEMP_BASE_ENV);
  SetEnvironmentVariable(TEMP_BASE_ENV, PChar(TPath.GetDirectoryName(FReady)));
  try
    Win32Check(CreateProcess(PChar(ParamStr(0)), PChar(Line), nil, nil, False, CREATE_NO_WINDOW, nil, nil, SI, PI));
  finally
    SetEnvironmentVariable(TEMP_BASE_ENV, if Base = '' then nil else PChar(Base));
  end;
  CloseHandle(PI.hThread);
  FChild:= PI.hProcess;
  var Left: Integer:= READY_MS;
  while not TFile.Exists(FReady) and (Left > 0) and (WaitForSingleObject(FChild, STEP_MS) = WAIT_TIMEOUT) do
    Dec(Left, STEP_MS);
  Assert.IsTrue(TFile.Exists(FReady), 'control: the holder process has the turn');
end;

procedure TDLFbTurnCases.KillHolder;
begin
  if FChild = 0 then
    Exit;
  TerminateProcess(FChild, 1);
  WaitForSingleObject(FChild, READY_MS);
  CloseHandle(FChild);
  FChild:= 0;
end;

class function TDLFbTurnCases.TakeFails(out pMessage: string): Boolean;
begin
  Result:= False;
  pMessage:= '';
  try
    TDLFbTurn.Take;
  except
    on E: EDLFbTurn do
    begin
      Result:= True;
      pMessage:= E.Message;
    end;
  end;
end;

procedure TDLFbTurnCases.SecondProcessWaitsAndSaysWho;
var
  Msg: string;
begin
  StartHolder;
  Assert.IsTrue(TakeFails(Msg), 'the turn was given while another process holds it');
  Assert.IsTrue(Msg.Contains(Format('pid %d', [GetProcessId(FChild)])), 'holder not named: ' + Msg);
  Assert.IsTrue(Msg.Contains('within ' + LIMIT_S + ' s'), 'limit not named: ' + Msg);
  Assert.IsFalse(TDLFbTurn.Held);
end;

procedure TDLFbTurnCases.DeadHolderGivesItBack;
var
  Msg: string;
begin
  StartHolder;
  Assert.IsTrue(TakeFails(Msg), 'control: held');
  KillHolder;
  Assert.IsFalse(TakeFails(Msg), Msg);
  Assert.IsTrue(TDLFbTurn.Held);
end;

procedure TDLFbTurnCases.ChildOfTheHolderDoesNotWait;
var
  Msg: string;
begin
  StartHolder;
  SetEnvironmentVariable(TDLFbTurn.ENV_HELD, PChar(GetEnvironmentVariable(TDLFbTurn.ENV_NAME)));
  Assert.IsFalse(TakeFails(Msg), Msg);
  Assert.IsFalse(TDLFbTurn.Held, 'it is the parent''s turn');
end;

procedure TDLFbTurnCases.ReleaseFromAnotherThread;
var
  Msg: string;
begin
  TDLFbTurn.Take;
  Assert.IsTrue(TDLFbTurn.Held, 'taken');
  var T: TThread:= TThread.CreateAnonymousThread(procedure begin TDLFbTurn.Release; end);  // dl:ok exception-escapes-thread@c6b4 -- a failed release shows in the assert on Held below (TESTFB315)
  T.FreeOnTerminate:= False;
  try
    T.Start;
    T.WaitFor;
  finally
    T.Free;
  end;
  Assert.IsFalse(TDLFbTurn.Held);
  StartHolder;  { gets it only when the mutex is really free }
  Assert.IsTrue(TakeFails(Msg), 'control: the holder has it now');
end;

procedure TDLFbTurnCases.EmbedTakesTheTurn;
begin
  if TDLFbScratch.Home = '' then
  begin
    Assert.Pass('SKIP: no Firebird 4 installed');
    Exit;
  end;
  Assert.IsFalse(TDLFbTurn.Held, 'control');
  TDLFbScratch.Embed(TPath.Combine(TPath.GetDirectoryName(FReady), 'fb'));
  Assert.IsTrue(TDLFbTurn.Held);
end;

procedure TDLFbTurnCases.StoodStillIsRepeated(pFaults, pStarts: Integer; const pSaid: string; pHasTurn, pIsTimeout: Boolean);
const
  TIME_OUT = 'Timeout when waiting callback from other process.';
  OTHER = 'Lock conflict on no wait transaction';
begin
  var Child: string:= TC4Fx.CheckerExe('FbStandsChild', 'Winapi;System;System.Win', 'dcc64');
  var Count: string:= TPath.ChangeExtension(FReady, '.count');
  if pHasTurn then TDLFbTurn.Take;
  var R: TDLProcResult:= TDLProcess.Run(Child, [Count, pFaults.ToString, if pIsTimeout then TIME_OUT else OTHER, TPath.ChangeExtension(FReady, '.fdb')]);
  Assert.AreEqual(pStarts, Integer(TFile.GetSize(Count)), 'starts');
  Assert.Contains(R.StdOut, pSaid);
end;

procedure TDLFbTurnCases.HalfMadeDatabaseOfAScriptIsRemoved;
const
  TIME_OUT = 'Timeout when waiting callback from other process.';
begin
  var Child: string:= TC4Fx.CheckerExe('FbStandsChild', 'Winapi;System;System.Win', 'dcc64');
  var Count: string:= TPath.ChangeExtension(FReady, '.count');
  var Script: string:= TPath.ChangeExtension(FReady, '.sql');
  var Older: string:= TPath.Combine(TPath.GetDirectoryName(FReady), 'older.fdb');
  TFile.WriteAllText(Script, TPath.ChangeExtension(FReady, '.fdb'));
  TFile.WriteAllText(Older, 'whole');
  TDLFbTurn.Take;
  var R: TDLProcResult:= TDLProcess.Run(Child, [Count, '1', TIME_OUT, Script]);
  Assert.Contains(R.StdOut, 'created');
  Assert.IsTrue(TFile.Exists(Older), 'a database from before was removed');
end;

procedure TDLFbTurnCases.ProgramsWithADllAreNamed;
begin
  StartHolder;
  var Named: string:= TDLFbTurn.ProgramsWith(['kernel32.dll']);
  Assert.Contains(Named, Format('pid %d %s', [GetProcessId(FChild), ParamStr(0)]));
  Assert.IsFalse(Named.Contains(Format('pid %d ', [GetCurrentProcessId])), 'this process itself');
  Assert.AreEqual('', TDLFbTurn.ProgramsWith(['no-such-library.dll']));
end;

initialization  TDUnitX.RegisterTestFixture(TDLFbTurnCases);

end.
