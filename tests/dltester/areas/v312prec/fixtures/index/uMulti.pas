unit uMulti;

interface

type
  TBox = class
  public
    Size: Integer;
    Name: string;
    function Part(pIndex: Integer): TBox;
    procedure Fill(pCount: Integer);
  end;

  THolder = class
  private
    FFirst: TBox;
    FSecond: TBox;
    FLast: Integer;
  public
    procedure Two(pA, pB: TBox; pN: Integer);
    procedure Fields;
    procedure Locals;
  end;

implementation

function TBox.Part(pIndex: Integer): TBox;
begin
  if pIndex < 0 then raise TObject.Create;
  Result := Self;
end;

procedure TBox.Fill(pCount: Integer);
begin
  Size := pCount;
end;

procedure THolder.Two(pA, pB: TBox; pN: Integer);
var
  LIdx: Integer;
begin
  LIdx := pN + 1;
  with pA, pB.Part(LIdx) do
    Fill(LIdx);
end;

procedure THolder.Fields;
var
  LBox: TBox;
begin
  LBox := FSecond;
  with FFirst, LBox do
  begin
    Size := 1;
    FLast := Size;
  end;
end;

procedure THolder.Locals;
var
  LA, LB: TBox;
begin
  LA := TBox.Create;
  LB := LA;
  with LA, LB.Part(FLast) do
    Name := 'x';
  LA.Free;
end;

end.