unit uCounts;

interface

type
  TBag = class
  private
    FCount: NativeInt;
    FSize: NativeInt;
  public
    property Count: NativeInt read FCount;
    property Size: NativeInt read FSize;
  end;

procedure ShowTotal(pTotal: Integer);
procedure Tell(pBag: TBag);

implementation

procedure ShowTotal(pTotal: Integer);
begin
  Writeln(pTotal);
end;

procedure Tell(pBag: TBag);
begin
  ShowTotal(pBag.Count);
  ShowTotal(pBag.Size); // HIT
end;

end.
