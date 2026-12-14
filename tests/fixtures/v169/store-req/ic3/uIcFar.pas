unit uIcFar;

{ STORE-REQ 150-IC-3 fixture: uses uIcUser only, never uIcEdit, so an edit of uIcEdit does not
  re-parse it. Its rows still point into uIcEdit: the receiver type of U.Thing.Bump / U.Thing.Val
  (call_edges.receiver_type_symbol_id, member_accesses.receiver_type_symbol_id) and the targets
  Bump / Val / GetVal (refs.symbol_id, member_accesses.accessor_symbol_id). }

interface

uses
  uIcUser;

procedure IcFar(U: TIcUser);

implementation

procedure IcFar(U: TIcUser);
var
  N: Integer;
begin
  U.Thing.Bump;
  N:= U.Thing.Val;
  U.Thing.Val:= N;
  U.Thing[0].Bump;
end;

end.