unit uPublic;

{ published by LibPack.dpk: what is not used here is for programs this index does not hold }

interface

uses
  Classes;

const
  PUBLIC_CODE = 7; // OK unused-global

type
  TOneX = class(TComponent);
  TTwoX = class(TComponent);
  TThreeX = class(TComponent);
  TFourX = class(TComponent);

procedure ForOthers; // OK unused-public-symbol
procedure Register;

implementation

const
  LEFT_OVER = 9; // HIT unused-global

procedure ForOthers;
begin
end;

procedure Register;
begin
  RegisterComponents('Page', [
    TOneX, // HIT component-palette-icon :4 components are registered (TOneX, TTwoX, TThreeX and 1 more)
    TTwoX, // OK component-palette-icon
    TThreeX]); // OK component-palette-icon
  RegisterComponents('Other', [TFourX]); // OK component-palette-icon
end;

end.