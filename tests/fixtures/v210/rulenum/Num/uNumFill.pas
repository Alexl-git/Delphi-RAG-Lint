unit uNumFill;

interface

implementation

uses
  Winapi.Windows;

procedure Fills(P: Pointer; Len, N: Integer);
var
  Buf: array[0..63] of Byte;
begin
  FillChar(Buf, 0, SizeOf(Buf));             { zero-bad }
  FillChar(Buf, 255, SizeOf(Buf));           { value-bad }
  FillChar(Buf, $FF, SizeOf(Buf));           { hex-bad }
  FillChar(Buf, Ord(' '), SizeOf(Buf));      { ord-bad }
  FillChar(P^, 0, Len);                      { name-bad }
  FillMemory(P, 0, N * SizeOf(Integer));     { product-bad }
  FillChar(Buf, SizeOf(Buf), 0);
  FillChar(Buf, SizeOf(Buf), Ord(' '));
  FillChar(Buf, 8, 255);
  FillChar(P^, Len, 0);
  FillChar(P^, Len, SizeOf(Byte));
end;

end.