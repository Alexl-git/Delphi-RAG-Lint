unit uShown;

{ schema-computed-column-written: a field that the unit makes writable is filled for display and must stay silent. }

interface

procedure ShowTotal;

implementation

uses
  Data.DB, FireDAC.Comp.Client;

procedure ShowTotal;
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT * FROM ORDERS';
  Q.CachedUpdates := True;
  Q.Open;
  Q.FieldByName('TOTAL').ReadOnly := False;
  Q.Edit;
  Q.FieldByName('TOTAL').AsFloat := 5;
end;

end.