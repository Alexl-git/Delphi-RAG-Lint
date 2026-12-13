unit uOrderB;

interface

uses
  LibGfx, LibWin;

procedure RunB;

implementation

procedure RunB;
var
  B: TBitmap; // TB
begin
  B.bmWidth := 1; // BB
  Beep; // RB
  if IDYes = GMode then // VB
    Exit;
  if idYes = 7 then // WB
    Exit;
end;

end.
