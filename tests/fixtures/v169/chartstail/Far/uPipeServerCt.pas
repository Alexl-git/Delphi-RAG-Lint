unit uPipeServerCt;

interface

uses
  uProtoCt;

procedure DispatchCt(pCmd: TCmdCt);

implementation

uses
  uServerCt;

procedure DispatchCt(pCmd: TCmdCt);
begin
  // the dispatcher of cmdRelayCt lives in the transport unit itself
  if pCmd = cmdRelayCt then
    Exit;
  HandleCt(pCmd);
end;

end.