unit uSCStale;

{ RAWBYTESAV24 fixture: Bump writes a field (effect summary 's', not proven
  effect free, no parameters), so side-effect-in-short-circuit asks the memo
  judge about it and parses its body at the stored implementation line. The
  test indexes this file, then inserts lines above the implementation without
  reindexing: the stored line no longer starts a routine. }

interface

type
  TFoo = class
  private
    FCount: Integer;
    FReady: Boolean;
  public
    function Bump: Boolean;
    procedure Run;
  end;

implementation

function TFoo.Bump: Boolean;
begin
  Inc(FCount);
  Result:= FCount > 1;
end;

procedure TFoo.Run;
begin
  if FReady and Bump then
    FReady:= False;
end;

end.