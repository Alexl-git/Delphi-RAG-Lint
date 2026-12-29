unit Sums;

interface

type
  TPlace = array[0..7] of Word;
  TOut = class
    class procedure Put(AValue: Word); overload; static; // @word
    class procedure Put(AValue: Cardinal); overload; static; // @cardinal
    class procedure Put(AValue: UInt64); overload; static; // @uint64
    class procedure Put(const APlace: TPlace); overload; static; // @place
    class procedure Pair(const A, B: Byte); overload; static; // @pair-byte
    class procedure Pair(const A, B: Word); overload; static; // @pair-word
    class procedure Pair(const A, B: Integer); overload; static; // @pair-integer
    class procedure Pair(const A, B: Cardinal); overload; static; // @pair-cardinal
    class procedure Pair(const A, B: Int64); overload; static; // @pair-int64
    class procedure Half(const A, B: Cardinal); overload; static; // @half-cardinal
    class procedure Half(const A, B: Int64); overload; static; // @half-int64
    class procedure Least(const A, B: Int64); overload; static; // @least-int64
    class procedure Least(const A, B: LongInt); overload; static; // @least-longint
    class procedure Least(const A, B: Word); overload; static; // @least-word
  end;

procedure Run;

implementation

class procedure TOut.Put(AValue: Word);
begin
  Writeln('word');
end;

class procedure TOut.Put(AValue: Cardinal);
begin
  Writeln('cardinal');
end;

class procedure TOut.Put(AValue: UInt64);
begin
  Writeln('uint64');
end;

class procedure TOut.Put(const APlace: TPlace);
begin
  Writeln('place');
end;

class procedure TOut.Pair(const A, B: Byte);
begin
  Writeln('pair-byte');
end;

class procedure TOut.Pair(const A, B: Word);
begin
  Writeln('pair-word');
end;

class procedure TOut.Pair(const A, B: Integer);
begin
  Writeln('pair-integer');
end;

class procedure TOut.Pair(const A, B: Cardinal);
begin
  Writeln('pair-cardinal');
end;

class procedure TOut.Pair(const A, B: Int64);
begin
  Writeln('pair-int64');
end;

class procedure TOut.Half(const A, B: Cardinal);
begin
  Writeln('half-cardinal');
end;

class procedure TOut.Half(const A, B: Int64);
begin
  Writeln('half-int64');
end;

class procedure TOut.Least(const A, B: Int64);
begin
  Writeln('least-int64');
end;

class procedure TOut.Least(const A, B: LongInt);
begin
  Writeln('least-longint');
end;

class procedure TOut.Least(const A, B: Word);
begin
  Writeln('least-word');
end;

procedure Run;
var
  Place: TPlace;
  Small: Byte;
  Short: Word;
  Count: Integer;
  Size: Cardinal;
  Wide: Int64;
begin
  FillChar(Place, SizeOf(Place), 0);
  Small:= 1;
  Short:= 1;
  Count:= 1;
  Size:= 1;
  Wide:= 1;
  TOut.Put(Place); // sum-fixed-array
  TOut.Put(Place[1]); // sum-fixed-array-element
  TOut.Pair(Small + Small, 255); // sum-of-bytes
  TOut.Pair(Short + 1, 0); // sum-of-word
  TOut.Pair(0, Small - 1); // sum-behind-literal
  TOut.Pair(Small, 255); // sum-none
  TOut.Half(0, Short + 1); // open-sum-unsigned
  TOut.Least(SizeOf(Place), Size); // sum-size-and-cardinal
  TOut.Least(Size, SizeOf(Place)); // sum-cardinal-and-size
  TOut.Least(SizeOf(Place), Count); // sum-size-and-integer
  TOut.Least(SizeOf(Place), Wide); // sum-size-and-int64
  TOut.Least(Short, SizeOf(Place)); // open-sum-word-and-size
end;

end.
