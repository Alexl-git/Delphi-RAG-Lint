unit inlinevar;

{ else-after-exit DECLINE (v167 AUTOFIX-FIX): the else block declares an inline
  variable. Unwrapping the block moves the variable into the enclosing block: a
  managed one is then finalized at the END of the routine instead of the end of
  the else block (Run(False) prints in / released / after; unwrapped it prints
  in / after / released), and a same-named inline variable later in the routine
  stops compiling. tests\autotest\run_v167_AUTOFIX_FIX_dcc.ps1 runs both. }

interface

procedure Run(pLeave: Boolean);
procedure Count(pLeave: Boolean);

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

procedure Run(pLeave: Boolean);
begin
  if pLeave then
    Exit
  else
  begin
    var Guard: IInterface := TGuard.Create;
    Writeln('in');
  end;
  Writeln('after');
end;

procedure Count(pLeave: Boolean);
begin
  if pLeave then
    Exit
  else
  begin
    const Limit = 2;
    for var I := 1 to Limit do
      Writeln(I);
  end;
  var I := 0;
  Writeln(I);
end;

end.
