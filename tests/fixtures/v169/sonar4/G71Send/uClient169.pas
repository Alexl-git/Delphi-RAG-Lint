unit uClient169;

interface

procedure DoPing;
procedure DoSave;
procedure DoPurge;
procedure NotASend;

implementation

uses
  uProto169, uPipe169;

procedure DoPing;
begin
  SendCmd(cmdPing169);
end;

procedure DoSave;
begin
  SendCmd(cmdSave169);
end;

procedure DoPurge;
begin
  SendCmd(cmdPurge169);
end;

procedure NotASend;
var
  lCmd: TCmd169;
begin
  lCmd := cmdUnused169;
  if lCmd = cmdUnused169 then
    Exit;
end;

end.
