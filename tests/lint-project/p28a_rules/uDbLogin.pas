unit uDbLogin;

interface

uses
  FireDAC.Comp.Client;

type
  TStore = class
    FConn: TFDConnection;
    procedure Open;
    procedure Forget;
  end;

implementation

procedure TStore.Open;
begin
  FConn.Params.Password := ''; // HIT
  FConn.Open;
end;

procedure TStore.Forget;
begin
  FConn.Params.Password := '';
end;

end.
