unit ExecDirect;

interface

uses
  System.Classes;

type
  TWorker = class(TThread)
  private
    FChild: TWorker;
  protected
    procedure Execute; override;
  public
    procedure Work;
  end;

  TDeepWorker = class(TWorker)
  protected
    procedure Execute; override;
  end;

  { not a thread: Execute is an ordinary method }
  TCommand = class
  public
    procedure Execute;
  end;

  { a thread with a second Execute that takes an argument }
  TJobThread = class(TThread)
  public
    procedure Execute; overload; override;
    procedure Execute(pCount: Integer); reintroduce; overload;
  end;

procedure RunAll(pWorker: TWorker; pDeep: TDeepWorker; pCommand: TCommand; pJob: TJobThread);
procedure StartRoutine(const pThread: TThread);

implementation

procedure TWorker.Execute;
begin
  Work;
end;

procedure TWorker.Work;
begin
  Self.Execute;
  FChild.Execute; // FIRE
end;

procedure TDeepWorker.Execute;
begin
  inherited Execute;
end;

procedure TCommand.Execute;
begin
end;

procedure TJobThread.Execute;
begin
end;

procedure TJobThread.Execute(pCount: Integer);
begin
end;

{ how the RTL starts a thread: not the mistake }
procedure StartRoutine(const pThread: TThread);
begin
  pThread.Execute;
end;

procedure RunAll(pWorker: TWorker; pDeep: TDeepWorker; pCommand: TCommand; pJob: TJobThread);
begin
  pWorker.Execute; // FIRE
  pDeep.Execute(); // FIRE
  pCommand.Execute;
  pJob.Execute(1);
  pWorker.Start;
  var LWorker := TWorker.Create(True);
  LWorker.Execute; // FIRE
  LWorker.Free;
end;

end.