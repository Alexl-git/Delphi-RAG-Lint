unit System.Classes;

{ Stand-in for the RTL unit. }

interface

type
  TThreadProc = reference to procedure;

  TThread = class
  public
    class function CreateAnonymousThread(const AProc: TThreadProc): TThread; static;
    procedure Start;
    function WaitFor: Cardinal;
  end;

implementation

class function TThread.CreateAnonymousThread(const AProc: TThreadProc): TThread;
begin
  Result:= nil;
end;

procedure TThread.Start;
begin
end;

function TThread.WaitFor: Cardinal;
begin
  Result:= 0;
end;

end.
