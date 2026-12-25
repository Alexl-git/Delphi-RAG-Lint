unit uInsertOwn;

interface

type
  TLinesBox = class
  public
    procedure Insert(pIndex: Integer; const pText: string);
    procedure AddFirst(const pText: string);
    function Cut(const pText: string): Integer;
  end;

implementation

procedure TLinesBox.Insert(pIndex: Integer; const pText: string);
begin
  Writeln(pIndex, pText);
end;

procedure TLinesBox.AddFirst(const pText: string);
begin
  Insert(0, pText);
end;

function TLinesBox.Cut(const pText: string): Integer;
begin
  System.Delete(pText, 1, 2); // HIT
  Result := Length(pText);
end;

end.
