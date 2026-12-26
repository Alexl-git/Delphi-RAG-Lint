unit uDbLogin;

interface

uses
  FireDAC.Comp.Client;

type
  TStore = class
    FConn: TFDConnection;
    procedure Open;
    procedure Forget;
    procedure ConnBeforeConnect(Sender: TObject);
  end;

implementation

procedure TStore.Open;
begin
  FConn.Params.Password := ''; // HIT
  FConn.Params.Values['Password'] := ''; // HIT
  FConn.Open;
end;

procedure TStore.Forget;
begin
  FConn.Params.Password := '';
  FConn.Params.Values['Password'] := '';
end;

procedure TStore.ConnBeforeConnect(Sender: TObject);
begin
  FConn.Params.Values['Password'] := ''; // HIT
end;

end.
