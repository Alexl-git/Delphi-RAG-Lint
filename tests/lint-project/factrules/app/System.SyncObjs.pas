unit System.SyncObjs;

{ Stand-in for the RTL unit. }

interface

type
  TCriticalSection = class
  public
    procedure Enter;
    procedure Leave;
  end;

  TMultiReadExclusiveWriteSynchronizer = class
  public
    procedure BeginRead;
    procedure EndRead;
    procedure BeginWrite;
    procedure EndWrite;
  end;

implementation

procedure TCriticalSection.Enter;
begin
end;

procedure TCriticalSection.Leave;
begin
end;

procedure TMultiReadExclusiveWriteSynchronizer.BeginRead;
begin
end;

procedure TMultiReadExclusiveWriteSynchronizer.EndRead;
begin
end;

procedure TMultiReadExclusiveWriteSynchronizer.BeginWrite;
begin
end;

procedure TMultiReadExclusiveWriteSynchronizer.EndWrite;
begin
end;

end.
