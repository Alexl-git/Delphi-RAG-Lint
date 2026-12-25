unit uTxDialog;

{ user-input-inside-transaction: a line marked HIT carries the finding, every other line none. }

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Vcl.Dialogs, FireDAC.Comp.Client, IBX.IBDatabase, Data.Win.ADODB, Bde.DBTables, Data.SqlExpr;

type
  TProgressForm = class(TForm)
  end;

  ILog = interface
    procedure Say(const AText: string);
  end;

  TDialogLog = class(TInterfacedObject, ILog)
    procedure Say(const AText: string);
  end;

  TLookalike = class
    procedure ProcessMessages;
    procedure StartTransaction;
  end;

  TStore = class
  private
    FConn: TFDConnection;
    FIb: TIBTransaction;
    FAdo: TADOConnection;
    FBde: TDatabase;
    FDbx: TSQLConnection;
    FForm: TProgressForm;
    FLog: ILog;
    FCount: Integer;
    function More: Boolean;
    procedure SaveRow;
    procedure Progress;
    procedure Deep;
    procedure EndThenTell;
    procedure TellInside;
    procedure OpenIt;
    procedure CloseIt;
    procedure Recurse(ADepth: Integer);
  public
    procedure LoopWithMessages;
    procedure ThroughCalls;
    procedure ThroughInterface;
    procedure BoxInExceptBeforeRollback;
    procedure AskThenCommit;
    procedure ModalForm;
    procedure InterBase;
    procedure Ado;
    procedure Bde;
    procedure DbExpress;
    procedure OpenedByHelper;
    procedure OpenIfNeeded;
    procedure InWith;
    procedure CommitEveryHundred;
    procedure OnePerTransaction;
    procedure SecondTransaction;
    procedure BreakOut;
    procedure AfterCommit;
    procedure ExceptAfterRollback;
    procedure FinallyAfterCommit;
    procedure FinallyEnds;
    procedure BranchCommitted;
    procedure FlagAfterRollback;
    procedure BothBranchesEnd;
    procedure ExitBefore;
    procedure CalleeEndsFirst;
    procedure ClosedByHelper;
    procedure RollbackIfOpen;
    procedure OuterHandler;
    procedure BeforeStart;
    procedure InAnonymousMethod;
    procedure NotTheVcl;
    procedure NotADatabase;
    procedure EmptyReload;
    procedure BreakThroughFinally;
    procedure Jumps;
  end;

implementation

procedure TDialogLog.Say(const AText: string);
begin
  ShowMessage(AText);
end;

procedure TLookalike.ProcessMessages;
begin
end;

procedure TLookalike.StartTransaction;
begin
end;

function TStore.More: Boolean;
begin
  Dec(FCount);
  Result:= FCount > 0;
end;

procedure TStore.SaveRow;
begin
  FConn.ExecSQL('insert into T values (1)');
end;

procedure TStore.Progress;
begin
  Application.ProcessMessages;
end;

procedure TStore.Deep;
begin
  SaveRow;
  Progress;
end;

procedure TStore.EndThenTell;
begin
  FConn.Commit;
  ShowMessage('saved');
end;

procedure TStore.TellInside;
begin
  ShowMessage('saving');
  FConn.Commit;
end;

procedure TStore.OpenIt;
begin
  FConn.StartTransaction;
end;

procedure TStore.CloseIt;
begin
  FConn.Commit;
end;

procedure TStore.Recurse(ADepth: Integer);
begin
  if ADepth > 0 then Recurse(ADepth - 1);
  SaveRow;
end;

{ ---- reported ---- }

procedure TStore.LoopWithMessages;
begin
  FConn.StartTransaction;
  while More do
  begin
    SaveRow;
    Application.ProcessMessages; // HIT
  end;
  FConn.Commit;
end;

procedure TStore.ThroughCalls;
begin
  FConn.StartTransaction;
  try
    Deep; // HIT
    FConn.Commit;
  except
    FConn.Rollback;
    raise;
  end;
end;

procedure TStore.ThroughInterface;
begin
  FConn.StartTransaction;
  FLog.Say('one implementation'); // HIT
  FConn.Commit;
end;

procedure TStore.BoxInExceptBeforeRollback;
begin
  FConn.StartTransaction;
  try
    SaveRow;
    FConn.Commit;
  except
    on E: Exception do
    begin
      ShowMessage(E.Message); // HIT
      FConn.Rollback;
    end;
  end;
end;

procedure TStore.AskThenCommit;
begin
  FConn.StartTransaction;
  SaveRow;
  if Application.MessageBox('Keep it?', 'Store', 4) = 6 then // HIT
    FConn.Commit
  else
    FConn.Rollback;
end;

procedure TStore.ModalForm;
begin
  FConn.StartTransaction;
  try
    FForm.ShowModal; // HIT
  finally
    FConn.Commit;
  end;
end;

procedure TStore.InterBase;
begin
  FIb.StartTransaction;
  ShowMessage('open'); // HIT
  FIb.Commit;
end;

procedure TStore.Ado;
begin
  FAdo.BeginTrans;
  ShowMessage('open'); // HIT
  FAdo.CommitTrans;
end;

procedure TStore.Bde;
begin
  FBde.StartTransaction;
  ShowMessage('open'); // HIT
  FBde.Commit;
end;

procedure TStore.DbExpress;
begin
  FDbx.BeginTransaction;
  ShowMessage('open'); // HIT
  FDbx.CommitFreeAndNil;
end;

procedure TStore.OpenedByHelper;
begin
  OpenIt;
  SaveRow;
  ShowMessage('open'); // HIT
  CloseIt;
end;

procedure TStore.OpenIfNeeded;
begin
  if not FConn.InTransaction then FConn.StartTransaction;
  ShowMessage('open'); // HIT
  FConn.Commit;
end;

procedure TStore.InWith;
begin
  with FConn do
  begin
    StartTransaction;
    ShowMessage('open'); // HIT
    Commit;
  end;
end;

procedure TStore.CommitEveryHundred;
begin
  FConn.StartTransaction;
  while More do
  begin
    SaveRow;
    if FCount mod 100 = 0 then
    begin
      FConn.Commit;
      FConn.StartTransaction;
    end;
    Progress; // HIT
  end;
  FConn.Commit;
end;

procedure TStore.OnePerTransaction;
begin
  FConn.StartTransaction;
  ShowMessage('one'); // HIT
  SaveRow;
  ShowMessage('two');
  FConn.Commit;
end;

procedure TStore.SecondTransaction;
begin
  FConn.StartTransaction;
  SaveRow;
  FConn.Commit;
  ShowMessage('between');
  FConn.StartTransaction;
  TellInside; // HIT
end;

procedure TStore.BreakOut;
begin
  FConn.StartTransaction;
  while True do
  begin
    if not More then Break;
    SaveRow;
  end;
  ShowMessage('still open'); // HIT
  FConn.Commit;
end;

{ ---- silent ---- }

procedure TStore.AfterCommit;
begin
  FConn.StartTransaction;
  SaveRow;
  FConn.Commit;
  ShowMessage('saved');
end;

procedure TStore.ExceptAfterRollback;
begin
  FConn.StartTransaction;
  try
    SaveRow;
    FConn.Commit;
  except
    on E: Exception do
    begin
      FConn.Rollback;
      ShowMessage(E.Message);
    end;
  end;
end;

procedure TStore.FinallyAfterCommit;
begin
  FConn.StartTransaction;
  try
    SaveRow;
    FConn.Commit;
  finally
    ShowMessage('done');
  end;
end;

procedure TStore.FinallyEnds;
begin
  FConn.StartTransaction;
  try
    SaveRow;
  finally
    FConn.Commit;
    ShowMessage('done');
  end;
  Progress;
end;

procedure TStore.BranchCommitted;
begin
  FConn.StartTransaction;
  if More then
  begin
    FConn.Commit;
    ShowMessage('saved');
    Exit;
  end;
  FConn.Rollback;
  ShowMessage('nothing to do');
end;

procedure TStore.FlagAfterRollback;
var
  Done: Boolean;
begin
  Done:= True;
  FConn.StartTransaction;
  try
    SaveRow;
  except
    Done:= False;
    FConn.Rollback;
  end;
  if Done then
    FConn.Commit
  else
    ShowMessage('failed');
end;

procedure TStore.BothBranchesEnd;
begin
  FConn.StartTransaction;
  if More then FConn.Commit else FConn.Rollback;
  Progress;
end;

procedure TStore.ExitBefore;
begin
  if FCount = 0 then
  begin
    ShowMessage('nothing');
    Exit;
  end;
  FConn.StartTransaction;
  SaveRow;
  FConn.Commit;
end;

procedure TStore.CalleeEndsFirst;
begin
  FConn.StartTransaction;
  SaveRow;
  EndThenTell;
  Progress;
end;

procedure TStore.ClosedByHelper;
begin
  OpenIt;
  SaveRow;
  CloseIt;
  ShowMessage('saved');
end;

procedure TStore.RollbackIfOpen;
begin
  FConn.StartTransaction;
  try
    SaveRow;
    FConn.Commit;
  except
    on E: Exception do
    begin
      if FConn.InTransaction then FConn.Rollback;
      ShowMessage(E.Message);
    end;
  end;
end;

procedure TStore.OuterHandler;
begin
  try
    FConn.StartTransaction;
    try
      SaveRow;
      FConn.Commit;
    except
      SaveRow;
      FConn.Rollback;
      raise;
    end;
  except
    on E: Exception do ShowMessage(E.Message);
  end;
end;

procedure TStore.BeforeStart;
begin
  ShowMessage('start');
  Progress;
  FConn.StartTransaction;
  Recurse(3);
  FConn.Commit;
end;

procedure TStore.InAnonymousMethod;
var
  Later: TProc;
begin
  FConn.StartTransaction;
  Later:=
    procedure
    begin
      ShowMessage('later');
    end;
  FConn.Commit;
  Later();
end;

procedure TStore.NotTheVcl;
var
  Pump: TLookalike;
begin
  Pump:= TLookalike.Create;
  FConn.StartTransaction;
  Pump.ProcessMessages;
  FConn.Commit;
  Pump.Free;
end;

procedure TStore.NotADatabase;
var
  Pump: TLookalike;
begin
  Pump:= TLookalike.Create;
  Pump.StartTransaction;
  ShowMessage('no database');
  Pump.Free;
end;

procedure TStore.EmptyReload;
begin
  while More do
  begin
    Progress;
    FConn.StartTransaction;
    SaveRow;
    FConn.Commit;
  end;
end;

procedure TStore.BreakThroughFinally;
begin
  while True do
  begin
    FConn.StartTransaction;
    try
      if not More then Break;
      SaveRow;
    finally
      FConn.Commit;
    end;
  end;
  ShowMessage('all saved');
end;

procedure TStore.Jumps;
label
  Again;
begin
Again:
  FConn.StartTransaction;
  if More then goto Again;
  ShowMessage('not judged');
end;

{ ---- code that never runs, and code that runs on a worker thread only ---- }

const
  NEVER = False;
  ALWAYS = True;
  SOMETIMES = False;

type
  TLoader = class
  private
    FConn: TFDConnection;
    FCount: Integer;
    procedure Pump;
    procedure RunTable(const ALoad: TProc);
    procedure DeadParts;
    procedure DeadCaller;
    procedure CalledFromDeadCode;
    procedure OnWorkerOnly;
    procedure OnWorkerDeeper;
    procedure OnWorkerByProc;
    procedure OnTask;
    procedure OnBothThreads;
    procedure OnSynchronize;
    procedure OnUnknownThread;
  public
    procedure DeadCommit;
    procedure LiveParts;
    procedure LiveElse;
    procedure LiveCondition;
    procedure LocalOfTheSameName;
    procedure LoadNow;
  end;

  TLoadThread = class(TThread)
  private
    FLoader: TLoader;
  protected
    procedure Execute; override;
  end;

procedure TLoader.Pump;
begin
  Application.ProcessMessages;
end;

procedure TLoader.RunTable(const ALoad: TProc);
begin
  ALoad();
end;

{ silent: no part with the message loop can run }
procedure TLoader.DeadParts;
begin
  FConn.StartTransaction;
  if False then Application.ProcessMessages;
  if NEVER then Pump;
  if not ALWAYS then Pump;
  if NEVER and (FCount > 0) then Pump;
  if 1 = 2 then Pump;
  if ALWAYS or (FCount > 0) then Inc(FCount) else Pump;
  while False do Pump;
  FConn.Commit;
end;

{ silent: called from dead code only }
procedure TLoader.CalledFromDeadCode;
begin
  FConn.StartTransaction;
  Pump;
  FConn.Commit;
end;

procedure TLoader.DeadCaller;
begin
  if False then CalledFromDeadCode;
end;

{ reported: the Commit never runs }
procedure TLoader.DeadCommit;
begin
  FConn.StartTransaction;
  if NEVER then FConn.Commit;
  Pump; // HIT
  FConn.Commit;
end;

{ reported: these parts always run }
procedure TLoader.LiveParts;
begin
  FConn.StartTransaction;
  if ALWAYS and not NEVER then Pump; // HIT
  FConn.Commit;
end;

procedure TLoader.LiveElse;
begin
  FConn.StartTransaction;
  if NEVER then Inc(FCount) else Pump; // HIT
  FConn.Commit;
end;

{ reported: the condition is no constant }
procedure TLoader.LiveCondition;
begin
  FConn.StartTransaction;
  if ALWAYS and (FCount > 0) then Pump; // HIT
  FConn.Commit;
end;

procedure TLoader.LocalOfTheSameName;
var
  Sometimes: Boolean;
begin
  Sometimes:= FCount > 0;
  FConn.StartTransaction;
  if Sometimes then Pump; // HIT
  FConn.Commit;
end;

{ silent: every way here starts in TLoadThread.Execute }
procedure TLoader.OnWorkerOnly;
begin
  FConn.StartTransaction;
  Pump;
  FConn.Commit;
end;

procedure TLoader.OnWorkerByProc;
begin
  FConn.StartTransaction;
  Pump;
  FConn.Commit;
end;

procedure TLoader.OnWorkerDeeper;
begin
  RunTable(
    procedure
    begin
      OnWorkerByProc;
    end);
end;

{ silent: started by an anonymous thread only }
procedure TLoader.OnTask;
begin
  FConn.StartTransaction;
  Pump;
  FConn.Commit;
end;

{ reported: the same routine, and the main thread calls it too }
procedure TLoader.OnBothThreads;
begin
  FConn.StartTransaction;
  Pump; // HIT
  FConn.Commit;
end;

{ reported: the thread hands it to the main thread }
procedure TLoader.OnSynchronize;
begin
  FConn.StartTransaction;
  Pump; // HIT
  FConn.Commit;
end;

{ reported: the anonymous method goes to a routine that is no thread start }
procedure TLoader.OnUnknownThread;
begin
  FConn.StartTransaction;
  Pump; // HIT
  FConn.Commit;
end;

procedure TLoader.LoadNow;
begin
  DeadParts;
  OnBothThreads;
  TThread.CreateAnonymousThread(
    procedure
    begin
      OnTask;
    end).Start;
  RunTable(
    procedure
    begin
      OnUnknownThread;
    end);
end;

procedure TLoadThread.Execute;
begin
  FLoader.OnWorkerOnly;
  FLoader.OnWorkerDeeper;
  FLoader.OnBothThreads;
  Synchronize(
    procedure
    begin
      FLoader.OnSynchronize;
    end);
end;

end.
