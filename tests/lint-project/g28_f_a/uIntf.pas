unit uIntf;

interface

type
  IThing = interface
    procedure Go;
    procedure Stop;
  end;

  TThing = class(TInterfacedObject, IThing)
    procedure Go;
    procedure Stop;
  end;

procedure WrongPolarity;
procedure OrTest(AFlag: Boolean);
procedure ElseArm;
procedure LeaveWhenSet;
procedure PassedInArm;
procedure NestedExit(AFlag: Boolean);
procedure InnerCondition(AOn, ADeep: Boolean);
procedure CondChanged(AOn, ADeep: Boolean);
procedure CallCond;
procedure Repaired;
procedure SameCond(AOn: Boolean);

implementation

procedure TThing.Go;
begin
  Writeln('go');
end;

procedure TThing.Stop;
begin
  Writeln('stop');
end;

procedure Log(const AThing: IThing);
begin
  Writeln(Assigned(AThing));
end;

procedure WrongPolarity;
var
  S: IThing;
begin
  if Random(2) = 0 then S := TThing.Create;
  if S = nil then
    S.Go; // HIT not-assigned-interface
end;

procedure OrTest(AFlag: Boolean);
var
  S: IThing;
begin
  if Random(2) = 0 then S := TThing.Create;
  if (S <> nil) or AFlag then
    S.Go; // HIT not-assigned-interface
end;

procedure ElseArm;
var
  S: IThing;
begin
  if Random(2) = 0 then S := TThing.Create;
  if S <> nil then
    Writeln('set')
  else
    S.Go; // HIT not-assigned-interface
end;

procedure LeaveWhenSet;
var
  S: IThing;
begin
  if Random(2) = 0 then S := TThing.Create;
  if S <> nil then
  begin
    S.Go;
    Exit;
  end;
  S.Stop; // HIT not-assigned-interface
end;

procedure PassedInArm;
var
  S: IThing;
begin
  if Random(2) = 0 then S := TThing.Create;
  if S <> nil then
    Log(S);
  S.Go; // HIT not-assigned-interface
end;

procedure NestedExit(AFlag: Boolean);
var
  S: IThing;
begin
  if Random(2) = 0 then S := TThing.Create;
  if S = nil then
  begin
    if AFlag then Exit;
    Writeln('no thing');
  end;
  S.Go; // HIT not-assigned-interface
end;

procedure InnerCondition(AOn, ADeep: Boolean);
var
  S: IThing;
begin
  if AOn then
    if ADeep then S := TThing.Create;
  if AOn then
    S.Go; // HIT not-assigned-interface
end;

procedure CondChanged(AOn, ADeep: Boolean);
var
  S: IThing;
begin
  if ADeep and AOn then S := TThing.Create;
  AOn := True;
  if ADeep and AOn then
    S.Go; // HIT not-assigned-interface
end;

procedure CallCond;
var
  S: IThing;
begin
  if Random(2) = 0 then S := TThing.Create;
  if Random(2) = 0 then
    S.Go; // HIT not-assigned-interface
end;

procedure Repaired;
var
  S: IThing;
begin
  if Random(2) = 0 then S := TThing.Create;
  if S = nil then S := TThing.Create;
  S.Go; // OK not-assigned-interface
end;

procedure SameCond(AOn: Boolean);
var
  S: IThing;
begin
  if AOn then S := TThing.Create;
  if AOn then
    S.Go; // OK not-assigned-interface
end;

end.
