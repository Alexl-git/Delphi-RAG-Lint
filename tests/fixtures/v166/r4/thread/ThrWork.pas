unit ThrWork;

{ Fixture v166 R4: Resolve of a singleton-per-thread interface inside a closure that runs on a pool thread (FIRE)
  beside the ones that run elsewhere (silent). }

interface

procedure RunAll;

implementation

uses
  System.Threading, System.Classes, ThrIntf;

procedure InTask;
begin
  TTask.Run(
    procedure
    begin
      GlobalContainer.Resolve<IWorker>.Work;  // FIRE di-per-thread-in-task
    end);
end;

procedure InAnonymousThread;
begin
  TThread.CreateAnonymousThread(
    procedure
    var
      W: IWorker;
    begin
      W := GlobalContainer.Resolve<IWorker>;  // FIRE di-per-thread-in-task
      W.Work;
    end).Start;
end;

procedure InNestedBlock(AFlag: Boolean);
begin
  TTask.Run(
    procedure
    begin
      if AFlag then
      begin
        GlobalContainer.Resolve<IWorker>.Work;  // FIRE di-per-thread-in-task
      end;
    end);
end;

procedure InParallelFor;
begin
  TParallel.For(0, 9,
    procedure(AIndex: Integer)
    begin
      GlobalContainer.Resolve<IWorker>.Work;  // FIRE di-per-thread-in-task
    end);
end;

procedure BeforeTask;
begin
  var W := GlobalContainer.Resolve<IWorker>;
  TTask.Run(
    procedure
    begin
      W.Work;
    end);
end;

procedure AfterTask;
begin
  TTask.Run(
    procedure
    begin
      Sleep(1);
    end);
  GlobalContainer.Resolve<IWorker>.Work;
end;

procedure TransientInTask;
begin
  TTask.Run(
    procedure
    begin
      GlobalContainer.Resolve<ISession>.Touch;
    end);
end;

procedure SingletonInTask;
begin
  TTask.Run(
    procedure
    begin
      GlobalContainer.Resolve<IConfig>.Load;
    end);
end;

procedure QueuedToMainThread;
begin
  TTask.Run(
    procedure
    begin
      TThread.Queue(nil,
        procedure
        begin
          GlobalContainer.Resolve<IWorker>.Work;
        end);
    end);
end;

procedure NamedRoutineOnly;
begin
  TTask.Run(InTask);
end;

procedure RunAll;
begin
  InTask;
  InAnonymousThread;
  InNestedBlock(True);
  InParallelFor;
  BeforeTask;
  AfterTask;
  TransientInTask;
  SingletonInTask;
  QueuedToMainThread;
  NamedRoutineOnly;
end;

end.