unit WaitedSync;

interface

uses
  System.SysUtils, System.Classes, System.Threading, Vcl.Forms;

type
  TMainForm = class(TForm)
  private
    FTask: ITask;
    procedure Report;
  public
    procedure ParallelSync;
    procedure ParallelQueue;
    procedure WaitAfterRun;
    procedure WaitAll;
    procedure FutureValue;
    procedure ChainedWait;
    procedure WaitWithTimeout;
    procedure NoWait;
    procedure ThroughCall;
    procedure NotSync;
  end;

  { not on the main thread: a plain class }
  TWorkerHost = class
  public
    procedure Run;
  end;

implementation

procedure TMainForm.Report;
begin
  TThread.Synchronize(nil, procedure begin Caption := 'x'; end);
end;

procedure TMainForm.ParallelSync;
begin
  TParallel.For(1, 10, // FIRE
    procedure(I: Integer)
    begin
      TThread.Synchronize(nil, procedure begin Caption := IntToStr(I); end);
    end);
end;

procedure TMainForm.ParallelQueue;
begin
  TParallel.For(1, 10,
    procedure(I: Integer)
    begin
      TThread.Queue(nil, procedure begin Caption := IntToStr(I); end);
    end);
end;

procedure TMainForm.WaitAfterRun;
begin
  var LTask := TTask.Run(
    procedure
    begin
      TThread.Synchronize(nil, procedure begin Caption := 'x'; end);
    end);
  LTask.Wait; // FIRE
end;

procedure TMainForm.WaitAll;
var
  LTasks: array of ITask;
begin
  SetLength(LTasks, 1);
  LTasks[0] := TTask.Run(
    procedure
    begin
      TThread.Synchronize(nil, procedure begin Caption := 'x'; end);
    end);
  TTask.WaitForAll(LTasks); // FIRE
end;

procedure TMainForm.FutureValue;
begin
  var LFuture := TTask.Future<Integer>(
    function: Integer
    begin
      TThread.Synchronize(nil, procedure begin Caption := 'x'; end);
      Result := 1;
    end);
  Caption := IntToStr(LFuture.Value); // FIRE
end;

procedure TMainForm.ChainedWait;
begin
  TTask.Run(
    procedure
    begin
      TThread.Synchronize(nil, procedure begin Caption := 'x'; end);
    end).Wait; // FIRE
end;

procedure TMainForm.WaitWithTimeout;
begin
  var LTask := TTask.Run(
    procedure
    begin
      TThread.Synchronize(nil, procedure begin Caption := 'x'; end);
    end);
  LTask.Wait(1000);
end;

procedure TMainForm.NoWait;
begin
  FTask := TTask.Run(
    procedure
    begin
      TThread.Synchronize(nil, procedure begin Caption := 'x'; end);
    end);
end;

procedure TMainForm.ThroughCall;
begin
  var LTask := TTask.Run(
    procedure
    begin
      Report;
    end);
  LTask.Wait; // FIRE
end;

procedure TMainForm.NotSync;
begin
  var LTask := TTask.Run(
    procedure
    begin
      Sleep(1);
    end);
  LTask.Wait;
end;

procedure TWorkerHost.Run;
begin
  var LTask := TTask.Run(
    procedure
    begin
      TThread.Synchronize(nil, procedure begin Sleep(1); end);
    end);
  LTask.Wait;
end;

end.
