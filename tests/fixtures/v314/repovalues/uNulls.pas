unit uNulls;

{ schema-required-set-null on ORDERS of db.ddl. KIND and OWNER are NOT NULL; CREATED has a default, CHANGED a trigger, ID is the key.
  A line that must report ends with "// FIRE". }

interface

procedure Cleared(AGone: Boolean);
procedure FilledLater;
procedure NotStored;
procedure ByDatabase;
procedure Params;
procedure Statements;

implementation

uses
  System.SysUtils, System.Variants, Data.DB, FireDAC.Comp.Client;

procedure Cleared(AGone: Boolean);
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT * FROM ORDERS';
  Q.Open;
  Q.Edit;
  Q.FieldByName('KIND').Clear; // FIRE
  Q.FieldByName('OWNER').Value := Null; // FIRE
  Q.FieldByName('NOTE').Clear;
  Q.Post;
  Q.Edit;
  if AGone then
    Q.FieldByName('OWNER').Clear() // FIRE
  else
    Q.FieldByName('NOTE').AsString := 'x';
  Q.Post;
end;

procedure Fill(ADataset: TDataSet);
begin
  ADataset.FieldByName('KIND').AsString := 'retail';
end;

procedure FilledLater;
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT * FROM ORDERS';
  Q.Open;
  Q.Append;
  Q.FieldByName('KIND').Clear;
  Q.FieldByName('KIND').AsString := 'whole';
  Q.FieldByName('OWNER').Clear;
  Q['OWNER'] := 'me';
  Q.Post;
  Q.Append;
  Q.FieldByName('KIND').Clear;
  Fill(Q);
  Q.Post;
end;

procedure NotStored;
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT * FROM ORDERS';
  Q.Open;
  Q.Append;
  Q.FieldByName('KIND').Clear;
end;

procedure ByDatabase;
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT * FROM ORDERS';
  Q.Open;
  Q.Append;
  Q.FieldByName('ID').Clear;
  Q.FieldByName('CREATED').Clear;
  Q.FieldByName('CHANGED').Clear;
  Q.Post;
end;

procedure Params;
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'UPDATE ORDERS SET OWNER = :O, KIND = :K, NOTE = :N, CREATED = :C WHERE ID = :ID';
  Q.ParamByName('O').Clear; // FIRE
  Q.ParamByName('K').Clear;
  Q.ParamByName('N').Clear;
  Q.ParamByName('C').Clear; // FIRE
  Q.ParamByName('ID').Clear;
  Q.ParamByName('K').AsString := 'retail';
  Q.ExecSQL;
end;

procedure Statements;
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'INSERT INTO ORDERS (ID, KIND, OWNER) VALUES (NULL, ''retail'', NULL)'; // FIRE
  Q.ExecSQL;
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'UPDATE ORDERS SET CREATED = NULL WHERE ID = 1'; // FIRE
  Q.ExecSQL;
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'UPDATE ORDERS SET NOTE = NULL, CHANGED = NULL WHERE KIND IS NULL';
  Q.ExecSQL;
end;

end.