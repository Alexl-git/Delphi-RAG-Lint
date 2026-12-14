unit uPipe169;

interface

uses
  uProto169;

procedure SendCmd(pCmd: TCmd169);

implementation

procedure SendCmd(pCmd: TCmd169);
begin
  if pCmd = cmdUnused169 then
    Exit;
end;

end.
