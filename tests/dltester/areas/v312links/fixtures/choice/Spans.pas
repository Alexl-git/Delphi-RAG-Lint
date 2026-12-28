unit Spans;

interface

type
  TSpan = record
    class procedure Range(const ABuffer: array of Byte; AFrom: Integer); overload; static;
    class procedure Range(ALength, AFrom: Integer); overload; static;
  end;

procedure Work(const ABuffer: TArray<Byte>; ASize: Word; AOne: Byte);

implementation

procedure Work(const ABuffer: TArray<Byte>; ASize: Word; AOne: Byte);
begin
  TSpan.Range(Length(ABuffer), 1);
  TSpan.Range(ASize, 1);
  TSpan.Range(ABuffer, 1);
end;

end.