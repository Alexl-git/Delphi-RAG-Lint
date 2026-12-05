unit Negated;

{ Fixture v166 R4 (rule negated-condition-with-else): one plain negation with an else branch reports. }

interface

procedure Run(AOk: Boolean);

implementation

procedure Run(AOk: Boolean);
var
  LValue: Integer;
begin
  if not AOk then  // FIRE negated-condition-with-else
    Fail
  else
    Succeed;

  if not (AOk and Ready) then  // FIRE negated-condition-with-else
  begin
    Fail;
  end
  else
  begin
    Succeed;
  end;

  if not Assigned(Obj) then Make else Use;  // FIRE negated-condition-with-else

  if not AOk then Fail;
  if AOk then Succeed else Fail;
  if not AOk and Ready then Fail else Succeed;
  if not AOk then Fail else if Ready then Succeed else Other;
  if not AOk or Ready then Fail else Succeed;
  LValue := if not AOk then 1 else 2;
end;

end.