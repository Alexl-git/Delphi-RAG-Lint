unit uTables;

{ taint-sql-injection: the rows of a database are not the file name the user gave (PREC28-B). }

interface

uses
  FireDAC.Comp.Client;

type
  TStore = class
  private
    FConn: TFDConnection;
    FFilter: string;
  public
    procedure Connect(const AFile: string);
    procedure Clear;
    procedure Narrow;
  end;

procedure Run;

implementation

procedure TStore.Connect(const AFile: string);
begin
  FConn.Params.Values['Database'] := AFile;
  FFilter := AFile;
end;

procedure TStore.Clear;
var
  Query: TFDQuery;
begin
  Query := TFDQuery.Create(nil);
  Query.Connection := FConn;
  Query.Open('SELECT name FROM tables');
  FConn.ExecSQL('DELETE FROM ' + Query.Fields[0].Name);
end;

procedure TStore.Narrow;
begin
  FConn.ExecSQL('DELETE FROM parts WHERE name = ' + FFilter); // HIT
end;

procedure Run;
var
  Store: TStore;
begin
  Store := TStore.Create;
  Store.Connect(ParamStr(1));
  Store.Clear;
  Store.Narrow;
end;

end.
