unit inlinevar;

{ identical-then-else DECLINE (v167 AUTOFIX-FIX): both branches are the same
  begin..end block and it declares an inline variable. The block fixer keeps the
  begin..end (scope intact) but declines here: a line of the branch sits left of
  the branch start. Its single-statement fallback (FixIdenticalAssignmentBranches)
  UNWRAPPED the block, so the managed variable lived to the end of the routine:
  Run(False) printed in / after / released instead of in / released / after.
  tests\autotest\run_v167_AUTOFIX_FIX_dcc.ps1 builds and runs both. }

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
