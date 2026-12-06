unit uP;

interface

type
  TMyInt = Integer;
  TMeth = class
  public
    procedure M(A: Integer);
  end;

procedure IncValue(AIdx: Integer);
procedure IncSecond(var S: string; AIdx: Integer);
procedure MultiName(A, B: Integer; var C: Integer);
procedure IncDefault(AIdx: Integer = 0);
procedure IncVar(var AIdx: Integer);
procedure IncOut(out AIdx: Integer);
procedure IncSecondVar(S: string; var AIdx: Integer);
procedure MultiVar(A, B: Integer; var C: Integer);
procedure IncAlias(AIdx: TMyInt);
procedure CallsIncVar(X: Integer);
procedure CallsIncVarV(var X: Integer);

implementation

procedure TMeth.M(A: Integer);
begin
  Inc(A);
end;

procedure IncValue(AIdx: Integer);
begin
  Inc(AIdx);
end;

procedure IncSecond(var S: string; AIdx: Integer);
begin
  Inc(AIdx);
end;

procedure MultiName(A, B: Integer; var C: Integer);
begin
  Inc(B);
end;

procedure IncDefault(AIdx: Integer = 0);
begin
  Inc(AIdx);
end;

procedure IncVar(var AIdx: Integer);
begin
  Inc(AIdx);
end;

procedure IncOut(out AIdx: Integer);
begin
  Inc(AIdx);
end;

procedure IncSecondVar(S: string; var AIdx: Integer);
begin
  Inc(AIdx);
end;

procedure MultiVar(A, B: Integer; var C: Integer);
begin
  Inc(C);
end;

procedure IncAlias(AIdx: TMyInt);
begin
  Inc(AIdx);
end;

procedure CallsIncVar(X: Integer);
begin
  IncVar(X);
end;

procedure CallsIncVarV(var X: Integer);
begin
  IncVar(X);
end;

end.
