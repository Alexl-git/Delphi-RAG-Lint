unit LibGfx;

interface

type
  TBitmap = class
  public
    Width: Integer;
    procedure Draw;
  end;

const
  idYes = 6;
  GFX_ONLY = 1;

var
  GMode: Integer;

procedure Beep;
procedure GfxOnly;

implementation

procedure TBitmap.Draw;
begin
end;

procedure Beep;
begin
end;

procedure GfxOnly;
begin
end;

end.
