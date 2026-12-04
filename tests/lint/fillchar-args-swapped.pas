unit FillCharArgsSwapped;

// Fixture for rule fillchar-args-swapped.
// FIRE: lines 18, 19, 20.  Silent: the GOOD and NEAR-MISS lines.

interface

implementation

uses
  Winapi.Windows;

procedure Run(Count: Integer);
var
  Buf: array[0..9] of Byte;
  R: TRect;
begin
  FillChar(Buf, 0, SizeOf(Buf));
  FillMemory(@R, 0, 1024);
  FillChar(Buf, 0, Length(Buf));
  FillChar(Buf, SizeOf(Buf), 0);
  FillChar(Buf, 0, 32);
  FillChar(Buf, Count, 0);
  FillChar(Buf, 1, SizeOf(Buf));
  ZeroMemory(@R, SizeOf(R));
end;

end.
