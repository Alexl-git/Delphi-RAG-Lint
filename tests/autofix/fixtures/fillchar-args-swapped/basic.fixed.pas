unit Basic;

interface

implementation

uses
  Winapi.Windows;

procedure Run;
var
  Buf: array[0..9] of Byte;
  R: TRect;
begin
  FillChar(Buf, SizeOf(Buf), 0);
  FillMemory(@R, 1024, 0); FillChar(Buf, SizeOf(Buf), 0); // a note
end;

end.
