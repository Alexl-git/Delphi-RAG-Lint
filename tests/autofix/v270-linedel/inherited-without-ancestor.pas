unit Fixture;

interface

procedure Run;

implementation

type
  TPlain = class
    procedure Alone(X: Integer);
    procedure Shared(X: Integer);
    procedure Guarded(X: Integer);
    procedure Cased(X: Integer);
  end;

procedure TPlain.Alone(X: Integer);
begin
  inherited;
  Writeln('alone ', X);
end;

procedure TPlain.Shared(X: Integer);
begin
  inherited; Writeln('shared ', X);
  inherited; // a note
end;

procedure TPlain.Guarded(X: Integer);
begin
  if X > 1 then
    inherited;
  Writeln('guarded ', X);
  if X > 1 then inherited;
  Writeln('guarded again ', X);
end;

procedure TPlain.Cased(X: Integer);
begin
  case X of
    1: Writeln('one');
    2:
      inherited;
    3: Writeln('three');
  end;
end;

procedure Run;
var
  P: TPlain;
begin
  P:= TPlain.Create;
  try
    P.Alone(1);
    P.Shared(1);
    P.Guarded(1);
    P.Cased(1);
  finally
    P.Free;
  end;
end;

end.
