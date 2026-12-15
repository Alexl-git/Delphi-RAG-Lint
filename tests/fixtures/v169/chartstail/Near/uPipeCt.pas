unit uPipeCt;

interface

uses
  uProtoCt;

procedure SendCmdCt(pCmd: TCmdCt);

implementation

procedure SendCmdCt(pCmd: TCmdCt);
begin
  if pCmd = cmdIdleCt then
    Exit;
end;

end.