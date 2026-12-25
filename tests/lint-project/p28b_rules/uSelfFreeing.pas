unit uSelfFreeing;

interface

uses
  System.Classes, System.Threading;

procedure Stop(pThread: TThread; pAsync: Boolean);
procedure StopWrong(pThread: TThread);

implementation

procedure Stop(pThread: TThread; pAsync: Boolean);
begin
  if pAsync then
    pThread.FreeOnTerminate := True
  else
    pThread.Free;
end;

procedure StopWrong(pThread: TThread);
begin
  pThread.FreeOnTerminate := True;
  pThread.WaitFor; // HIT
end;

end.
