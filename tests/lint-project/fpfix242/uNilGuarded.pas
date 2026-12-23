unit uNilGuarded;

{ nil-check-after-dereference: a re-test under an enclosing positive nil test is not "after dereference". }

interface

uses
  System.Classes;

procedure Plain(L: TStringList);
procedure GuardAssigned(L: TStringList);
procedure GuardNeqAnd(L: TStringList);
procedure ElseBranch(L: TStringList);
procedure NegatedGuard(L: TStringList);
procedure OtherName(L, M: TStringList);

implementation

procedure Plain(L: TStringList);
begin
  L.Clear;
  if L <> nil then // HIT no enclosing test
    L.Add('a');
end;

procedure GuardAssigned(L: TStringList);
begin
  if Assigned(L) then
  begin
    L.Clear;
    if L <> nil then
      L.Add('b');
  end;
end;

procedure GuardNeqAnd(L: TStringList);
begin
  if (L <> nil) and (L.Count = 0) then
  begin
    L.Clear;
    if Assigned(L) then
      L.Add('c');
  end;
end;

procedure ElseBranch(L: TStringList);
begin
  if Assigned(L) then
    Exit
  else
  begin
    L.Clear;
    if L <> nil then // HIT the else branch of the guard
      L.Add('d');
  end;
end;

procedure NegatedGuard(L: TStringList);
begin
  if not Assigned(L) then
  begin
    L.Clear;
    if L <> nil then // HIT a negated test is no guard
      L.Add('e');
  end;
end;

procedure OtherName(L, M: TStringList);
begin
  if Assigned(M) then
  begin
    L.Clear;
    if L <> nil then // HIT the guard tests another name
      L.Add('f');
  end;
end;

end.
