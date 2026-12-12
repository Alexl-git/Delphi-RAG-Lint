unit CwUse;

interface

uses LibCast;

type
  TOwnCast = class
  public
    Value: Integer;
  end;

  TCastHost = class
  public
    Own: TOwnCast;
    Lib: TLibCast;
  end;

procedure CastAll(pH: TCastHost; pOwn: TOwnCast; pLib: TLibCast);

implementation

procedure CastAll(pH: TCastHost; pOwn: TOwnCast; pLib: TLibCast);
var
  N: Integer;
begin
  N := TOwnCast(pOwn).Value;
  N := TOwnCast(pH.Own).Value;
  N := TLibCast(pLib).Value;
  N := TLibCast(pH.Lib).Value;
end;

end.
