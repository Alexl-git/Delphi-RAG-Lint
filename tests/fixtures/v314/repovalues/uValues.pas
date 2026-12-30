unit uValues;

{ schema-value-not-in-check on ORDERS of db.ddl. A line that must report ends with "// FIRE"; every other line is a case that must stay silent. }

interface

procedure Fields;
procedure Params;
procedure Statements;
procedure OtherTables;

implementation

uses
  System.SysUtils, Data.DB, FireDAC.Comp.Client;

const
  STATE_OPEN = 'A';
  STATE_GONE = 'X';

procedure Fields;
var
  Q: TFDQuery;
  S: string;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT * FROM ORDERS';
  Q.Open;
  Q.Edit;
  Q.FieldByName('STATE').AsString := 'X'; // FIRE
  Q.FieldByName('STATE').AsString := STATE_GONE; // FIRE
  Q.FieldByName('STATE').Value := 'a'; // FIRE
  Q.FindField('STATE').AsString := 'D'; // FIRE
  Q.FieldByName('PRIO').AsInteger := 4; // FIRE
  Q.FieldByName('PRIO').AsInteger := -1; // FIRE
  Q.FieldByName('PRIO').AsString := '7'; // FIRE
  Q.FieldByName('KIND').AsString := 'Retail'; // FIRE
  Q.FieldByName('SIZE_NAME').AsString := 'medium'; // FIRE
  Q.FieldByName('STATUSCODE').Value := 9; // FIRE
  Q.FieldByName('STATE').AsString := STATE_OPEN;
  Q.FieldByName('STATE').AsString := 'B ';
  Q.FieldByName('STATE').AsString := '';
  Q.FieldByName('STATE').AsString := S;
  Q.FieldByName('STATE').Clear;
  Q.FieldByName('SIZE_NAME').AsString := 'LARGE';
  Q.FieldByName('PRIO').AsInteger := $3;
  Q.FieldByName('PRIO').AsFloat := 2.0;
  Q.FieldByName('KIND').AsString := 'whole';
  Q.FieldByName('QTY').AsInteger := -5;
  Q.FieldByName('OTHER').AsString := 'q';
  Q.FieldByName('NOTE').AsString := 'paid';
  Q.FieldByName('STATUSCODE').Value := 2;
  Q.FieldByName('STATUSCODE').AsInteger := 9;
  if Q.FieldByName('STATE').AsString = 'X' then Q.Post;
end;

procedure Params;
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'UPDATE ORDERS SET STATE = :S, NOTE = :N WHERE KIND = :K';
  Q.ParamByName('S').AsString := 'X'; // FIRE
  Q.ParamByName('N').AsString := 'X';
  Q.ParamByName('K').AsString := 'X';
  Q.ExecSQL;
end;

procedure Statements;
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'INSERT INTO ORDERS (ID, STATE, KIND) VALUES (1, ''Z'', ''retail'')'; // FIRE
  Q.ExecSQL;
  Q.SQL.Text := 'UPDATE ORDERS O SET O.STATE = ''A'', O.PRIO = 9 WHERE O.ID = 5'; // FIRE
  Q.ExecSQL;
  Q.SQL.Text := 'UPDATE OR INSERT INTO ORDERS (ID, "STATE") VALUES (:ID, ''Q'') MATCHING (ID)'; // FIRE
  Q.ExecSQL;
  Q.SQL.Text := 'UPDATE ORDERS SET STATE = NULL, PRIO = 1 WHERE STATE = ''Z''';
  Q.ExecSQL;
  Q.SQL.Text := 'UPDATE ORDERS SET STATE = UPPER(''z''), PRIO = PRIO + 9';
  Q.ExecSQL;
  Q.SQL.Text := 'SELECT ID FROM ORDERS WHERE STATE = ''Z''';
  Q.Open;
end;

procedure OtherTables;
var
  Q: TFDQuery;
  M: TFDMemTable;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT STATE FROM PLACES';
  Q.FieldByName('STATE').AsString := 'X';
  M := TFDMemTable.Create(nil);
  M.FieldByName('STATE').AsString := 'X';
end;

end.