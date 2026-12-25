unit System.Classes;

{ Stand-in for the RTL unit. }

interface

type
  TThreadProcedure = reference to procedure;

  TThread = class
  protected
    procedure Execute; virtual; abstract;
    procedure Synchronize(const AProc: TThreadProcedure);
  public
    class function CreateAnonymousThread(const AProc: TThreadProcedure): TThread; static;
    procedure Start;
  end;

implementation

class function TThread.CreateAnonymousThread(const AProc: TThreadProcedure): TThread;
begin
  Result:= nil;
end;

procedure TThread.Start;
begin
end;

procedure TThread.Synchronize(const AProc: TThreadProcedure);
begin
end;

end.
