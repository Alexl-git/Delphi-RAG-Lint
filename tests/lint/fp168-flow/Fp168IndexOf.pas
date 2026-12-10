unit Fp168IndexOf;

{ FP168-FLOW / G-63: an IndexOf result kept in a variable and used as an index unchecked.
  *Fire = must be reported, *Silent = must not. }

interface

uses Classes;

procedure KeptThenDeleteFire(L: TStringList; const S: string);
procedure KeptThenSubscriptFire(L: TStringList; const S: string);
procedure KeptCheckedSilent(L: TStringList; const S: string);
procedure KeptExitGuardSilent(L: TStringList; const S: string);

implementation

procedure KeptThenDeleteFire(L: TStringList; const S: string);
var
  I: Integer;
begin
  I := L.IndexOf(S);
  L.Delete(I);
end;

procedure KeptThenSubscriptFire(L: TStringList; const S: string);
var
  I: Integer;
begin
  I := L.IndexOf(S);
  L[I] := S + '!';
end;

procedure KeptCheckedSilent(L: TStringList; const S: string);
var
  I: Integer;
begin
  I := L.IndexOf(S);
  if I >= 0 then
    L.Delete(I);
end;

procedure KeptExitGuardSilent(L: TStringList; const S: string);
var
  I: Integer;
begin
  I := L.IndexOf(S);
  if I < 0 then
    Exit;
  L[I] := S + '!';
end;

end.