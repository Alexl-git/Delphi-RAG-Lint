unit inlinevar;

{ identical-then-else POSITIVE CONTROL (v167 AUTOFIX-FIX): the same branches
  declaring an inline variable, usual layout -- the block fixer keeps the
  begin..end, so the variable keeps its scope and the fix still applies. }

interface

procedure Run(pFlag: Boolean);

implementation
type
  TGuard = class(TInterfacedObject)
  public
    destructor Destroy; override;
  end;

destructor TGuard.Destroy;
begin
  Writeln('released');
  inherited;
end;
procedure Run(pFlag: Boolean);
begin
  if pFlag then
  begin
    var Guard: IInterface := TGuard.Create;
    Writeln('in');
  end
  else
  begin
    var Guard: IInterface := TGuard.Create;
    Writeln('in');
  end;
  Writeln('after');
end;

end.
