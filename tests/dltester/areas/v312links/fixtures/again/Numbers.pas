unit Numbers;

interface

type
  TMark = (mkOne, mkTwo);
  THead = packed record
    Size : LongWord;
    Count: Word;
  end;
  TSum = class
    class procedure One(AValue: Integer); overload; static; // @one-integer
    class procedure One(AValue: Int64); overload; static; // @one-int64
    class procedure One(const AValue: string); overload; static; // @one-text
    class procedure Two(AFirst, ASecond: Integer); overload; static; // @two-integer
    class procedure Two(AFirst, ASecond: Int64); overload; static; // @two-int64
    class procedure Room(ACapacity: Integer); overload; static; // @room-integer
    class procedure Room(const AText: string); overload; static; // @room-text
    class procedure Check(const AItems: array of Byte; AIndex: Integer); overload; static; // @check-bytes
    class procedure Check(ALength, AIndex: Integer); overload; static; // @check-length
    class procedure Check<T>(const AItems: array of T; AIndex: Integer); overload; static; // @check-generic
    class procedure Sign(AValue: Cardinal); overload; static; // @sign-cardinal
    class procedure Sign(AValue: Int64); overload; static; // @sign-int64
    class procedure Day(const AValue: Double); overload; static; // @day-double
    class procedure Day(const AValue: Integer); overload; static; // @day-integer
    class procedure Day(const AValue: TDateTime); overload; static; // @day-date
  end;

procedure Run;

implementation

class procedure TSum.One(AValue: Integer);
begin
  Writeln('one-integer');
end;

class procedure TSum.One(AValue: Int64);
begin
  Writeln('one-int64');
end;

class procedure TSum.One(const AValue: string);
begin
  Writeln('one-text');
end;

class procedure TSum.Two(AFirst, ASecond: Integer);
begin
  Writeln('two-integer');
end;

class procedure TSum.Two(AFirst, ASecond: Int64);
begin
  Writeln('two-int64');
end;

class procedure TSum.Room(ACapacity: Integer);
begin
  Writeln('room-integer');
end;

class procedure TSum.Room(const AText: string);
begin
  Writeln('room-text');
end;

class procedure TSum.Check(const AItems: array of Byte; AIndex: Integer);
begin
  Writeln('check-bytes');
end;

class procedure TSum.Check(ALength, AIndex: Integer);
begin
  Writeln('check-length');
end;

class procedure TSum.Check<T>(const AItems: array of T; AIndex: Integer);
begin
  Writeln('check-generic');
end;

class procedure TSum.Sign(AValue: Cardinal);
begin
  Writeln('sign-cardinal');
end;

class procedure TSum.Sign(AValue: Int64);
begin
  Writeln('sign-int64');
end;

class procedure TSum.Day(const AValue: Double);
begin
  Writeln('day-double');
end;

class procedure TSum.Day(const AValue: Integer);
begin
  Writeln('day-integer');
end;

class procedure TSum.Day(const AValue: TDateTime);
begin
  Writeln('day-date');
end;

function Real(const ADate: TDateTime; AMark: TMark): TDateTime;
begin
  Result:= ADate;
end;

function Later(const ADate: TDateTime): TDateTime;
begin
  Result:= ADate;
end;

procedure Run;
var
  Width: Integer;
  Small: Byte;
  Head : THead;
  Text : string;
  Fixed: array[0..99] of Char;
  Bytes: array of Byte;
  Day  : TDateTime;
begin
  Width:= 2;
  Small:= 2;
  Text:= 'ab';
  Head.Size:= 4;
  Head.Count:= 1;
  Fixed[0]:= 'x';
  SetLength(Bytes, 4);
  Day:= 1;
  TSum.One(Width * SizeOf(Pointer)); // number-times-size
  TSum.One(SizeOf(Head) * 2); // number-size-times
  TSum.One(Length(Fixed)); // number-fixed-length
  TSum.One(Length(Fixed) - 1); // number-fixed-length-less
  TSum.One(Length(Text) * SizeOf(Char)); // number-length-times-size
  TSum.One(Length(Bytes) * 2); // open-number-native
  TSum.Two(SizeOf(Head), Head.Size); // number-size-and-cardinal
  TSum.Two(Length(Text), Length(Fixed) - 1); // number-length-and-fixed
  TSum.Two(Head.Size, SizeOf(Head)); // number-cardinal-and-size
  TSum.Two(SizeOf(Head), Width); // number-size-and-integer
  TSum.Room(Length(Bytes) * 2); // number-native-times
  TSum.Room(Length(Bytes) + Width); // number-native-and-integer
  TSum.Check(Length(Bytes), 0); // number-length-beside-arrays
  TSum.Check(Bytes, 0); // open-number-bytes-beside-generic
  TSum.Sign(SizeOf(Head)); // number-size-unsigned
  TSum.Sign(Width * SizeOf(Pointer)); // number-times-size-unsigned
  TSum.Sign(Small * SizeOf(Pointer)); // open-number-narrow-unsigned
  TSum.Sign(SizeOf(Width) - 10); // open-number-below-zero
  TSum.Day(Real(Day, mkOne)); // date-routine-named-as-type
  TSum.Day(Later(Day)); // date-result
  TSum.Day(Day); // date-variable
end;

end.
