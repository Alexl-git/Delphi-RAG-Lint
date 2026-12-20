unit TaskFree;

interface

uses
  System.SysUtils, System.Classes, System.Threading, System.SyncObjs;

type
  TJobs = class
  private
    FTask: ITask;
  public
    procedure FreedInFinally;
    procedure FreedLater(pList: TStringList);
    procedure StartedLate;
    procedure Waits;
    procedure WaitsForThread;
    procedure WaitsOnEvent;
    procedure TaskFrees;
    procedure OnlyOnFailure;
    procedure OtherBranch(pAsync: Boolean);
    procedure NotStarted;
    procedure OwnInside;
    procedure LeavesEarly;
  end;

implementation

procedure TJobs.FreedInFinally;
begin
  var LList := TStringList.Create;
  try
    TTask.Run(
      procedure
      begin
        LList.Add('x');
      end);
    LList.Add('y');
  finally
    LList.Free; // FIRE
  end;
end;

procedure TJobs.FreedLater(pList: TStringList);
begin
  FTask := TTask.Run(
    procedure
    begin
      pList.Clear;
    end);
  FreeAndNil(pList); // FIRE
end;

procedure TJobs.StartedLate;
var
  LList: TStringList;
begin
  LList := TStringList.Create;
  var LThread := TThread.CreateAnonymousThread(
    procedure
    begin
      LList.Add('x');
    end);
  LThread.FreeOnTerminate := True;
  LThread.Start;
  LList.Free; // FIRE
end;

procedure TJobs.Waits;
begin
  var LList := TStringList.Create;
  try
    var LTask := TTask.Run(
      procedure
      begin
        LList.Add('x');
      end);
    TTask.WaitForAll([LTask]);
  finally
    LList.Free;
  end;
end;

procedure TJobs.WaitsForThread;
begin
  var LList := TStringList.Create;
  var LThread := TThread.CreateAnonymousThread(
    procedure
    begin
      LList.Add('x');
    end);
  LThread.FreeOnTerminate := False;
  LThread.Start;
  LThread.Free;
  LList.Free;
end;

procedure TJobs.WaitsOnEvent;
begin
  var LDone := TEvent.Create;
  TTask.Run(
    procedure
    begin
      LDone.SetEvent;
    end);
  LDone.WaitFor(INFINITE);
  LDone.Free;
end;

procedure TJobs.TaskFrees;
begin
  var LList := TStringList.Create;
  TTask.Run(
    procedure
    begin
      LList.Add('x');
      LList.Free;
    end);
end;

procedure TJobs.OnlyOnFailure;
begin
  var LList := TStringList.Create;
  try
    TTask.Run(
      procedure
      begin
        LList.Free;
      end);
  except
    LList.Free;
    raise;
  end;
end;

procedure TJobs.OtherBranch(pAsync: Boolean);
begin
  var LList := TStringList.Create;
  if pAsync then
    TTask.Run(
      procedure
      begin
        LList.Free;
      end)
  else
    LList.Free;
end;

procedure TJobs.NotStarted;
begin
  var LList := TStringList.Create;
  var LTask := TTask.Create(
    procedure
    begin
      LList.Add('x');
    end);
  LList.Free;
end;

procedure TJobs.OwnInside;
begin
  var LList := TStringList.Create;
  TTask.Run(
    procedure
    var
      LList: TStringList;
    begin
      LList := TStringList.Create;
      LList.Free;
    end);
  LList.Free;
end;

procedure TJobs.LeavesEarly;
begin
  var LList := TStringList.Create;
  if LList.Count = 0 then
  begin
    TTask.Run(
      procedure
      begin
        LList.Free;
      end);
    Exit;
  end;
  LList.Free;
end;

end.
