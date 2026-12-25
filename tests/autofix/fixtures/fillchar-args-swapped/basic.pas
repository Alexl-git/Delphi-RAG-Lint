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
  FillChar(Buf, 0, SizeOf(Buf));
  FillMemory(@R, 0, 1024); FillChar(Buf, SizeOf(Buf), 0); // a note
end;

end.
