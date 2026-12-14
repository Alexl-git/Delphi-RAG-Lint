unit uIcUser;

{ STORE-REQ 150-IC-3 fixture: the unit that is NOT edited. Its rows point into uIcEdit through
  every ON DELETE SET NULL column the guard compares: refs.symbol_id (Bump, Val, IcTouch),
  call_edges.receiver_type_symbol_id (T.Bump), unit_uses.target_file_id (uses uIcEdit),
  type_helpers.target_symbol_id (TIcThingHelper), member_accesses accessor / receiver type
  (T.Val), ref_subscript_types (T[0]), attributes ([TIcAttr]). }

interface

uses
  uIcEdit;

type
  TIcThingHelper = class helper for TIcThing
    procedure Twice;
  end;

  [TIcAttr]
  TIcUser = class
  public
    procedure Run(T: TIcThing);
    function Thing: TIcThing;
  end;

implementation

procedure TIcThingHelper.Twice;
begin
  Bump;
  Bump;
end;

function TIcUser.Thing: TIcThing;
begin
  Result:= nil;
end;

procedure TIcUser.Run(T: TIcThing);
var
  N: Integer;
begin
  T.Bump;
  N:= T.Val;
  T.Val:= N + 1;
  T[0].Bump;
  T.Twice;
  IcTouch;
end;

end.
