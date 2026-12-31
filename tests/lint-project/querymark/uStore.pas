unit uStore;

interface

uses
  FireDAC.Comp.Client;

function NameOf(const pQuery: TFDQuery; pId: Integer): string;

implementation

function NameOf(const pQuery: TFDQuery; pId: Integer): string;
begin
  pQuery.Close;
  pQuery.SQL.Text := 'SELECT NAME FROM ORDERS WHERE ID = :ID';
  pQuery.ParamByName('ID').AsInteger := pId;
  pQuery.Open;
  Result := pQuery.Fields[0].AsString;
end;

end.
