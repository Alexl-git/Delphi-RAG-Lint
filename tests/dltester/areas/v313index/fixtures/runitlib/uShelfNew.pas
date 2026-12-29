unit uShelfNew;

interface

type
  TShelf = class
    procedure Put(ACount: Integer);
  end;

function MakeShelf: TShelf;

implementation

procedure TShelf.Put(ACount: Integer);
begin
end;

function MakeShelf: TShelf;
begin
  Result := TShelf.Create;
end;

end.
