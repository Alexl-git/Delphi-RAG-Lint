unit CyHub;

interface

type
  THub = class
    procedure Go;
  end;

implementation

uses
  CySpoke, CyOther;

procedure THub.Go;
var
  Spoke: TSpoke;
  N: Integer;
begin
  Spoke:= nil;
  N:= Spoke.Total;
  N:= N + Spoke.Size;
  N:= N + SpokeFree;
  if N > 0 then
    OtherGo;
end;

end.
