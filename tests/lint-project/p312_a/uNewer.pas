unit uNewer;

interface

uses
  uGeo;

type
  TPanelBase = class(TControlBase)
  public
    procedure Shift(var ABounds: TRect);
    procedure Thick(APen: TPen);
    procedure Edge(var ABounds: TRect);
  end;

implementation

{ Width was the width of the panel when TRect had no member of that name }
procedure TPanelBase.Shift(var ABounds: TRect);
begin
  with ABounds do
    Right:= Width; // HIT with-takes-newer-member // OK with-hides-outer-symbol
end;

procedure TPanelBase.Thick(APen: TPen);
begin
  with APen do
    Width:= 2; // HIT with-hides-outer-symbol // OK with-takes-newer-member
end;

{ TRect always had a Left }
procedure TPanelBase.Edge(var ABounds: TRect);
begin
  with ABounds do
    Right:= Left; // HIT with-hides-outer-symbol // OK with-takes-newer-member
end;

end.