unit Typed;

{ typed rules R5, R6, R11, R12, R13 (2.2 LSPS5) on LOTS of db.ddl; STATUSCODE is the enumeration column of type TLotState (0, 1, 2).
  A line that must report ends with "FIRE <rule>"; "FIRE <rule> (plain)" reports without any fact. A line ending NOFACT has no row in the
  typefacts sidecar, STALE has a row whose file hash is wrong; every other typed line has a valid fact. Unmarked lines are negative cases. }

interface

type
  TLotState = (lsOpen, lsClosed, lsVoid);
  TOtherKind = (okA, okB);

procedure Enums;
procedure Params;
procedure Floats;
procedure Formats;
procedure Aliases;

implementation

uses
  System.SysUtils, Data.DB, FireDAC.Comp.Client;

type
  TNoRefCountObject = class
  end;

  TIntf = interface
    procedure Go;
  end;

  TPlain = class(TNoRefCountObject)
  end;

procedure Enums;
var
  Q: TFDQuery;
  St: TLotState;
  Ok: TOtherKind;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT * FROM LOTS';
  Q.Open;
  Q.FieldByName('STATUSCODE').AsInteger := 7; // FIRE enum-ord-out-of-domain (plain)
  Q.FieldByName('STATUSCODE').AsInteger := 2;
  Q.FieldByName('QTY').AsInteger := 7;
  Q.FieldByName('STATUSCODE').AsInteger := Ord(Ok); // FIRE enum-ord-out-of-domain
  Q.FieldByName('STATUSCODE').AsInteger := Ord(St);
  Q.FieldByName('STATUSCODE').AsInteger := Ord(Ok); // NOFACT
  Q.FieldByName('STATUSCODE').AsInteger := Ord(Ok); // STALE
end;

procedure Params;
var
  Q: TFDQuery;
  I: Integer;
  L: Int64;
  D: Double;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT * FROM LOTS WHERE SEEN = :WHENSEEN AND NAME = :NM AND QTY = :QT';
  Q.ParamByName('WHENSEEN').AsInteger := 5; // FIRE param-type-mismatch (plain)
  Q.ParamByName('WHENSEEN').AsDateTime := Now;
  Q.ParamByName('NM').AsString := 'x';
  Q.ParamByName('NM').AsInteger := 5;
  Q.ParamByName('QT').AsInteger := L; // FIRE param-type-mismatch
  Q.ParamByName('QT').AsInteger := D; // FIRE param-type-mismatch
  Q.ParamByName('QT').AsLargeInt := L;
  Q.ParamByName('QT').AsInteger := I;
  Q.ParamByName('QT').AsInteger := L; // NOFACT
  Q.ParamByName('QT').AsInteger := L; // STALE
end;

procedure Floats;
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  if Q.FieldByName('A').AsFloat = Q.FieldByName('B').AsFloat then Exit; // FIRE float-equality-comparison
  if Q.FieldByName('A').AsFloat <> Q.FieldByName('B').AsFloat then Exit; // FIRE float-equality-comparison
  if Q.FieldByName('A').AsInteger = Q.FieldByName('B').AsInteger then Exit;
  if Q.FieldByName('A').AsFloat = 0 then Exit;
  if Q.FieldByName('A').AsFloat = Q.FieldByName('B').AsFloat then Exit; // NOFACT
  if Q.FieldByName('A').AsFloat = Q.FieldByName('B').AsFloat then Exit; // STALE
end;

procedure Formats;
var
  Q: TFDQuery;
  Text: string;
begin
  Q := TFDQuery.Create(nil);
  Text := Format('%d', [Q.FieldByName('A').AsFloat]); // FIRE format-specifier-type-mismatch
  Text := Format('%s', [Q.FieldByName('A').AsFloat]); // FIRE format-specifier-type-mismatch
  Text := Format('%f', [Q.FieldByName('A').AsInteger]); // FIRE format-specifier-type-mismatch
  Text := Format('%f', [Q.FieldByName('A').AsFloat]);
  Text := Format('%d', [Q.FieldByName('A').AsInteger]);
  Text := Format('%s', [Q.FieldByName('A').AsString]);
  Text := Format('%d', [Q.FieldByName('A').AsFloat]); // NOFACT
  Text := Format('%d', [Q.FieldByName('A').AsFloat]); // STALE
end;

procedure Aliases;
var
  Obj: TPlain;
  Intf: TIntf;
begin
  Obj := TPlain.Create;
  Intf := Obj as TIntf;
  Obj.Free;
end;

end.
