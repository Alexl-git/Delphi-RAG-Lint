unit System.SyncObjs;

{ Stand-in for the RTL unit: just the declarations the rule examples need. }

interface

type
  TCriticalSection = class
  public
    constructor Create;
    procedure Enter;
    procedure Leave;
  end;

implementation

constructor TCriticalSection.Create;
begin
  inherited Create;
end;

procedure TCriticalSection.Enter;
begin
end;

procedure TCriticalSection.Leave;
begin
end;

end.
