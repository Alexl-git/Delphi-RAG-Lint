unit uOrderC;

interface

uses
  LibGfx;

type
  TC = class
  public
    FBmp: TBitmap; // TC1
    procedure Run;
  end;

const
  C_IF = IDYes; // VC0

implementation

uses
  LibWin;

procedure TC.Run;
var
  L: TBitmap; // TC2
begin
  FBmp.Draw; // BC1
  L.bmWidth := 1; // BC2
  Beep; // RC
  if IDYes = GMode then // VC
    Exit;
end;

end.
