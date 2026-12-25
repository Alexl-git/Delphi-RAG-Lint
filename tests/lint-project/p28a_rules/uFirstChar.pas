unit uFirstChar;

interface

procedure Fill(const pText: string);

implementation

procedure Take(pData: Pointer);
begin
  Writeln(NativeUInt(pData));
end;

procedure Fill(const pText: string);
var
  Buffer: string;
begin
  SetLength(Buffer, 10);
  Take(@Buffer[1]);
  Take(@pText[1]); // HIT
  if Length(pText) > 0 then
    Take(@pText[1]);
end;

end.
