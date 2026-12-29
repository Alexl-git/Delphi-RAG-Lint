unit Casts;

interface

uses
  Compat, Hides;

type
  TBox = class
  private
    FByte: Integer;
  public
    function Word(AValue: Integer): Integer;
    procedure Inside(I: Integer);
  end;

  TOwnPane = class(TPane)
    procedure Inside(I: Integer);
  end;

procedure Narrow(I: Integer; L: Int64; P: Pointer; const S: string);
procedure Named(I: Integer);

implementation

function TBox.Word(AValue: Integer): Integer;
begin
  Result := AValue;
end;

procedure TBox.Inside(I: Integer);
begin
  FByte := Word(I);
  FByte := Byte(I);
end;

procedure TOwnPane.Inside(I: Integer);
begin
  I := Integer(I);
  Single := I;
end;

procedure Narrow(I: Integer; L: Int64; P: Pointer; const S: string);
var
  B: Byte;
begin
  B := Byte(I);
  I := Integer(L);
  I := integer(P);
  P := Pointer(S);
  I := SizeOf(Char);
  I := High(Integer);
  I := System.Integer(L);
  I := LongWord(L);
  I := SmallInt(L);
  with TBox.Create do
    I := Word(I);
  if I = B then Exit;
end;

procedure Named(I: Integer);

  function Cardinal(AValue: Integer): Integer;
  begin
    Result := AValue;
  end;

const
  Double = 5;
begin
  I := Cardinal(I);
  I := Double;
  I := Int64(I);
end;

end.