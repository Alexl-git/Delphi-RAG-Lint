unit uShadowUnit;

interface

procedure CallShadowed;

implementation

uses uLib;

var
  uLib: TNotIndexedEither;

procedure CallShadowed;
begin
  uLib.Go; // N3
end;

end.
