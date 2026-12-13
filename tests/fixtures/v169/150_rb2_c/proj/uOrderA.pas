unit uOrderA;

interface

uses
  LibWin, LibGfx;

procedure RunA;

implementation

procedure RunA;
var
  B: TBitmap; // TA
begin
  B.Draw; // BA
  Beep; // RA
  if IDYes = GMode then // VA
    Exit;
  if IDYES = 7 then // WA
    Exit;
  if GFX_ONLY = 1 then // UA
    GfxOnly; // UB
end;

end.
