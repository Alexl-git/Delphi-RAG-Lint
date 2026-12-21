unit Precision;

{ schema-precision-loss (2.2 S2): reads of FieldByName accessors that lose digits, on AMOUNTS of db.ddl.
  A line that must report ends with "FIRE schema-precision-loss"; every other line is a negative case. }

interface

procedure Reads;
procedure Scoped;
procedure NoTable;

implementation

uses
  System.SysUtils, Data.DB, Data.FmtBcd, FireDAC.Comp.Client;

procedure Reads;
var
  Q: TFDQuery;
  I: Integer;
  L: Int64;
  W: Cardinal;
  D: Double;
  E: Extended;
  S: Single;
  C: Currency;
  T: string;
  B: TBcd;
begin
  Q := TFDQuery.Create(nil);
  try
    Q.SQL.Text := 'SELECT * FROM AMOUNTS';
    Q.Open;
    I := Q.FieldByName('ID').AsInteger; // FIRE schema-precision-loss
    W := Q.FieldByName('ID').AsLongWord; // FIRE schema-precision-loss
    L := Q.FieldByName('ID').AsLargeInt;
    D := Q.FieldByName('ID').AsFloat;
    I := Q.FieldByName('QTY').AsInteger;
    S := Q.FieldByName('QTY').AsSingle; // FIRE schema-precision-loss
    S := Q.FieldByName('SMALLQTY').AsSingle;
    I := Q.FieldByName('PRICE').AsInteger; // FIRE schema-precision-loss
    L := Q.FieldByName('PRICE').AsLargeInt; // FIRE schema-precision-loss
    D := Q.FieldByName('PRICE').AsFloat; // FIRE schema-precision-loss
    C := Q.FieldByName('PRICE').AsCurrency;
    B := Q.FieldByName('PRICE').AsBCD;
    T := Q.FieldByName('PRICE').AsString;
    D := Q.FieldByName('RATE').AsFloat;
    C := Q.FieldByName('RATE').AsCurrency;
    I := Q.FieldByName('RATE').AsInteger; // FIRE schema-precision-loss
    C := Q.FieldByName('WIDE').AsCurrency; // FIRE schema-precision-loss
    D := Q.FieldByName('WIDE').AsFloat;
    L := Q.FieldByName('BIG').AsLargeInt; // FIRE schema-precision-loss
    E := Q.FieldByName('BIG').AsExtended; // FIRE schema-precision-loss
    D := Q.FieldByName('BIGDEC').AsFloat; // FIRE schema-precision-loss
    I := Q.FieldByName('D16').AsInteger; // FIRE schema-precision-loss
    D := Q.FieldByName('D16').AsFloat;
    D := Q.FieldByName('D34').AsFloat; // FIRE schema-precision-loss
    C := Q.FieldByName('D34').AsCurrency; // FIRE schema-precision-loss
    B := Q.FieldByName('D34').AsBCD;
    T := Q.FieldByName('D34').AsString;
    I := Q.FieldByName('RATIO').AsInteger;
    T := Q.FieldByName('NOTE').AsString;
    { writes widen or are the database's business: silent }
    Q.FieldByName('ID').AsInteger := 5;
    Q.FieldByName('PRICE').AsInteger := 5;
    Q.FieldByName('D34').AsFloat := 1.5;
    if Q.FieldByName('ID').AsInteger > I then // FIRE schema-precision-loss
      Exit;
  finally
    Q.Free;
  end;
end;

procedure Scoped;
var
  Q: TFDQuery;
  I: Integer;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT ID AS QTY, QTY AS ID FROM AMOUNTS';
  Q.Open;
  I := Q.FieldByName('ID').AsInteger;
  I := Q.FieldByName('QTY').AsInteger; // FIRE schema-precision-loss
  with Q do
    I := FieldByName('QTY').AsInteger + I; // FIRE schema-precision-loss
  Q.Close;
end;

procedure NoTable;
var
  M: TFDMemTable;
  I: Integer;
begin
  { a memory table states no table: nothing is known about ID here }
  M := TFDMemTable.Create(nil);
  try
    I := M.FieldByName('ID').AsInteger;
    I := M.FieldByName('PRICE').AsInteger + I;
  finally
    M.Free;
  end;
end;

end.