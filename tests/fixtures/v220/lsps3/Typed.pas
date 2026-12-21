unit Typed;

{ typed schema rules (2.2 LSPS3) on AMOUNTS of db.ddl. A line that must report ends with "FIRE <rule>[,<rule>]".
  A line ending NOFACT has no row in the typefacts sidecar, STALE has a row whose file hash is wrong, WRONGTYPE has a fact
  that says the variable is not a TField; every other typed line has a valid fact. Every unmarked line is a negative case. }

interface

procedure Withs;
procedure Vars;
procedure Plain;
procedure Guarded;
procedure GuardedVar;

implementation

uses
  System.SysUtils, Data.DB, FireDAC.Comp.Client;

procedure Withs;
var
  Q, R: TFDQuery;
  I: Integer;
  D: TDateTime;
begin
  Q := TFDQuery.Create(nil);
  R := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT * FROM AMOUNTS';
  Q.Open;
  with R, Q do
  begin
    I := FieldByName('ID').AsInteger; // FIRE schema-precision-loss
    D := FieldByName('QTY').AsDateTime; // FIRE schema-type-mismatch
    I := FieldByName('QTY').AsInteger; // FIRE nullable-read-as-value
    I := FieldByName('STAMP').AsInteger; // FIRE schema-type-mismatch
    I := FieldByName('NOTE').AsInteger; // FIRE schema-type-mismatch
    I := FieldByName('ID').AsInteger; // NOFACT
    I := FieldByName('ID').AsInteger; // STALE
    I := FieldByName('ID').AsLargeInt;
    FieldByName('QTY').AsInteger := 5;
  end;
end;

procedure Vars;
var
  Q: TFDQuery;
  F: TField;
  I: Integer;
  D: TDateTime;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT * FROM AMOUNTS';
  Q.Open;
  F := Q.FieldByName('QTY');
  I := F.AsInteger; // FIRE nullable-read-as-value
  F := Q.FieldByName('ID');
  I := F.AsInteger; // FIRE schema-precision-loss
  F := Q.FieldByName('NOTE');
  I := F.AsInteger; // FIRE schema-type-mismatch
  D := F.AsDateTime; // FIRE schema-type-mismatch
  var G := Q.FieldByName('ID');
  I := G.AsInteger; // FIRE schema-precision-loss
  I := G.AsLargeInt;
  var H := Q.FieldByName('ID');
  I := H.AsInteger; // NOFACT
  var J := Q.FieldByName('ID');
  I := J.AsInteger; // WRONGTYPE
end;

procedure Plain;
var
  Q: TFDQuery;
  I: Integer;
  D: TDateTime;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT * FROM AMOUNTS';
  Q.Open;
  I := Q.FieldByName('QTY').AsInteger; // FIRE nullable-read-as-value
  D := Q.FieldByName('SEEN').AsDateTime; // FIRE nullable-read-as-value
  D := Q.FieldByName('STAMP').AsDateTime;
  I := Q.FieldByName('ID').AsInteger; // FIRE schema-precision-loss
end;

procedure Guarded;
var
  Q, R: TFDQuery;
  D: TDateTime;
begin
  Q := TFDQuery.Create(nil);
  R := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT * FROM AMOUNTS';
  Q.Open;
  with R, Q do
    if not FieldByName('STAMP').IsNull then
      D := FieldByName('STAMP').AsDateTime;
end;

procedure GuardedVar;
var
  Q: TFDQuery;
  H: TField;
  I: Integer;
  D: TDateTime;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT * FROM AMOUNTS';
  Q.Open;
  if not Q.FieldByName('SEEN').IsNull then
    D := Q.FieldByName('SEEN').AsDateTime;
  H := Q.FieldByName('QTY');
  if not H.IsNull then
    I := H.AsInteger;
end;

end.