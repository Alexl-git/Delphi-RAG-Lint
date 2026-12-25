unit CyOther;

interface

uses
  CyHub;

procedure OtherGo;
procedure OtherHub(AHub: THub);

implementation

procedure OtherGo;
begin
end;

procedure OtherHub(AHub: THub);
begin
  AHub.Go;
end;

end.
