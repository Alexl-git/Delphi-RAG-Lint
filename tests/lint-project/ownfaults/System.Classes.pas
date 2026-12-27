unit System.Classes;

{ A small stand-in for the RTL unit: the test needs the names only. }

interface

type
  TThreadMethod = procedure of object;
  TThreadProcedure = reference to procedure;

  TComponent = class
  end;

  TThread = class
  protected
    procedure Execute; virtual; abstract;
    procedure Synchronize(AMethod: TThreadMethod); overload;
  public
    class procedure Queue(const AThread: TThread; AThreadProc: TThreadProcedure); static;
    class procedure ForceQueue(const AThread: TThread; const AThreadProc: TThreadProcedure; ADelay: Integer = 0); static;
  end;

implementation

procedure TThread.Synchronize(AMethod: TThreadMethod);
begin
  AMethod();
end;

class procedure TThread.Queue(const AThread: TThread; AThreadProc: TThreadProcedure);
begin
  AThreadProc();
end;

class procedure TThread.ForceQueue(const AThread: TThread; const AThreadProc: TThreadProcedure; ADelay: Integer);
begin
  AThreadProc();
end;

end.
