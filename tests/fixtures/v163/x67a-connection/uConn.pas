unit uConn;

interface

uses
  FireDAC.Comp.Client, uDm67;

procedure Wire(Q: TFDQuery);

implementation

function GetConn: TFDConnection;
begin
  Result := dmMain.FDConn;
end;

procedure Wire(Q: TFDQuery);
begin
  Q.Connection := dmMain.FDConn;
  Q.Connection := GetConn;
  if Q.Connection = nil then
    Exit;
end;

end.
