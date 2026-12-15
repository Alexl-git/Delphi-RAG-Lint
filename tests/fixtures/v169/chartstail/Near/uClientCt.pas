unit uClientCt;

interface

uses
  uProtoCt;

var
  LastCmdCt: TCmdCt;

procedure DoPurgeCt;
procedure DoDropCt;
procedure DoDropAgainCt;
procedure DoSaveCt;
procedure DoRelayCt;

implementation

uses
  uPipeCt;

procedure DoPurgeCt;
begin
  SendCmdCt(cmdPurgeCt);
end;

procedure DoDropCt;
begin
  SendCmdCt(cmdDropCt);
end;

procedure DoDropAgainCt;
begin
  SendCmdCt(cmdDropCt);
end;

procedure DoSaveCt;
begin
  // cmdNoteCt is only remembered here: it is named in a sending routine, not on the send line
  LastCmdCt := cmdNoteCt;
  SendCmdCt(cmdSaveCt);
end;

procedure DoRelayCt;
begin
  SendCmdCt(cmdRelayCt);
end;

end.