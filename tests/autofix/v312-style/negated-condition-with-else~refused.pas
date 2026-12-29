unit Fixture;

interface

procedure Run;

implementation

uses
  System.Variants;

type
  TFlag = record
    On_: Boolean;
    class operator LogicalNot(const AFlag: TFlag): Boolean;
    class operator Implicit(const AFlag: TFlag): Boolean;
  end;

class operator TFlag.LogicalNot(const AFlag: TFlag): Boolean;
begin
  Result:= True;
end;

class operator TFlag.Implicit(const AFlag: TFlag): Boolean;
begin
  Result:= True;
end;

procedure Say(const AText: string);
begin
  Write(AText, ' ');
end;

procedure VariantCondition(const V: Variant);
begin
  if not V then Say('v1') else Say('v2');
end;

procedure RecordCondition(const F: TFlag);
begin
  if not F then Say('r1') else Say('r2');
end;

procedure HalfNegated(N: Integer; A, B: Boolean);
begin
  if not N = 5 then Say('i1') else Say('i2');
  if not A = B then Say('i3') else Say('i4');
  if not A <> B then Say('i5') else Say('i6');
  if not A and B then Say('i7') else Say('i8');
  if not A or B then Say('i9') else Say('j1');
end;

procedure BehindPointer(P: PBoolean);
begin
  if not P^ then Say('p1') else Say('p2');
end;

procedure Directives(A: Boolean);
begin
  if not A then
    Say('x1')
  {$IFDEF NEVER_SET}
  else if A then
    Say('x2')
  {$ENDIF}
  else
    Say('x3');
  if not A then
  begin
    {$R-}
    Say('x4');
  end
  else
    Say('x5');
end;

procedure DanglingElse(A, B: Boolean);
begin
  if not A then
    Say('y2')
  else
    for var I: Integer:= 0 to 1 do
      if B then Say('y3');
end;

procedure EmptyBranch(A: Boolean);
begin
  if not A then else Say('z1');
  if not A then Say('z2') else;
end;

procedure CommentBeforeElse(A: Boolean);
begin
  if not A then
    Say('w1')
  // there is one
  else
    Say('w2');
  if not A then
  begin
    Say('w3');
  end // not there
  else
    Say('w4');
  if not A then
    Say('w5')
  else
  begin
    Say('w6');
  end; // else
  if not { really } A then Say('w7') else Say('w8');
end;

procedure Labelled(A: Boolean);
label
  Again;
begin
  if not A then
    Again: Say('t1')
  else
    Say('t2');
end;

procedure Run;
var
  A, B: Boolean;
  F   : TFlag;
begin
  VariantCondition(5);
  VariantCondition(0);
  F.On_:= True;
  RecordCondition(F);
  for A:= False to True do
  begin
    HalfNegated(5, A, False);
    HalfNegated(-6, A, True);
    BehindPointer(@A);
    Directives(A);
    EmptyBranch(A);
    CommentBeforeElse(A);
    Labelled(A);
    for B:= False to True do DanglingElse(A, B);
  end;
end;

end.
