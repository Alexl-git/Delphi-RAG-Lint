unit uFiNone;
{ DLTester DLT.CR.ForinEnumeratorRefs: a class with NO GetEnumerator (does not compile in Delphi):
  the implied members must stay unresolved, never bound to the intrinsic. }
interface
type
  TFiPlain = class
  public
    procedure Touch;
    procedure Unused;
  end;
procedure RunNone;
implementation
procedure TFiPlain.Touch; begin end;
procedure TFiPlain.Unused; begin end;
procedure RunNone;
var P: TFiPlain; X: Integer;
begin
  P:= TFiPlain.Create;
  P.Touch;
  for X in P do
    if X > 0 then Exit;
end;
end.
