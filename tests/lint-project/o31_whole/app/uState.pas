unit uState;

interface

uses
  uCodes; // HIT unused-unit-in-uses

var
  Current: Integer; // HIT mutable-global-variable
  OpenThemeData: function(AWindow: THandle; AList: PChar): THandle; stdcall; // OK mutable-global-variable
  OnState: procedure(AValue: Integer); // HIT mutable-global-variable

procedure SetState(AValue: Integer);

implementation

procedure SetState(AValue: Integer);
begin
  Current := AValue;
  if Assigned(OnState) then OnState(Current);
end;

procedure ResetState;
begin
  Current := 0;
  OnState := nil;
end;

end.